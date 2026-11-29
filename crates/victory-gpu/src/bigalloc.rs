//! Who reserves the big private blocks of the PC's memory
//! (`VICTORY_BIG_ALLOCS=1`, diagnostics builds).
//!
//! The memory map ([`crate::copystat`]) groups the private allocations that
//! no kind of ours explains by their size. Some of the biggest are no one's
//! we know: five of exactly 1 GiB (3.3 to 4.1 GB in memory, runs 66 and 67,
//! coming with the title's loading and in use every frame, their committed
//! part going up and down by 200 MB between maps) and, since run 67, 86 of
//! 32 MB. Not our heap, not our buffers, not the breadcrumbs (run 51).
//!
//! This follows every reservation of 16 MiB or more made through
//! `NtAllocateVirtualMemory` or `NtAllocateVirtualMemoryEx` as a module's
//! imports reach them: each loaded module's import address table entry for
//! one of the two is pointed at a wrapper here, KernelBase's among them, so
//! the `VirtualAlloc`, `VirtualAllocEx` and `VirtualAlloc2` of any caller go
//! through it. The wrapper keeps the allocation's address, size and calling
//! stack in fixed tables (nothing allocated, no lock taken), and the memory
//! map names the stacks that made its biggest groups ([`named_groups`]).
//!
//! Not seen: memory the kernel maps into the process for the card (the
//! process reserves nothing for it), heaps growing inside ntdll (it calls
//! the system without an import), and what a module loaded after the last
//! patch reserved before the next one (patched again with every memory line).

use std::collections::HashMap;
use std::ffi::c_void;
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering::Relaxed};

/// The smallest reservation followed.
const SMALLEST: usize = 16 << 20;
/// Reservations followed at once (a full table drops the newest).
const MOST: usize = 4096;
/// Frames kept of a reservation's stack: deep enough to reach out of a
/// driver into the code of ours that called it.
const DEPTH: usize = 40;

/// `VICTORY_BIG_ALLOCS=1`.
pub(crate) fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("VICTORY_BIG_ALLOCS").is_some_and(|v| v == "1"))
}

static AT: [AtomicUsize; MOST] = [const { AtomicUsize::new(0) }; MOST];
static SIZE: [AtomicUsize; MOST] = [const { AtomicUsize::new(0) }; MOST];
static STACK: [[AtomicUsize; DEPTH]; MOST] = [const { [const { AtomicUsize::new(0) }; DEPTH] }; MOST];
/// Reservations not followed for want of room.
static MISSED: AtomicU64 = AtomicU64::new(0);
/// The real functions: `NtAllocateVirtualMemory`, `NtAllocateVirtualMemoryEx`.
static REAL: [AtomicUsize; 2] = [const { AtomicUsize::new(0) }; 2];
/// Import table entries pointed at the wrappers since the start.
static PATCHED: AtomicU64 = AtomicU64::new(0);

const MEM_RESERVE: u32 = 0x2000;
/// `NtCurrentProcess()`.
const CURRENT: isize = -1;

type NtAlloc = unsafe extern "system" fn(isize, *mut *mut c_void, usize, *mut usize, u32, u32) -> i32;
type NtAllocEx = unsafe extern "system" fn(isize, *mut *mut c_void, *mut usize, u32, u32, *mut c_void, u32) -> i32;

unsafe extern "system" fn nt_alloc(
    process: isize,
    base: *mut *mut c_void,
    zero_bits: usize,
    size: *mut usize,
    kind: u32,
    protect: u32,
) -> i32 {
    // SAFETY: the function the entry named before it was patched.
    let real: NtAlloc = unsafe { std::mem::transmute(REAL[0].load(Relaxed)) };
    // SAFETY: the caller's own call.
    let status = unsafe { real(process, base, zero_bits, size, kind, protect) };
    // SAFETY: the system filled in both on success.
    unsafe { seen(status, process, base, size, kind) };
    status
}

unsafe extern "system" fn nt_alloc_ex(
    process: isize,
    base: *mut *mut c_void,
    size: *mut usize,
    kind: u32,
    protect: u32,
    parameters: *mut c_void,
    count: u32,
) -> i32 {
    // SAFETY: the function the entry named before it was patched.
    let real: NtAllocEx = unsafe { std::mem::transmute(REAL[1].load(Relaxed)) };
    // SAFETY: the caller's own call.
    let status = unsafe { real(process, base, size, kind, protect, parameters, count) };
    // SAFETY: the system filled in both on success.
    unsafe { seen(status, process, base, size, kind) };
    status
}

/// A call that reserved: noted if it is big and ours.
///
/// # Safety
/// `base` and `size` are the call's, read only after it succeeded.
unsafe fn seen(status: i32, process: isize, base: *mut *mut c_void, size: *mut usize, kind: u32) {
    if status < 0 || process != CURRENT || kind & MEM_RESERVE == 0 || base.is_null() || size.is_null() {
        return;
    }
    // SAFETY: as the function says.
    let (at, len) = unsafe { (*base as usize, *size) };
    if len >= SMALLEST && at != 0 {
        note(at, len);
    }
}

/// Keeps `[at, at + len)` and the calling stack. Lock-free: a place is
/// claimed by its address; one that held another reservation at the same
/// address (given back since) is taken over.
fn note(at: usize, len: usize) {
    let first = (at >> 16).wrapping_mul(0x9e37_79b9) % MOST;
    for probe in 0..64 {
        let i = (first + probe) % MOST;
        let claimed = match AT[i].compare_exchange(0, at, Relaxed, Relaxed) {
            Ok(_) => true,
            Err(other) => other == at,
        };
        if !claimed {
            continue;
        }
        let mut frames = [0usize; DEPTH];
        // SAFETY: room for `DEPTH` return addresses; nothing allocated.
        unsafe {
            windows_sys::Win32::System::Diagnostics::Debug::RtlCaptureStackBackTrace(
                2,
                DEPTH as u32,
                frames.as_mut_ptr().cast(),
                std::ptr::null_mut(),
            );
        }
        for (place, frame) in STACK[i].iter().zip(frames) {
            place.store(frame, Relaxed);
        }
        SIZE[i].store(len, Relaxed);
        return;
    }
    MISSED.fetch_add(1, Relaxed);
}

/// The stack that reserved the allocation at `at` of `len` bytes, if it
/// was followed.
fn stack_of(at: usize, len: usize) -> Option<[usize; DEPTH]> {
    let first = (at >> 16).wrapping_mul(0x9e37_79b9) % MOST;
    (0..64).map(|probe| (first + probe) % MOST).find_map(|i| {
        (AT[i].load(Relaxed) == at && SIZE[i].load(Relaxed) == len).then(|| STACK[i].each_ref().map(|f| f.load(Relaxed)))
    })
}

/// Points every loaded module's import entries for the two functions at
/// the wrappers (the ones done before are found pointing at them already).
/// With every memory line, so that modules loaded since are done too.
pub(crate) fn patch() {
    if on() {
        install();
    }
}

fn install() {
    use windows_sys::Win32::System::LibraryLoader::{GetModuleHandleA, GetProcAddress};
    use windows_sys::Win32::System::ProcessStatus::{EnumProcessModules, GetModuleInformation, MODULEINFO};
    use windows_sys::Win32::System::Threading::GetCurrentProcess;
    // SAFETY: plain queries of a module every process has.
    let real = unsafe {
        let ntdll = GetModuleHandleA(c"ntdll.dll".as_ptr().cast());
        [c"NtAllocateVirtualMemory", c"NtAllocateVirtualMemoryEx"]
            .map(|name| GetProcAddress(ntdll, name.as_ptr().cast()).map_or(0, |f| f as usize))
    };
    for (slot, address) in REAL.iter().zip(real) {
        if slot.load(Relaxed) == 0 {
            slot.store(address, Relaxed);
        }
    }
    let wrappers = [nt_alloc as *const () as usize, nt_alloc_ex as *const () as usize];
    let mut modules = vec![std::ptr::null_mut(); 1024];
    let mut needed = 0u32;
    // SAFETY: a buffer of that many handles.
    let listed = unsafe {
        EnumProcessModules(
            GetCurrentProcess(),
            modules.as_mut_ptr(),
            (modules.len() * size_of::<usize>()) as u32,
            &mut needed,
        )
    };
    if listed == 0 {
        return;
    }
    modules.truncate((needed as usize / size_of::<usize>()).min(modules.len()));
    for module in modules {
        let mut info: MODULEINFO = unsafe { std::mem::zeroed() };
        // SAFETY: a module of this process.
        if unsafe { GetModuleInformation(GetCurrentProcess(), module, &mut info, size_of::<MODULEINFO>() as u32) } == 0 {
            continue;
        }
        // SAFETY: the module's image as the loader mapped it, bounded by its size.
        let changed = unsafe { patch_module(module as usize, info.SizeOfImage as usize, &real, &wrappers) };
        PATCHED.fetch_add(changed, Relaxed);
    }
}

/// Points the import entries of the module at `base` (`len` bytes mapped)
/// that hold one of `real` at the matching one of `wrappers`: how many.
///
/// # Safety
/// `[base, base + len)` is a module's image as the loader mapped it.
unsafe fn patch_module(base: usize, len: usize, real: &[usize; 2], wrappers: &[usize; 2]) -> u64 {
    use windows_sys::Win32::System::Memory::{PAGE_READWRITE, VirtualProtect};
    let inside = |at: usize, n: usize| at >= base && at.checked_add(n).is_some_and(|end| end <= base + len);
    // SAFETY: each read is checked to lie in the image first.
    let read = |at: usize| unsafe { (at as *const u32).read_unaligned() };
    if !inside(base + 0x3c, 4) {
        return 0;
    }
    let headers = base + read(base + 0x3c) as usize;
    // The second data directory of the 64-bit optional header: imports.
    if !inside(headers, 0x18 + 0x70 + 16) || read(headers) != 0x4550 {
        return 0;
    }
    let (rva, size) = (read(headers + 0x18 + 0x70 + 8) as usize, read(headers + 0x18 + 0x70 + 12) as usize);
    if rva == 0 || size == 0 {
        return 0;
    }
    let mut changed = 0;
    let mut descriptor = base + rva;
    while inside(descriptor, 20) {
        let first = read(descriptor + 16) as usize;
        if first == 0 {
            break;
        }
        let mut slot = base + first;
        while inside(slot, 8) {
            // SAFETY: inside the image.
            let entry = unsafe { (*(slot as *const AtomicUsize)).load(Relaxed) };
            if entry == 0 {
                break;
            }
            if let Some(k) = real.iter().position(|&r| r != 0 && r == entry) {
                let (mut old, mut ignored) = (0, 0);
                // SAFETY: an entry of the module's import table, eight bytes,
                // aligned; made writable for the one store and put back.
                unsafe {
                    if VirtualProtect(slot as *const c_void, 8, PAGE_READWRITE, &mut old) != 0 {
                        (*(slot as *const AtomicUsize)).store(wrappers[k], Relaxed);
                        VirtualProtect(slot as *const c_void, 8, old, &mut ignored);
                        changed += 1;
                    }
                }
            }
            slot += 8;
        }
        descriptor += 20;
    }
    changed
}

/// Names of stacks, made once (the first look loads our symbols).
static NAMES: std::sync::Mutex<Option<Shared>> = std::sync::Mutex::new(None);

/// [`crate::timeline::report::Names`] kept between memory maps, each on a
/// thread of its own.
struct Shared(crate::timeline::report::Names);

// SAFETY: the names hold the process's symbol handle; they are used under
// [`NAMES`]'s mutex only, by one thread at a time. (DbgHelp is not made for
// two threads at once: `VICTORY_ALLOC_SITES` and the timeline's report name
// stacks with their own, so those switches are for other runs.)
unsafe impl Send for Shared {}

/// Where a reservation's stack says it came from: its three innermost frames
/// that are not the system's, and the first of ours below them.
fn site(names: &mut crate::timeline::report::Names, stack: &[usize; DEPTH]) -> String {
    let mut parts: Vec<String> = Vec::new();
    let mut ours = None;
    for &address in stack.iter().take_while(|a| **a != 0) {
        let (name, mine) = names.frame(address);
        // (The wrappers' own frames.)
        let hook = name.contains("bigalloc::") && !name.contains("bigalloc::tests");
        if mine && ours.is_none() && !hook {
            ours = Some(name.replace("victory_gpu::", "").replace("victory_hle::", "hle::"));
        }
        let system = ["KERNEL", "ntdll", "kernel"].iter().any(|p| name.starts_with(p)) || hook;
        if !system && parts.len() < 3 {
            parts.push(name.replace("victory_gpu::", "").replace("victory_hle::", "hle::"));
        }
    }
    let mut text = if parts.is_empty() { "?".to_owned() } else { parts.join(" < ") };
    if let Some(ours) = ours.filter(|o| !parts.contains(o)) {
        text.push_str(" ... from ");
        text.push_str(&ours);
    }
    text
}

/// With [`on`]: for the memory map's private allocations of 16 MiB and more
/// (`allocations`: base, kind, committed bytes; `whole`: each one's size),
/// who reserved them, grouped by size, kind and site, the most committed
/// first; and how much of them no followed reservation explains.
pub(crate) fn named_groups(allocations: &[(usize, usize, u64)], whole: &HashMap<usize, usize>) -> Option<String> {
    if !on() {
        return None;
    }
    let mut names = NAMES.lock().unwrap_or_else(|e| e.into_inner());
    let names = &mut names.get_or_insert_with(|| Shared(crate::timeline::report::Names::new())).0;
    let mut groups: HashMap<(usize, usize, String), (u64, u64)> = HashMap::new();
    let (mut unseen, mut unseen_bytes) = (0u64, 0u64);
    for &(base, kind, bytes) in allocations {
        let size = whole.get(&base).copied().unwrap_or(0);
        if size < SMALLEST {
            continue;
        }
        let Some(stack) = stack_of(base, size) else {
            unseen += 1;
            unseen_bytes += bytes;
            continue;
        };
        let group = groups.entry((kind, size, site(names, &stack))).or_default();
        group.0 += 1;
        group.1 += bytes;
    }
    let mut groups: Vec<_> = groups.into_iter().collect();
    groups.sort_by_key(|g| std::cmp::Reverse(g.1.1));
    let text: Vec<String> = groups
        .iter()
        .take(12)
        .map(|((kind, size, site), (n, bytes))| {
            format!(
                "{n} of {:.2} MB{}: {} MB [{site}]",
                *size as f64 / (1 << 20) as f64,
                if *kind == 5 { " write-combined" } else { "" },
                bytes >> 20
            )
        })
        .collect();
    Some(format!(
        "memory map, who reserved the private allocations of 16 MiB and more (VICTORY_BIG_ALLOCS=1, committed): {}; \
         not followed: {unseen} allocations, {} MB (reserved before the first patch, or mapped by the kernel); \
         import entries patched {}, reservations not kept for want of room {}",
        if text.is_empty() { "none".to_owned() } else { text.join("; ") },
        unseen_bytes >> 20,
        PATCHED.load(Relaxed),
        MISSED.load(Relaxed)
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A reservation through `VirtualAlloc` (KernelBase calls the system
    /// through its import table) is followed with this test's stack, once
    /// the entries are patched.
    #[test]
    fn a_big_reservation_is_followed_to_its_caller() {
        use windows_sys::Win32::System::Memory::{MEM_RELEASE, PAGE_NOACCESS, VirtualAlloc, VirtualFree};
        install();
        assert!(PATCHED.load(Relaxed) > 0, "no import entry of the system's reservations was found");
        let len = 64 << 20;
        // SAFETY: a reservation of our own, given back below.
        let at = unsafe { VirtualAlloc(std::ptr::null(), len, MEM_RESERVE, PAGE_NOACCESS) } as usize;
        assert_ne!(at, 0);
        let stack = stack_of(at, len).expect("the reservation was followed");
        let mut names = crate::timeline::report::Names::new();
        let site = site(&mut names, &stack);
        // SAFETY: as above.
        unsafe { VirtualFree(at as *mut c_void, 0, MEM_RELEASE) };
        assert!(site.contains("a_big_reservation_is_followed_to_its_caller"), "{site}");
        // A small one is not.
        // SAFETY: as above.
        let small = unsafe { VirtualAlloc(std::ptr::null(), 1 << 20, MEM_RESERVE, PAGE_NOACCESS) } as usize;
        assert!(stack_of(small, 1 << 20).is_none());
        // SAFETY: as above.
        unsafe { VirtualFree(small as *mut c_void, 0, MEM_RELEASE) };
    }
}
