//! Block twins: shader writes into block-compressed textures the title placed
//! in memory itself (`VICTORY_BLOCK_TWIN=1`; off by default).
//!
//! The title compresses some textures on the card: a compute program writes
//! whole BC1 or BC7 blocks through an unordered access view whose format is
//! the block-compressed one (on an RTX 3070, run 3 to 11: textures of 4x4 to
//! 1024x1024 in formats 71, 72 and 98, with the layout 261 and flags that
//! make them textures the title fills, `crate::resource::fills`). On the
//! console the blocks land in the memory the processor and the card share.
//! Here such a view was left null (`descriptor::host::make`, "placed
//! unordered texture view not mirrored"): the blocks were lost, the title's
//! memory stayed as it was, and the host copy made from it showed black
//! (a phone's screen and glass in the opening, among others).
//!
//! D3D12 has no unordered access to a block-compressed texture. What is done
//! here instead: the view writes a twin of unsigned integers, one texel per
//! block (`R32G32_UINT` for 8-byte blocks, `R32G32B32A32_UINT` for 16-byte
//! ones), with the texture's levels down to the last one of whole blocks.
//! Before a shader reads the texture, the levels written since are copied
//! from the twin into the host copy (`CopyTextureRegion` between a
//! block-compressed format and an unsigned one of the block's size), and the
//! texture counts as written by the host (`crate::texture::host_written`):
//! its host copy is not filled from title memory again.
//!
//! The twin stays in the unordered access state; around a copy it is in the
//! copy source state, and back.
//!
//! shortcut: what the title's processor reads of such a texture is its own
//! memory, which the blocks never reach (`crate::texback` would bring them).
//! shortcut: a reader recorded before the writer in another list does not
//! see that write until its next frame.

use std::collections::HashMap;
use std::sync::atomic::{AtomicU32, AtomicU64, Ordering::Relaxed};
use std::sync::{Arc, Mutex};

use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::*;

use crate::host::HostList;
use crate::object::This;

/// Whether shader writes into block-compressed placed textures go through a
/// twin (`VICTORY_BLOCK_TWIN=1`).
pub(crate) fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("VICTORY_BLOCK_TWIN").is_some_and(|v| v == "1"))
}

/// The unsigned format with one texel per block of the block-compressed
/// format `format` (DXGI numbers, as the title has them), if it is one.
pub(crate) fn block_format(format: u32) -> Option<DXGI_FORMAT> {
    match format {
        // BC1, BC4: 8 bytes a block.
        70..=72 | 79..=81 => Some(DXGI_FORMAT_R32G32_UINT),
        // BC2, BC3, BC5, BC6H, BC7: 16 bytes a block.
        73..=78 | 82..=84 | 94..=99 => Some(DXGI_FORMAT_R32G32B32A32_UINT),
        _ => None,
    }
}

/// Whether a placed resource description is a texture in a block-compressed
/// format.
pub(crate) fn is_block_texture(resource: &[u32; 14]) -> bool {
    const BUFFER: u32 = 1;
    resource[0] != BUFFER && block_format(resource[8]).is_some()
}

/// The level an unordered view of a placed texture writes. In run 12 the
/// title's views of block-compressed textures (method 0x238) had the shape of
/// a shader resource view: the component mapping (`0x1688`) in word 2, the
/// first level in word 4 and the number of levels in word 5. A view in the
/// shape of a D3D12 unordered access view has its level in word 2.
pub(crate) fn view_level(words: &[u32; 10]) -> u32 {
    const DEFAULT_MAPPING: u32 = 0x1688;
    if words[2] == DEFAULT_MAPPING { words[4] } else { words[2] }
}

/// Where views of block-compressed textures the title placed show up.
#[derive(Clone, Copy)]
pub(crate) enum Seen {
    /// Made by the title (device method 0x238).
    Made = 0,
    /// Read back from a record in the title's heap (renderer port 2).
    Record = 1,
    /// Bound as unordered access for a draw or dispatch.
    Bound = 2,
}

/// Counts and logs where unordered views of block-compressed placed textures
/// show up, with `VICTORY_BLOCK_TWIN=1` (diagnostics for V1 in
/// docs/PLAN-NVIDIA.md: in run 12 every such view had address 0, and no twin
/// was made). Per place, views with an address and without one are counted
/// apart; the first 12 of each are said with all their words, then every
/// power of two. `detail` adds the handle or the caller.
pub(crate) fn seen(place: Seen, resource: &[u32; 14], desc: &[u32; 16], detail: impl FnOnce() -> String) {
    static COUNT: [[AtomicU64; 2]; 3] = [const { [const { AtomicU64::new(0) }; 2] }; 3];
    if !on() || !is_block_texture(resource) {
        return;
    }
    let address = u64::from(desc[10]) | u64::from(desc[11]) << 32;
    let has = usize::from(address != 0);
    let n = COUNT[place as usize][has].fetch_add(1, Relaxed) + 1;
    if n <= 12 || n.is_power_of_two() {
        let place = match place {
            Seen::Made => "made by the title (0x238)",
            Seen::Record => "read from a heap record",
            Seen::Bound => "bound as unordered access",
        };
        tracing::info!(
            address = format_args!("{address:#x}"),
            n,
            "block twin: a view of a block-compressed placed texture {place}: resource {resource:?}, view {desc:?} {}",
            detail()
        );
    }
}

/// How many of the levels of a `width` x `height` texture with `levels`
/// levels are whole blocks (both sides 4 or more, from level 0 on).
pub(crate) fn block_levels(width: u64, height: u32, levels: u32) -> u32 {
    let mut n = 0;
    while n < levels && (width >> n) >= 4 && (u64::from(height) >> n) >= 4 {
        n += 1;
    }
    n
}

pub(crate) struct Twin {
    pub(crate) texture: ID3D12Resource,
    pub(crate) format: DXGI_FORMAT,
    /// Its levels: the title's levels of whole blocks.
    pub(crate) levels: u32,
    /// The levels written since the last copy into the host copy (a bit each).
    dirty: AtomicU32,
}

// SAFETY: D3D12 objects are free-threaded.
unsafe impl Send for Twin {}
unsafe impl Sync for Twin {}

static TWINS: Mutex<Option<HashMap<usize, Arc<Twin>>>> = Mutex::new(None);

/// Since the start: twins made, levels marked written, levels copied into
/// host copies, levels written that the host copy has no place for.
static STATS: [AtomicU64; 4] = [const { AtomicU64::new(0) }; 4];

/// The twin of title texture `this` (resource description `resource`, as
/// words), made the first time; `None` if the texture is not a
/// block-compressed 2D one of whole blocks, or the host refused.
pub(crate) fn twin_for(this: This, resource: &[u32; 14]) -> Option<Arc<Twin>> {
    const TEXTURE_2D: u32 = 3;
    if this.is_null() || resource[0] != TEXTURE_2D || resource[7] & 0xffff != 1 {
        return None;
    }
    let format = block_format(resource[8])?;
    let width = u64::from(resource[4]) | u64::from(resource[5]) << 32;
    let height = resource[6];
    if !width.is_multiple_of(4) || !height.is_multiple_of(4) {
        return None;
    }
    let levels = block_levels(width, height, (resource[7] >> 16).max(1));
    if levels == 0 {
        return None;
    }
    let mut twins = TWINS.lock().unwrap_or_else(|e| e.into_inner());
    let twins = twins.get_or_insert_with(HashMap::new);
    if let Some(twin) = twins.get(&(this as usize)) {
        return Some(twin.clone());
    }
    let host = crate::host::host()?;
    let texture = make(&host.device, width / 4, height / 4, levels, format)?;
    crate::host::name(&texture, || format!("block twin of {this:?}"));
    let twin = Arc::new(Twin { texture, format, levels, dirty: AtomicU32::new(0) });
    twins.insert(this as usize, twin.clone());
    let n = STATS[0].fetch_add(1, Relaxed) + 1;
    if n <= 8 || n.is_power_of_two() {
        tracing::info!(
            resource = ?this,
            width,
            height,
            levels,
            format = resource[8],
            twins = n,
            "block twin made: shader writes to a block-compressed texture the title placed (VICTORY_BLOCK_TWIN=1)"
        );
    }
    Some(twin)
}

/// A twin texture: `width` x `height` texels of `format`, `levels` levels,
/// unordered access, in the unordered access state.
pub(crate) fn make(device: &ID3D12Device, width: u64, height: u32, levels: u32, format: DXGI_FORMAT) -> Option<ID3D12Resource> {
    let desc = D3D12_RESOURCE_DESC {
        Dimension: D3D12_RESOURCE_DIMENSION_TEXTURE2D,
        Width: width,
        Height: height,
        DepthOrArraySize: 1,
        MipLevels: levels as u16,
        Format: format,
        SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
        Layout: D3D12_TEXTURE_LAYOUT_UNKNOWN,
        Flags: D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS,
        ..Default::default()
    };
    let mut texture: Option<ID3D12Resource> = None;
    // SAFETY: plain creation.
    let made = unsafe {
        device.CreateCommittedResource(
            &D3D12_HEAP_PROPERTIES { Type: D3D12_HEAP_TYPE_DEFAULT, ..Default::default() },
            D3D12_HEAP_FLAG_NONE,
            &desc,
            D3D12_RESOURCE_STATE_UNORDERED_ACCESS,
            None,
            &mut texture,
        )
    };
    if let Err(e) = made {
        tracing::warn!(error = %e, width, height, levels, format = format.0, "no block twin");
        return None;
    }
    texture
}

/// A shader of `list` writes level `level` of title texture `this` through
/// its twin: the level is copied into the host copy before it is read, and
/// the host copy is not filled from title memory any more.
pub(crate) fn written(list: &HostList, this: This, level: u32) {
    let twin = TWINS.lock().unwrap_or_else(|e| e.into_inner()).as_ref().and_then(|t| t.get(&(this as usize)).cloned());
    let Some(twin) = twin else { return };
    if level >= twin.levels {
        return;
    }
    if twin.dirty.fetch_or(1 << level, Relaxed) & (1 << level) == 0 {
        STATS[1].fetch_add(1, Relaxed);
    }
    crate::texture::host_written(this);
    list.keep(&twin.texture);
}

/// Before a shader of `list` reads title texture `this`: the levels its twin
/// was written at since the last time are copied into its host copy. The
/// host copy is left in the copy destination state (the caller asks for the
/// state it reads in).
pub(crate) fn flush(list: &HostList, this: This) {
    let twin = TWINS.lock().unwrap_or_else(|e| e.into_inner()).as_ref().and_then(|t| t.get(&(this as usize)).cloned());
    let Some(twin) = twin else { return };
    let dirty = twin.dirty.swap(0, Relaxed);
    if dirty == 0 {
        return;
    }
    let Some(copy) = crate::resource::host_copy(this) else { return };
    // SAFETY: a live texture.
    let host_levels = u32::from(unsafe { copy.texture.GetDesc() }.MipLevels);
    let levels: Vec<u32> = (0..twin.levels)
        .filter(|&level| dirty & (1 << level) != 0)
        .filter(|&level| {
            let fits = level >= copy.base && level - copy.base < host_levels;
            if !fits {
                STATS[3].fetch_add(1, Relaxed);
            }
            fits
        })
        .collect();
    if levels.is_empty() {
        return;
    }
    const COPY_DEST: u32 = 0x400;
    crate::list::ensure_state(list, this, COPY_DEST);
    let barrier = |before, after| crate::host::transition(&twin.texture, before, after);
    // SAFETY: an open list; the twin and the host copy live while the list
    // does (`keep`, the list's states).
    unsafe {
        list.list.barriers(&[barrier(D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_COPY_SOURCE)]);
        for &level in &levels {
            let to = location(&copy.texture, level - copy.base);
            let from = location(&twin.texture, level);
            list.list.CopyTextureRegion(&to, 0, 0, 0, &from, None);
        }
        list.list.barriers(&[barrier(D3D12_RESOURCE_STATE_COPY_SOURCE, D3D12_RESOURCE_STATE_UNORDERED_ACCESS)]);
    }
    list.keep(&twin.texture);
    let n = STATS[2].fetch_add(levels.len() as u64, Relaxed) + levels.len() as u64;
    if n <= 16 || n.is_power_of_two() {
        tracing::info!(
            resource = ?this,
            ?levels,
            base = copy.base,
            "block twin: levels written by shaders copied into the host copy (VICTORY_BLOCK_TWIN=1); since the start: {} twins, {} levels written, {n} copied, {} without a place in the host copy",
            STATS[0].load(Relaxed),
            STATS[1].load(Relaxed),
            STATS[3].load(Relaxed)
        );
    }
}

/// A copy location naming subresource `index` of `texture` (borrowed).
fn location(texture: &ID3D12Resource, index: u32) -> D3D12_TEXTURE_COPY_LOCATION {
    D3D12_TEXTURE_COPY_LOCATION {
        // SAFETY: a borrowed pointer; the location never releases it.
        pResource: unsafe { std::mem::transmute_copy(texture) },
        Type: D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,
        Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { SubresourceIndex: index },
    }
}

/// The title released `this`: its twin goes.
pub(crate) fn forget(this: usize) {
    if let Some(twins) = TWINS.lock().unwrap_or_else(|e| e.into_inner()).as_mut() {
        twins.remove(&this);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use windows::Win32::Foundation::CloseHandle;
    use windows::Win32::System::Threading::{CreateEventW, INFINITE, WaitForSingleObject};
    use windows::core::Interface;

    #[test]
    fn block_formats_and_levels() {
        assert_eq!(block_format(71), Some(DXGI_FORMAT_R32G32_UINT));
        assert_eq!(block_format(80), Some(DXGI_FORMAT_R32G32_UINT));
        assert_eq!(block_format(98), Some(DXGI_FORMAT_R32G32B32A32_UINT));
        assert_eq!(block_format(77), Some(DXGI_FORMAT_R32G32B32A32_UINT));
        assert_eq!(block_format(28), None);
        // 256x256 with 9 levels: 256 down to 4 are whole blocks.
        assert_eq!(block_levels(256, 256, 9), 7);
        assert_eq!(block_levels(512, 256, 10), 7);
        assert_eq!(block_levels(4, 4, 3), 1);
        assert_eq!(block_levels(2, 2, 2), 0);
    }

    #[test]
    fn the_level_of_views_in_either_shape() {
        // As the title made them in run 12: a shader resource view's shape.
        assert_eq!(view_level(&[71, 4, 0x1688, 0, 0, 15, 0, 0, 0, 0]), 0);
        assert_eq!(view_level(&[72, 4, 0x1688, 0, 3, 15, 0, 0, 0, 0]), 3);
        // A D3D12 unordered access view: the level in word 2.
        assert_eq!(view_level(&[71, 4, 2, 0, 0, 0, 0, 0, 0, 0]), 2);
        // A placed BC7 texture, a BC1 one, a buffer, and an uncompressed texture.
        assert!(is_block_texture(&[3, 9, 0, 0, 512, 0, 512, 0x8_0001, 98, 1, 0, 261, 0x30_0000, 0]));
        assert!(is_block_texture(&[3, 9, 0, 0, 32, 0, 128, 0x4_0001, 71, 1, 0, 261, 0x30_0000, 0]));
        assert!(!is_block_texture(&[1, 0, 0, 0, 4096, 0, 1, 0x1_0001, 71, 1, 0, 1, 0, 0]));
        assert!(!is_block_texture(&[3, 0, 0, 0, 64, 0, 64, 0x1_0001, 28, 1, 0, 261, 0, 0]));
    }

    fn buffer(device: &ID3D12Device, kind: D3D12_HEAP_TYPE, bytes: u64, state: D3D12_RESOURCE_STATES) -> ID3D12Resource {
        let mut made: Option<ID3D12Resource> = None;
        // SAFETY: plain creation.
        unsafe {
            device
                .CreateCommittedResource(
                    &D3D12_HEAP_PROPERTIES { Type: kind, ..Default::default() },
                    D3D12_HEAP_FLAG_NONE,
                    &D3D12_RESOURCE_DESC {
                        Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
                        Width: bytes,
                        Height: 1,
                        DepthOrArraySize: 1,
                        MipLevels: 1,
                        SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
                        Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
                        ..Default::default()
                    },
                    state,
                    None,
                    &mut made,
                )
                .unwrap();
        }
        made.unwrap()
    }

    /// Blocks written into a twin come out of the block-compressed texture
    /// unchanged, through the copy [`flush`] records: BC1 through
    /// `R32G32_UINT` and BC7 through `R32G32B32A32_UINT`, at level 1 of two.
    #[test]
    fn blocks_go_from_the_twin_into_the_compressed_texture() {
        let Some(host) = crate::host::host() else {
            return; // no host GPU here
        };
        let device = &host.device;
        for (bc, block) in [(DXGI_FORMAT_BC1_UNORM, 8u64), (DXGI_FORMAT_BC7_UNORM, 16)] {
            let uint = block_format(bc.0 as u32).unwrap();
            // A 32x32 texture, two levels: 8x8 and 4x4 blocks.
            let twin = make(device, 8, 8, 2, uint).expect("a twin");
            let mut compressed: Option<ID3D12Resource> = None;
            // SAFETY: plain creation.
            unsafe {
                device
                    .CreateCommittedResource(
                        &D3D12_HEAP_PROPERTIES { Type: D3D12_HEAP_TYPE_DEFAULT, ..Default::default() },
                        D3D12_HEAP_FLAG_NONE,
                        &D3D12_RESOURCE_DESC {
                            Dimension: D3D12_RESOURCE_DIMENSION_TEXTURE2D,
                            Width: 32,
                            Height: 32,
                            DepthOrArraySize: 1,
                            MipLevels: 2,
                            Format: bc,
                            SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
                            ..Default::default()
                        },
                        D3D12_RESOURCE_STATE_COPY_DEST,
                        None,
                        &mut compressed,
                    )
                    .unwrap();
            }
            let compressed = compressed.unwrap();
            // Level 1: 4x4 blocks, rows of 256 bytes (the pitch alignment).
            const PITCH: u64 = 256;
            let rows = 4u64;
            let upload = buffer(device, D3D12_HEAP_TYPE_UPLOAD, PITCH * rows, D3D12_RESOURCE_STATE_GENERIC_READ);
            let back = buffer(device, D3D12_HEAP_TYPE_READBACK, PITCH * rows, D3D12_RESOURCE_STATE_COPY_DEST);
            let pattern = |row: u64, at: u64| (row * 131 + at * 7 + 3) as u8;
            // SAFETY: the upload buffer's mapping, `PITCH * rows` bytes.
            unsafe {
                let mut data = std::ptr::null_mut();
                upload.Map(0, None, Some(&mut data)).unwrap();
                let bytes = std::slice::from_raw_parts_mut(data.cast::<u8>(), (PITCH * rows) as usize);
                for row in 0..rows {
                    for at in 0..4 * block {
                        bytes[(row * PITCH + at) as usize] = pattern(row, at);
                    }
                }
                upload.Unmap(0, None);
            }
            let footprint = |format: DXGI_FORMAT, width: u32, height: u32| D3D12_PLACED_SUBRESOURCE_FOOTPRINT {
                Offset: 0,
                Footprint: D3D12_SUBRESOURCE_FOOTPRINT { Format: format, Width: width, Height: height, Depth: 1, RowPitch: PITCH as u32 },
            };
            let at_buffer = |b: &ID3D12Resource, f: D3D12_PLACED_SUBRESOURCE_FOOTPRINT| D3D12_TEXTURE_COPY_LOCATION {
                // SAFETY: a borrowed pointer.
                pResource: unsafe { std::mem::transmute_copy(b) },
                Type: D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT,
                Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { PlacedFootprint: f },
            };
            // SAFETY: objects of our own, waited for before they go.
            unsafe {
                let queue: ID3D12CommandQueue = device
                    .CreateCommandQueue(&D3D12_COMMAND_QUEUE_DESC { Type: D3D12_COMMAND_LIST_TYPE_DIRECT, ..Default::default() })
                    .unwrap();
                let allocator: ID3D12CommandAllocator = device.CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT).unwrap();
                let list: ID3D12GraphicsCommandList =
                    device.CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, &allocator, None).unwrap();
                let t = |r: &ID3D12Resource, a, b| crate::host::transition(r, a, b);
                // The shader's part, as a copy: blocks into the twin's level 1.
                list.ResourceBarrier(&[t(&twin, D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_COPY_DEST)]);
                list.CopyTextureRegion(&location(&twin, 1), 0, 0, 0, &at_buffer(&upload, footprint(uint, 4, 4)), None);
                list.ResourceBarrier(&[t(&twin, D3D12_RESOURCE_STATE_COPY_DEST, D3D12_RESOURCE_STATE_UNORDERED_ACCESS)]);
                // What `flush` records.
                list.ResourceBarrier(&[t(&twin, D3D12_RESOURCE_STATE_UNORDERED_ACCESS, D3D12_RESOURCE_STATE_COPY_SOURCE)]);
                list.CopyTextureRegion(&location(&compressed, 1), 0, 0, 0, &location(&twin, 1), None);
                list.ResourceBarrier(&[t(&twin, D3D12_RESOURCE_STATE_COPY_SOURCE, D3D12_RESOURCE_STATE_UNORDERED_ACCESS)]);
                // Read the compressed level back.
                list.ResourceBarrier(&[t(&compressed, D3D12_RESOURCE_STATE_COPY_DEST, D3D12_RESOURCE_STATE_COPY_SOURCE)]);
                list.CopyTextureRegion(&at_buffer(&back, footprint(bc, 16, 16)), 0, 0, 0, &location(&compressed, 1), None);
                list.Close().unwrap();
                let fence: ID3D12Fence = device.CreateFence(0, D3D12_FENCE_FLAG_NONE).unwrap();
                let event = CreateEventW(None, false, false, None).unwrap();
                queue.ExecuteCommandLists(&[Some(list.cast().unwrap())]);
                queue.Signal(&fence, 1).unwrap();
                fence.SetEventOnCompletion(1, event).unwrap();
                WaitForSingleObject(event, INFINITE);
                let _ = CloseHandle(event);
                assert!(device.GetDeviceRemovedReason().is_ok(), "the device is still there");
                let mut data = std::ptr::null_mut();
                back.Map(0, None, Some(&mut data)).unwrap();
                let bytes = std::slice::from_raw_parts(data.cast::<u8>(), (PITCH * rows) as usize);
                for row in 0..rows {
                    for at in 0..4 * block {
                        assert_eq!(bytes[(row * PITCH + at) as usize], pattern(row, at), "{bc:?} row {row} byte {at}");
                    }
                }
                back.Unmap(0, None);
            }
        }
    }
}
