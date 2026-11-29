# Plan: VIctory on NVIDIA (RTX 3070, 8 GB)

Rewritten on 2026-11-28 (day), after 45 runs, the leak hunt (run 45), offline checks of the translator and the
driver's pipelines on this card, and a reading of four more forks. The plan up to run 44, with the full history of
every work package, is in git: `git show 2283c5a:docs/PLAN-NVIDIA.md` (and before that `2218b60`).

**The user's goals**, in this order: **RAM down to 16 GB** and **room left on the card**, so that a browser or a
recorder does not push textures off it; **the picture as close to the console's as possible** (the focus since
2026-11-28); then the **frame rate** (30 fps).

The PC: Ryzen 7 5800X (8 cores, 16 threads), 32 GB RAM, page file 32 to 48 GB, GeForce RTX 3070 8 GB (driver
621.40), 1080p output, Windows 11. The Series S profile: the world drawn at 1280x720, DLSS to 1080p.

Each fact says whether it was **measured** (in a run here, or offline on this PC), **read** (in the code or in
another fork) or is a **guess**. Code is named by file and function; line numbers move. Raw data:
`out\runs\<time>\`. Work packages keep their names (A1, B10, C6, ...) across rewrites.

Contents: 0 rules and how a run goes Â· 1 where it stands Â· 2 the plan (2.1 the next runs, 2.2 the tracks, 2.3 the
test catalogue, 2.4 the picture, 2.5 the translation) Â· 3 work packages Â· 4 the runs Â· 5 other forks Â· 6 reference.

---

## 0. Rules and how a run goes

### Giving a work package to a session

> Read `docs/HANDOVER.md`, then `docs/PLAN-NVIDIA.md` sections 0 to 2 and work package **<ID>**, and carry it
> out. Keep to section 0. If you need a run, set it up and ask me to start the game.

### Rules

1. **The user starts the game; a session never does, also not when asked** (`game_scarlett_master.exe` is an
   unsigned download). Allowed, because no code of the game runs: `victory config`, `inspect`, `shader-info`,
   `shaders`, `translate` (it reads the title's files), `warm`, and `run` without `--execute`. `victory replay`
   resets this card's driver: only with the user's permission, game off. **Closing** the game when the user asks
   is fine: the window ignores a close request, so end the `victory` process (`Stop-Process`) after 90 s;
   `play-logged.ps1` still writes its summary.
2. **The game's window stays in front during a run**: when it loses focus the layer suspends and ends the title.
3. **Building**: `cargo build --locked --profile diag -p victory --features diagnostics` (about 1 minute,
   `target\diag\victory.exe`). It fails while a run holds the exe. Never build or test while the user measures:
   the PC has under 2 GB of RAM free during a run.
4. **Before a commit**: `cargo test --workspace` and `cargo xtask policy`. The test
   `switches::documented_switches_are_read` (xtask) fails when a document names a `VICTORY_...` switch the code
   does not read. Flaky under load, pass alone: `watch::port7_tests::no_write_is_lost_with_port_7`,
   `descriptor::tests::records_copied_as_bytes_are_made_at_the_next_sync`,
   `timeline::report::tests::real_waits_are_recorded_with_who_ended_them`. **Nothing of the game is ever
   committed** (`docs/asset-policy.md`).
5. **Measuring speed**: one change at a time, the same place (the first place after the intro), standing still,
   `scripts\compare-runs.ps1`. Unchanged runs spread from **94 to 112 ms** (before DLSS). **A speed claim needs
   three runs a side, alternating, or an A/B run** (section 2.3) confirmed by a second one. One run is enough for a
   picture check, a diagnostic or a memory figure. Runs with `VICTORY_ALLOC_SITES=1` (a stack walk per followed
   block) are never timing runs.
6. **Measuring memory**: the memory lines every few seconds (`copystat: memory...`), the growth line
   (`memory growth a minute over the last 10 minutes`), the memory map (every sixth memory line, or at once with
   `scripts\ask.ps1 memory`), `stats.csv` (`private_gb` is commit, `working_gb` what is in RAM). Compare standing
   still, at least ten minutes in the world.
7. **Picture check after every change to order, copies, readback or what stays on the card**: the six shots of
   section 2.4 as far as the run reaches them, at least the window (frosted glass), the phone, faces in the
   cutscene, and a short walk.
8. **New behaviour behind a switch** `VICTORY_...` with a comment where it is read. A gain confirmed by rule 5 or 6
   goes into the NVIDIA profile (`scripts\play-logged.ps1`) or the launcher's defaults (D3).
9. **Translator changes**: bump `TRANSLATOR_VERSION` (`crates/victory-shader/src/lib.rs`), then translate the
   shaders (`victory shaders`, about 2 minutes) and make the pipelines (`victory warm --used`). Every bump makes the
   driver compile every pipeline again (E2): gather translator changes into one bump.
10. **Git**: branch `a-publier`. Commit and push (`git push origin a-publier`) when the user asks. Messages in
    English with the measurement. Everything on GitHub in English; the conversation in Dutch.
11. **Upstream** is the remote `upstream` (Belobug/VIctory-Belobug-AMD, merged last at `aaf0f31`). Other forks:
    section 5; take a change by hand or by `git cherry-pick --no-commit`, and name its source.

### How a run goes

The user starts it:

```powershell
scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe [options of section 2.3]
```

`scripts\launcher.cmd` (double-click) shows a window with every option and what this PC has; `-NoGui` takes the
remembered choices (none are remembered now: `%LOCALAPPDATA%\victory\launcher.json` does not exist) and any option
on the command line; `-PrintCommand` only shows what it would run. It starts `scripts\play-logged.ps1`, which still
works alone (`-More @{NAME='value'}`). The NVIDIA profile in `play-logged.ps1`: `VICTORY_SHARED_POOL=1`,
`VICTORY_PIPELINE_SLOW_WORKERS=5`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`,
`VICTORY_TEXTURE_MAX=512`, `VICTORY_TEXTURE_LOOK_MS=500`, `VICTORY_PLACED_ORDER=1` (since run 57),
`VICTORY_SKIP_PIPELINES=02384a60fda6f2d0` (the decal defragmentation left out, since run 64; A3), since run 67
(C6) `VICTORY_PRELUDE_POOL=1`, `VICTORY_ALLOCATOR_TRIM=1`, `VICTORY_SHARED_REST_MS=1000`, `VICTORY_WINDOW_KB=1024`,
`VICTORY_WINDOW_TAILS=1` and `VICTORY_D3D12_DRED=faults` (`-Extra 'VICTORY_D3D12_DRED=light'` to hunt a device
loss), since run 73 (C6) `VICTORY_LIST_LAZY=1` and `VICTORY_LIST_LAG=8`, DLSS when NVIDIA's Streamline files are in `Documents\streamline`, `VICTORY_AMBIENT=0.8`; every run also gets `VICTORY_ASK_DIR`
(`<run>\ask`) and `VICTORY_CAPTURE_TRIGGER=1`; `victory warm --used` runs before each start. The launcher adds
`VICTORY_VRAM_HEADROOM_MB=512`.

The session follows it:

1. Before the start: the Monitor tool on `powershell -NoProfile -File scripts/watch-run.ps1 -LiveSeconds 30`. It
   waits for the run's folder, then reports each new kind of warning, a `LIVE` line every 30 s (the frame and its
   parts, the submitting thread's waits, private bytes and growth, the write-combined bytes of the last memory map,
   the card, host lists alive and idle, our lists waiting, the shared pool) and at once (`NOW`) each A/B phase,
   each answer to an ask and each capture.
2. **`out\runs\<time>\settings.txt` holds the switches of the run**: check that what the run is for is there.
3. When the user says they stand still, note the local time. Ask for more as needed:

   ```powershell
   scripts\ask.ps1 memory        # the memory lines and the memory map now ("asked: memory")
   scripts\ask.ps1 profile 20    # the busiest threads sampled for 20 s into out\runs\<time>\ask\profile-<n>.txt
   scripts\ask.ps1 stacks        # every thread's stack, in stdout.log
   scripts\ask.ps1 capture       # the next frame's picture and ops (with VICTORY_DUMP_TARGETS=1 the targets too)
   ```

   Not `memory` during a speed measurement: the map's walk takes about a second and slows other threads' memory
   calls meanwhile.
4. After two minutes (speed) or ten (memory): `scripts\compare-runs.ps1`, or `scripts\ab-summary.ps1` for an A/B
   run (section 6).
5. Write the result into section 4 and the work package.

---

## 1. Where it stands (2026-11-28)

(Since then, 2026-11-29, runs 57 to 67 in section 4: the frame 75-80 ms standing still with the card setting it,
A4 solved, the decal defragmentation left out; private memory 21.6 GB and the working set 20.6 GB in run 67, the
research and what is open in C6. The figures below are those of run 45.)

### The frame

- **Measured**: with DLSS 86.6 ms a frame, median over three runs (38, 39, 41), against 94.3 ms without (30, 40,
  42); run 43 74.6 ms, run 44 85.6 ms (more draws), run 45 81.8 ms (with `VICTORY_ALLOC_SITES`, not a timing run).
  Run 3, before this work: 249 ms. 30 fps needs some 50 ms less.
- **What sets it**: before DLSS (run 30) the submitting thread worked 86 ms a frame and waited for the card 51 ms
  of it; with DLSS (runs 38 to 42) it waited about 0 ms and worked 51 to 54 ms. Run 45: the frame line splits about
  30 ms preparing, 33 to 38 ms on the card, 17 to 20 ms copying back; the submitting thread waited **36 ms a frame
  for flights**, nearly all for two small fills of upload memory (A4, T8).

### Memory (run 45, `2026-11-28_01-41-23`, standing still in the world)

- **RAM**: 24.5 GB private (commit), 23.5 GB in memory, under 2 GB of the PC's 32 GB free. **The card**:
  6,644 MB in use of a budget of 7,179 MB (**92 %**); `nvidia-smi` 7.14 GB with other programs.
- **Where the RAM is** (the memory map): the title's own memory (its heaps 3,137 MB committed, 1,941 MB in memory;
  views of its pages 3,565 MB in memory); **five private blocks of 1 GiB** (3,954 MB, all in memory; not ours: our
  heap's biggest site is 136 MB); **write-combined memory 9,419 MB committed, 2,874 MB in memory, in 67 blocks of
  64 MB and 110 of 32 MB**, none of which our own buffers explain (C6); the shared pool's 23 to 25 blocks of 64 MB
  (1.5 GB); windows (host copies of title memory) 2.9 GB; files and mappings at host addresses 3.8 GB in memory
  (mostly second views of title memory, the same pages); our own heap 1.65 GB.
- **The command lists**: 2,046 host lists alive at the end of run 45, every one ever made, and 1,604 preludes.
  **Measured** on this card (a throwaway test): a command allocator 12 KB, a closed list on a shared allocator
  235 KB, **an open list on an allocator of its own 841 KB**, +21 KB a reset; an allocator keeps the room of its
  busiest recording. VIctory-Fast's 7900 XTX: "lists' allocators 9 GB" of 40 to 46 GB.
- **Leaks: none left.** The RAM leak (C5) is fixed and **confirmed** in run 45: standing still, private +1.6 to
  2.1 MB a minute (before +20 to 40), our own allocations 0.0, the card 0.0, handles and threads flat. The card
  never leaked (flat for three hours, run 33).

### What helped (kept)

| Change | Measured |
|---|---|
| Pipelines made ahead (`victory warm --used`), page file 32 to 48 GB | baseline 249 ms; no more running out of commit |
| `VICTORY_SHARED_POOL=1` | 249 to 211 ms |
| `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` | no more passes without room |
| `VICTORY_CARD_BUFFERS_MIN_MB=1` (title buffers on the card from 1 MiB) | **165 to 100 ms**, the biggest step |
| `VICTORY_TEXTURE_MAX=512` | 97 ms, no textures let go (loading screens blurry: B5) |
| `VICTORY_TEXTURE_LOOK_MS=500` | p95 334 to 122 ms over a run; late textures 4.0 to 3.3 s |
| Four trustno1 patches; the window's translator fix (`2da4beb386509b77`) | 97.3 ms; frosted glass back |
| DLSS in place of the title's upscaler (A5) | **94.3 to 86.6 ms**, three runs a side; hair much cleaner |
| The trustno1 merge (volumetrics widened, raw view clamp, slot heaps, probe filter), translators 5 and 6 | squares on skin and hair gone (B7); three of four refused pipelines made |
| The shapes leak fixed (`descriptor.rs` `without_filler`) | ~920 MB in three hours to nothing (C5) |

### What did not help (do not try again without a new reason)

`VICTORY_LEVELS_ON_DEMAND=1` (the card far over budget), `VICTORY_TEXTURE_ROOM_PERCENT=80` (black rooms),
`VICTORY_SUBMIT_FRAMES=2`, `VICTORY_PLACED_ORDER=1` (more glitches then; run 57: none, and it solves A4),
`VICTORY_CARD_BUFFERS_MB=1300` with
`VICTORY_CARD_WINDOWS_MB=650` (183 textures a minute let go), the host FidelityFX upscaler (A1: faster, picture
soft with artefacts), `VICTORY_SKIP_PIPELINES=c720c39d47924869` (diagnostic only). Offline: normalising the
pipeline state fields D3D12 ignores (7 of 88,594 pipelines merge, E), kelvaroq's `0033` and one case of `0047` for
the three programs of B4 (none more translated).

### What the user sees that is wrong

| What | WP |
|---|---|
| RAM 24.5 GB; the PC near full during a run | C6 |
| Textures glitch when another program takes video memory | C6 (headroom, built) |
| Rooms and the shade side of faces lit by a stand-in, not by the title's ray-traced light | B10 |
| Reflections far too bright and blue where rays miss (trustno1's finding; here a guess) | B11 |
| Textures softer than on the console (cut to 512); loading screens blurry | B12, B5 |
| The window's glass laid over Lucia; grainy hair against glass | B8 |
| The phone's screen is black | B1 |
| Faces of coloured blocks in the cutscene | B2 |
| Lucia's mouth does not move | not known: B9, B17, a capture (B4) |
| Textures late after loading, or old or black for a moment | C4, B13 |
| About 12 fps | A3, A4 |

### Built, not run yet (uncommitted until the user asks)

Tests and the asset policy pass. **On by default**, so run 46 (T1) runs all of them at once:

| What | Where | Switch | Expect |
|---|---|---|---|
| Room on the card for other programs | `host.rs` `vram_headroom` | `VICTORY_VRAM_HEADROOM_MB` (0; the launcher 512) | ~0.5 to 1 GB more free; fewer textures at once |
| Empty texture blocks kept: one per 2 GiB of budget (4 here), not 64 | `pool.rs` `spares` | always | up to 3.8 GB less empty video memory held below 85 % |
| Idle host lists let go after 10 s (the newest 32 kept) | `list.rs` `recycle`, `park`, `stale` | `VICTORY_LIST_IDLE_MS` (10,000; 0 off) | RAM: their allocators and preludes |
| Our lists waiting for a recording let go the same way | `list/thin.rs` `give_back_list` | with `VICTORY_LIST_IDLE_MS` | the lists a loading screen needed no longer stay for the run |
| New host lists left open for the title's reset (trustno1 `a7b8667`, by hand) | `host.rs` `leave_open`, `still_left_open` | `VICTORY_FRESH_OPEN=0` undoes it | about 1 ms a frame off the submitting thread |
| A submission's batch kept per thread (trustno1 `19720fe` in part, by hand) | `host.rs` `KeptBatch` | always | its tables not grown anew 16 to 28 times a frame |
| Title pipelines with the same shaders and state share one host pipeline while it lives | `pipeline/make.rs` `shared` | `VICTORY_PIPELINE_SHARE=0` undoes it | fewer pipeline objects and loads |
| Lists' `Indirects`, `states`, `notes` give back room four times too big | `host/indirects.rs`, `HostList::reset` | always | the last creep `memory by site` found |
| The heap pass's slots deduped (VIctory-Fast `79a92c7`) | `draw.rs` `heap_buffer_pass` | always | CPU: no slot looked at twice |
| Asks while the title runs (memory, stacks, profile) | `apps/victory/src/run.rs` `asks`; `scripts/ask.ps1` | `VICTORY_ASK_DIR` (set by `play-logged.ps1`) | section 0 |
| The capture trigger in every run | `capture.rs` | `VICTORY_CAPTURE_TRIGGER=1` (set by `play-logged.ps1`) | `scripts\ask.ps1 capture` |
| A refused wave64 program names the instruction | `victory-shader` `emit/mod.rs` `say_lane_refusal` | diagnostics builds | `compute wave operation at ...` |
| Heap profile by call site; growth line with handles; `memory, placed views` | `copystat.rs` | `VICTORY_ALLOC_SITES=1` for the profile | names what still grows |
| The launcher; `watch-run.ps1 -LiveSeconds`, `-Replay`; `ab-summary.ps1` | `scripts/` | | section 0, 2.3 |
| A4: constant buffers behind a copy at its place read on the card at their place (on), and cuts behind the copy's list (the NVIDIA profile) | `host/place.rs` `place_constants`, `draw.rs`; `scripts/play-logged.ps1`, `host/card_steps.rs` `cut_for` | `VICTORY_CONSTANTS_IN_PLACE=0`, `-Extra 'VICTORY_PLACED_ORDER=0'` undo them | the two fills (`+0xb0`, `+0xf0`) no longer wait for flights; the line `refused for a copy at its place (A4)` (diagnostics) names what is in the way when one is refused |

**Built on 2026-11-29 (day), not run yet** (the research of that day: C6 and B10). Translator version 7 (the
ray test as the GPU vendor's own emulation has it); after it `victory shaders` (25,787 translated, 198 not, as
before) and `victory warm --used` (3,113 pipelines in 312 s, 4 without a host pipeline) were run.

| What | Where | Switch | Expect |
|---|---|---|---|
| Ray tracing: a structure's compacted size is in its slot when the title reads it (the builder's prebuild size, put there at the batched build's call; the builder's own late store kept out) | `dxr.rs` (trustno1-coder `801070ae`, PR #718), `apps/victory/src/run.rs` `BuilderWatch`, `shadow.rs` `put_changed` | `VICTORY_BVH_SIZE_ANSWER` (on with the builder; `0` off) | the known gap of B10: dynamic structures no longer copied over their neighbours; trustno1: 84.2 to 68.6 ms a frame with rays (RTX 5080) |
| Ray tracing: the title's small copies out of the builder's size slots go behind their list, from title memory once the card's bytes landed | `host/place.rs` `late_size_copy`, `list.rs` `buffer_copy`, `memory.rs` `in_size_pages`, `queue.rs` `Written::From` (trustno1-coder `655611b6`) | `VICTORY_BVH_SIZE_COPY=1` (set by the launcher's `-RayTracing`) | trustno1: to 50.8 ms a frame with rays |
| Ray tracing: a packed structure that replaces another at the same address keeps its pages | `memory.rs` `replaced` (trustno1-coder `49269a79`) | always | no rays walking packed bytes until their iteration limit (frames of seconds when streaming in fast) |
| The ray test as the hardware: box planes by the direction's sign (an inverted box is never entered), entry clamped to the origin, the extent inclusive, GPURT's sorting network and swap rule, all ones for instance and procedural nodes | `victory-shader` `bvh.rs`, `emit/intersect.rs`; translator 7 | always | fewer wrong walks (light leaks, black patches); the trace programs' DXIL changes, the rest stays the same (the driver's cache and the pipeline library keep them) |
| Ray walkers with fewer looks in the directory of title memory: a load by address of a page an earlier load looked up takes that look's view; a 128-byte node's second half and a triangle step take the first look; entering an instance one step instead of nine | `victory-shader` `emit/lower.rs` `memory_near`, `emit/intersect.rs` (trustno1-coder `f7de45ee`; fxceless `f299fba` measured cheaper walkers on an RTX 4070) | `VICTORY_MEMORY_NEAR` (on; `0`: every load looks; in the shader cache's key) | less of the card's time in the 64 trace programs |
| Pages taken from faults are a budget held at once, the oldest given back past it, not a limit for the run (2,048: run 48 reached it, after which every page rays came to read zeros for good) | `memory.rs` `room_for_fault` (after fxceless `3e573d2`) | `VICTORY_MEMORY_FAULT_PAGES` (4,096 pages, 256 MB) | no black places with rays after minutes of play; the line `title memory by address` says how many are held and given back |
| A summary of the copies to a place of a structure's compacted size every 600 frames: those of a structure whose size never came, made while the size's place held another value, and landing on another copy | `memory.rs` `trace` (trustno1-coder `3cf71f5b`) | `VICTORY_BVH_TRACE=1` (diagnostics) | `bvh trace summary`: with `VICTORY_BVH_SIZE_ANSWER` a copy made from our answer counts as "another value" (the answer is the most a structure can take): copies landing on others are the measure |
| Who reserves the big private blocks: every reservation of 16 MiB or more followed with its stack (KernelBase's and every module's import entries of `NtAllocateVirtualMemory(Ex)`), named on the memory map | `bigalloc.rs`, `copystat.rs` `log_memory_map` | `VICTORY_BIG_ALLOCS=1` (diagnostics) | the line `memory map, who reserved the private allocations of 16 MiB and more`: the owner of the five 1 GiB blocks and the 32 MB ones (C6) |

**Off by default**, for runs of their own (section 2.3):

| What | Where | Switch | Expect |
|---|---|---|---|
| Host lists fitted to recordings: a recording takes the idle list whose allocator has its room already | `list.rs` `fit`, `fresh_list`; `list/thin.rs` `back_list`; `host/rec.rs` `uses`, `room` | `VICTORY_LIST_FIT=1` | RAM and commit: the write-combined blocks (C6) |
| A recording's list of ours goes back once its submission took what it recorded | `list/thin.rs` `Recording::sent`; `queue/behind.rs` `unfold` | `VICTORY_THIN_BACK_EARLY=1` | fewer host lists alive (run 45: 2,046). Run 58b: no RAM gain beside `PLACED_ORDER`: keep it off |
| Shared buffers' pieces rest shorter | `pool.rs` `shared_rest` | `VICTORY_SHARED_REST_MS` (2,500) | at 1,000 about 380 MB less held by the shared pool |

**Built on 2026-11-29 (afternoon), run together in run 72** (the research after runs 69 to 71: C6 and B10; section 4). Off by default; run 72
(T29) turned them on together. Tests and the asset policy pass; no translator change (no `victory shaders`).

| What | Where | Switch | Expect |
|---|---|---|---|
| A submitted list keeps no host list until it is reset: no new, empty host list (with the room its allocators kept) waits in each list between its submission and its next recording | `list.rs` `lazy`, `detach`, `detach_parts`, `reset` (trustno1-coder `804fc9af`, by hand) | `VICTORY_LIST_LAZY=1` (in the NVIDIA profile since run 73, with `LIST_LAG=8`) | fewer host lists alive (run 71: 1,911); the memory line says how many lists took one at their reset |
| Host lists that ran wait fewer flights before their reset and reuse (the objects' bury lag of 64 flights, some four frames of lists, held them) | `host.rs` `list_lag`, `land` | `VICTORY_LIST_LAG=<flights>` (unset: the bury lag) | at 8: some 700 fewer host lists alive; the memory line `memory, command memory` counts those waiting |
| How each compacted-size query of a batched build was answered: with the size told to the title, asked again, or not (no size for the shape, unreadable, the slots' bound), and the builder's late stores kept off answered slots | `dxr.rs` `COUNTS`, `line` | with `VICTORY_BVH_SIZE_ANSWER` (on with the builder) | the line `compacted sizes at the builder's call`: whether the loading's copies over their neighbours are queries left unanswered (B10) |
| With rays, the stand-in keeps the traced diffuse light between two multiples of its estimate (without rays 1 and 4, as before); the air stays the title's | `ambient.rs` `band`, `after`, the raise pass's `least` (trustno1-coder `388714ee`, by hand) | `VICTORY_AMBIENT_RT=<least>,<most>` | no black patches or blown-out light where the structures are partly wrong (the loading, the first cutscene) |
| The title's 8-byte copies out of the size slots are taken at its call (with `VICTORY_THIN` too): the slot's answer and its generation; when the list has run they copy the builder's own size only if no other answer was put into the slot since, else they write the answer of their call (the most that structure may take) | `host/place.rs` `sizes_at_call`, `list.rs` `size_at_call`, `copy_buffer_taken`, `list/thin.rs` `copy_buffer_region`, `queue.rs` `Written::Size`, `dxr.rs` `ANSWERS` | `VICTORY_BVH_SIZE_COPY=2` (`1` as before; `-Extra` wins over the launcher's `1`) | no copies over their neighbours in the loading, where the ring of slots comes round within a frame (B10); the same compacted sizes standing still |

**Built on 2026-11-29 (evening), run in run 73, off by default since run 74** (after run 72: textures late with rays). Tests pass. Run 73: the room was 0 in every line standing still and textures made again fell from 158 to 9 a minute, but private rose 0.4-0.8 GB (the PC's memory shared with the card), the first cutscene stalled up to 4.1 s a frame and textures that waited showed later (8.0 s against 3.0 and 6.2); run 74 with the room kept: 0.8 s (section 4). Turned off by default (the user's choice); `-Extra 'VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=20000'` turns it on.

| What | Where | Switch | Expect |
|---|---|---|---|
| The room kept for render targets is given up once they hold half of it and have not grown by 64 MiB for 20 s; it comes back when they grow again (readmet3xt-lab `21b040da` by hand) | `resource.rs` `targets_room_kept`, `targets_seen`, `targets_kept`; the line `memory of textures` names what is weighed beside the card's use | `VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS` (unset or 0: kept for the run, as before; runs 73-74: 20,000 cost RAM and the cutscene) | run 72 with rays: 646 MB kept for targets that never came (1,900 less their 1,254) put the card over the line where idle textures go (85 %: 6,624 MB in use, 1,549 of it free texture blocks, + 646 against 5,647): 234 let go and 158 made again a minute standing still, uploads waiting 588 ms for room. Without it 5,075 against 5,647: none let go (as run 71 without rays: 0 a minute) |

---

## 2. The plan

### 2.1 The next runs

Runs 46 to 67 are done (section 4). Next, in order (68 and 69 after the research of 2026-11-29, day: C6 and B10):

| Run | Test | Start it with | For |
|---|---|---|---|
| ~~58b~~ | C6 + A4 | done (section 4): `THIN_BACK_EARLY` stays off |
| ~~59~~ | A3 | done (section 4): the passes ranked; `compute 02384a60fda6f2d0` is the decal heap's defragmentation |
| ~~61~~ | A3 | done (section 4): leaving the defragmentation out, about 2 to 6 ms, not proven; the picture fine |
| ~~62~~ | A3, with | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing:$false -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title` | the decal defragmentation **on** (as run 57): the second run of that side |
| ~~63~~ | A3, without | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing:$false -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -Extra 'VICTORY_SKIP_PIPELINES=02384a60fda6f2d0'` | **left out**: the third of that side (60b, 61) |
| ~~64~~ | A3, with | as run 62 | done (section 4): the sides do not overlap; leaving the defragmentation out is about 5 ms a frame faster standing still; in the NVIDIA profile since |
| ~~65~~ | A3 | `... -Extra 'VICTORY_GPU_TIMING=1; VICTORY_D3D12_DRED=1'` | done (section 4): the passes ranked again without the defragmentation; on top the culling of trees, 4.5 ms standing still |
| ~~66~~ | A3 | done (section 4): over ten minutes OFF about 2 ms faster (20 of 29 pairs), but the first five minutes the other way; turned off in the launchers as trustno1-coder did |
| ~~67~~ | T25 | done (section 4): private -2.4 GB, the working set -2.3 GB, the frame no slower |
| (67, as run) | T25 | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing:$false -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -WindowKb 1024 -WindowTails -Extra 'VICTORY_PRELUDE_POOL=1; VICTORY_ALLOCATOR_TRIM=1; VICTORY_SHARED_REST_MS=1000; VICTORY_D3D12_DRED=faults; VICTORY_MEMORY_MAP=6'` | the RAM research of 2026-11-29 in one run (C6): ten minutes standing still at the usual place, against run 66 |
| (66, as run) | A3 | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing:$false -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -Extra 'VICTORY_CARD_AWAKE=turns'` | the profile's `VICTORY_CARD_AWAKE=1` (a compute job kept running on a second queue) on and off by turns of 20 s (`host/awake.rs`); trustno1-coder `42c064de` (#771) measured it slower in the game (RTX 4070 Ti SUPER: 17.4 fps on, 19.0 off; the card's work 42.1 against 37.8 ms) and turned it off. Ten minutes standing still; the frame lines grouped by the last `kept awake, by turns` line |
| ~~68~~ | T26 | done (section 4): the five 1 GiB blocks are the NVIDIA driver's (four, reserved from our `Host::new_list` and `Host::submit`: its memory for command lists) and its shader compiler's (one) |
| ~~69~~ | T27 | done (section 4): rays a quarter faster, the sizes right, the card full | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -Extra 'VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1'` | the title's ray tracing with the fixes of 2026-11-29 (B10), the line `bvh trace summary` every 600 frames (copies landing on others): the shots (3), (4) and (6) against runs 48 and 49 (light, black patches, light leaks), the frame, the line `title memory by address` (pages touched that had no copy: 410-420 a frame in run 48), the card and RAM; ten minutes in the world |
| ~~70~~ | T28 | done (section 4): no gain, stays off | `-RayTracing -Extra 'VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1; VICTORY_MEMORY_CARD_MB=768'` | |
| ~~72~~ | T29 | done (section 4): private 24.4 to 22.2 GB standing still, the frame 101.8 to 92.9 ms (one run, 7 % fewer draws: to confirm); textures still wait for room | `-RayTracing -Extra 'VICTORY_LIST_LAZY=1; VICTORY_LIST_LAG=8; VICTORY_LIST_IDLE_MS=5000; VICTORY_ALLOCATOR_TRIM_S=10; VICTORY_AMBIENT_RT=0.4,4; VICTORY_BVH_SIZE_COPY=2; VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1; VICTORY_MEMORY_MAP=6'` | |
| ~~71~~ | T12 | done (section 4): no gain (paired +0.1 ms), stays off | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing:$false -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -Extra 'VICTORY_AB=10,VICTORY_UP_QUEUE'` | the preludes' copies up on a copy queue of their own, on and off every 10 s; ten minutes standing still, `ab-summary.ps1` (a gain holds when grouped and paired medians agree); picture check (textures and copies right in both phases) |
| ~~73~~ | T30 | done (section 4): textures made again 158 to 9 a minute, the targets' room 0 standing still; but 0.7 GB more of the PC's memory shared with the card, the cutscene stalled longer, the frame of run 72 not confirmed (100.1 ms) | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -Extra 'VICTORY_LIST_LAZY=1; VICTORY_LIST_LAG=8; VICTORY_LIST_IDLE_MS=5000; VICTORY_ALLOCATOR_TRIM_S=10; VICTORY_AMBIENT_RT=0.4,4; VICTORY_BVH_SIZE_COPY=2; VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1'` |
| ~~74~~ | T31 | done (section 4): with the room kept private 0.4 GB lower, the cutscene's longest frame 0.8 s (73: 4.1), the frame 94.6 ms (73: 100.1), but textures made again 108 a minute (73: 9) | `scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title -Extra 'VICTORY_LIST_LAZY=1; VICTORY_LIST_LAG=8; VICTORY_LIST_IDLE_MS=5000; VICTORY_ALLOCATOR_TRIM_S=10; VICTORY_AMBIENT_RT=0.4,4; VICTORY_BVH_SIZE_COPY=2; VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1; VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=0'` (without the list switches once they are in the profile) | run 73 with the targets' room kept for the run, as run 72 but without the memory map: against run 73 standing still, the PC's memory shared with the card (`video memory as the system counts it`; 73: 7,792 MB, 72: 7,075), private, textures made again and shown after waiting, and the first cutscene's longest frames (73: 4.1 s, 72: 1.05) | run 72's switches (in the launcher's command until they are in the profile) and the targets' room given up (on by default): against run 72 standing still (ten minutes at the usual place): `textures let go` and `made again` a minute, `texture shown after waiting`, `waited: memory there to upload`, the line `memory of textures` (kept for render targets 0 once the world is made); the first cutscene and how fast the textures come in the loading; private and the frame as run 72 (a second run of T29's switches: the frame's 92.9 ms confirmed or not) |

Run 58 (done as 58b): stand still at the usual place for five minutes (note the time); read private and RAM free against run 57
(22.94 GB, standing from 23:29:16), `host lists alive`, the line `submissions with a copy at its place in the
way` (cut, none refused) and the `waited for flights` lines (no `+0xb0`, `+0xf0`), textures after waiting
(`compare-runs.ps1`). Run 59: read `the card's time by list` and `the card's time by command (timing run)`; the
longest passes are A3's targets.

### 2.2 The tracks

**C. Memory: RAM to 16 GB, room on the card.** T1, T2, T3, T4, T5, T6, T7 (section 2.3); then C6's next code
(a texture's lower levels instead of none when the card runs short: kelvaroq `0054`, fxceless `2eade68`; preludes
from a pool once it is known how many are in flight); C4 (textures late after loading); C2 (host copies of textures
whose memory is gone).

**B. The picture: as close to the console's as possible.** Section 2.4. Order: B10 (the title's own ray-traced
light: a run first, nothing to build), B11 (reflections without rays until B10 holds), B12 (textures as sharp as on
the console), B9 (the pipelines of device method `0x1c8`), B17 (a refused effect), then B8, B1, B13, B2, B14, B4
(the console's own upscaler), B15, B16.

**A. Frame rate.** A4 first (T8: the wait for flights; then T9 to T12), A3 (rank the card's passes with
`VICTORY_GPU_TIMING`), E5 (the list calls).

**E. The translation: shaders, pipelines, list calls.** Section 2.5.

**D. Tools and defaults.** D1 the measuring protocol, D2 the tools that read runs, D3 the profile and the
launcher's defaults for 8 GB cards once measured.

### 2.3 The test catalogue

Every switch here is read by the code in this tree; none needs a build. Settings go after the launcher's command
of section 0 (`-Extra` takes several, separated by `;`). Memory tests: ten minutes standing still at the first
place after the intro, against T1 or run 45 (rule 6), one run each. Speed tests: an A/B run or three runs a side
(rule 5).

**A/B runs** (diagnostics builds; none made here yet). `-Extra 'VICTORY_AB=10,<switch>'` turns the switch on and
off every 10 s at a present, in the same scene, and logs each phase's frame times (`A/B phase n bits b on [..]`,
the phase's first second left out). `scripts\ab-summary.ps1 out\runs\<run> -From <hh:mm:ss> -To <hh:mm:ss>` groups
the phases of world frames by what was on, and with one switch sets each phase against the one before it
("paired": drift in the scene counts less). Ten minutes standing still are some 60 phases. A gain holds when the
grouped medians and the paired median agree and it is faster in most pairs; a second A/B run (or rule 5) confirms
it. Two switches at once (`VICTORY_AB=10,<a>,<b>`) cycle through the four combinations, without the paired line.
What can change this way (`ab::pick` in the code; named in `VICTORY_AB`, a switch no longer goes by its own
variable): `VICTORY_FILL_TITLE` (on: `=2`), `VICTORY_LANE_CORE`, `VICTORY_CACHE_CORES`, `VICTORY_JOIN_BARRIERS`,
`VICTORY_JOIN_PARTS`, `VICTORY_ASYNC_SUBMIT`, `VICTORY_ASK_NORESET`, `VICTORY_ASK_SPREAD`, `VICTORY_UP_QUEUE`,
`VICTORY_SYNC_FINE`, `VICTORY_SYNC_IN_PLACE`, `VICTORY_SPANS_QUICK`, `VICTORY_GUARD_HOT`, `VICTORY_PORT_GUARD`,
`VICTORY_PORT_GUARD_PLAN`, `VICTORY_PORT_JOURNAL`, `VICTORY_KEEP_SHOWN` (on: `2`, off: `0`),
`VICTORY_PLACED_ORDER`, `VICTORY_SHOW_NEW_LATER`, `VICTORY_UPLOAD_AHEAD`, `VICTORY_POOL_SMALL`,
`VICTORY_METER_THREAD`. Memory switches cannot be tested this way:
what they keep or free stays across phases.

| # | Goal | Settings | Why (evidence) | Read | Risk |
|---|---|---|---|---|---|
| T1 | RAM, card | none | everything of section 1 that is on by default; never run | section 2.1, run 46 | textures go once the card is past ~85 % of the smaller budget |
| T2 | RAM | `-Extra 'VICTORY_LIST_FIT=1; VICTORY_THIN_BACK_EARLY=1'` | 2,046 host lists alive at the end of run 45; 9.4 GB of write-combined memory none of ours explains (C6) | the `memory map`'s write-combined bytes and groups, `host lists alive`, `exchanged for one that fits`, `lists of ours waiting` | a recording submitted again without a reset runs nothing (it ran an empty list before) |
| T3 | RAM, speed | `-Extra 'VICTORY_D3D12_DRED=faults'` | the profile's `light` has the runtime write a breadcrumb after every command of every list and keeps `Indirects` for the report (250 MB of our heap in run 45); `faults` keeps only the faulting address, "next to nothing" (`host.rs` `dred_faults`) | private bytes; whether the five 1 GiB blocks or the groups of the `memory map` shrink; the frame | a device loss tells only the address: keep `light` for runs that hunt one |
| T4 | RAM | `-Extra 'VICTORY_SHARED_REST_MS=1000'` | the shared pool held 1,472 MB for 611 MB of buffers, some 640 MB of it pieces resting 2.5 s (C6) | `shared buffers from blocks` (blocks alive, MB held) | a list that reads a buffer through an old address reads another's bytes (no fault): picture check |
| T5 | RAM | `-WindowKb 1024`, then `-WindowKb 1024 -WindowTails` | of 3,248 MB of windows 2,287 MB were ever copied from title memory; 2,248 MB are windows of asks without a length (C1) | `memory, windows`, `memory, what holds it`, the refreshes' time | more, smaller windows: more refreshes |
| T6 | RAM | `-Extra 'VICTORY_RESIDENCY=1'` | cool_fox's budgets (`residency.rs`): with 32 GB, under 3 GiB of free RAM (run 45: 1.95 GB) texture prefetch at most 64 MiB a frame, idle scratch and staging blocks let go | the memory lines, textures late, the frame | memory given back that the card may still read (why `VICTORY_KEEP_FREED` keeps it: two device losses on 2026-11-25); later textures. After T1 to T5 |
| T7 | card | `-Extra 'VICTORY_TEXTURE_BUDGET_MB=<n>'` (VIctory-Fast `d32bc4f`), only if T1 still has textures pushed off | caps the host copies of textures picked by index instead of 90 % of the budget | `video memory`, textures let go and late | blurrier or later textures |
| T8 | speed | `-Extra 'VICTORY_AB=10,VICTORY_FILL_TITLE'` | run 45 waited 36 ms a frame for flights, for two small fills of upload memory (A4); before THIN `=2` measured 88.8 against 100.5 ms | `ab-summary.ps1`; the `waited for flights` lines | a constant a flight's shader really writes is read as it was before: flicker or wrong light, picture check |
| T9 | speed | `-Extra 'VICTORY_AB=10,VICTORY_LANE_CORE'` | the submitting thread is what a frame waits for (A4); it shares 8 cores with the title's threads and 8 that translate lists | `ab-summary.ps1`, `preparing per frame` | fewer cores for everything else |
| T10 | speed | `-Extra 'VICTORY_AB=10,VICTORY_ASK_NORESET'`, then `VICTORY_ASK_SPREAD` | the submitting thread asked the write watch 3.9 to 4.1 ms a frame (run 45) | `ab-summary.ps1`, `asking the write watch` | none known (the same pages answered) |
| T11 | speed | `-Extra 'VICTORY_AB=10,VICTORY_JOIN_BARRIERS'` | a replay saved 2.4 of 79.5 ms by joining barrier calls (`host/rec.rs`) | `ab-summary.ps1` | none known |
| T12 | speed (card) | `-Extra 'VICTORY_AB=10,VICTORY_UP_QUEUE'` | what changed in copies on the card goes up on a copy queue, not in front of the drawing queue's lists (a replay: about 5 ms of the drawing queue); counts once the card is the limit, after T8 | `ab-summary.ps1`, `on the GPU` | none known |
| T13 | speed | `-Extra 'VICTORY_THIN_THREADS=6'` against 8 (three runs a side) | run 45 translated 38,700 list calls in 424 ms of all threads a frame (inflated by `VICTORY_ALLOC_SITES`) | the THIN line, the frame | recordings translated later |
| T14 | speed | `-Extra 'VICTORY_D3D12_BACKGROUND=0'` (the first minutes in the world) | the driver compiles shaders again on background threads for minutes after pipelines are made; on AMD (run 54) 1,000 to 1,200 against 830 to 950 ms a frame. Works only in Windows' developer mode (E6) | the log line `ok=`; the frame in the first minutes | the card may keep less optimised shaders |
| T15 | picture | `-Extra 'VICTORY_AB=10,VICTORY_KEEP_SHOWN'` | a slot written with a new texture shows the old one of the same dimension until the new one is up (default `1`: only one of the same kind) (B2, C4) | pictures while the world loads | a wrong texture for a moment instead of a neutral one |
| T16 | picture | `-Extra 'VICTORY_TEXTURE_NO_WAIT=0'` | faces of coloured blocks in the cutscene (run 31; B2) | the cutscene | textures later |
| T17 | picture | `-TextureMax 1024` (after T1) | sharper textures (B12); run 8 without a cap let 2,387 textures go a minute, with the headroom and the spare blocks it may now fit | shots (1) and (4); `textures let go` a minute; the card in use | textures let go, rooms black |
| T18 | picture | `-Extra 'VICTORY_TEXTURE_MAX=auto'` (no number: the layer's own rule, 1024, then 512 from 92 % of the budget and 256 from 97 %) | the rule the profile replaced; with more room it may hold 1024 most of the time | as T17 | as T17 |
| T19 | picture | `-Upscaler title` (the title's own FidelityFX, as on the console) against DLSS | which looks more like the console (B14); without DLSS the three programs of B4 are missing | hair, edges, the window; the frame | slower, softer |
| T20 | picture | `-DlssPreset k`, then `-DlssPreset e`, against the default | sharpness and ghosting on moving hair (B14) | shots (2) and (6) | none known |
| T21 | picture | `-Console series-x` (drawn at 1920x1080) with DLSS | closer to the Series X (B14) | the shots; the frame and the card's memory | card time and memory |
| T22 | picture | `-Extra 'VICTORY_AMBIENT=1'`, then `0.6`, against the profile's 0.8 | how bright the stand-in for the title's light is, until B10 holds | shots (3) and (6) | none |
| T23 | picture | `-RayTracing` (`VICTORY_BVH_BUILDER=1`) | the title's own light, reflections and shadows (B10); every builder pipeline is made on this card (checked offline) | shots (3), (4), (6); `dropped ... a stage of the ray-tracing structure builder` goes to 0; the warning `the ray-tracing structure builder rests`; the card's time | slower (a third on AMD); a device loss is possible (B10) |
| T25 | RAM | `-WindowKb 1024 -WindowTails -Extra 'VICTORY_PRELUDE_POOL=1; VICTORY_ALLOCATOR_TRIM=1; VICTORY_SHARED_REST_MS=1000; VICTORY_D3D12_DRED=faults; VICTORY_MEMORY_MAP=6'` | the research of 2026-11-29 (C6): preludes pooled, allocators taken anew every 30 s, T4, T5 and T3 at once; the map every 30 s for the five 1 GiB blocks | against run 66 standing still: private, in memory, the map's write-combined and 64 MB groups, windows, `memory, command memory`; when the 1 GiB blocks appear; the frame; textures late; the picture | five changes in one run: a fault or a slower frame is not pinned on one (then one at a time) |
| T26 | RAM | `-Extra 'VICTORY_BIG_ALLOCS=1; VICTORY_MEMORY_MAP=6'` | five private blocks of exactly 1 GiB (3.3 GB, run 67) and 86 of 32 MB (1.3 GB) that no kind of ours explains; their committed part moves by some 200 MB between maps while standing still, and no pipeline was compiled in run 67 (all 2,825 loaded from the library), so they are in use every frame (C6) | the line `memory map, who reserved the private allocations of 16 MiB and more`: the module and our call that reserved each group; `not followed` (the kernel's mappings for the card) | every reservation goes through a wrapper (a load and a compare; a stack walk for those of 16 MiB and more) |
| T27 | picture, RAM, speed | `-RayTracing -Extra 'VICTORY_BIG_ALLOCS=1'` | runs 48 and 49 had the title's light but 7 fps, +3 GB of RAM and textures late; the fixes of 2026-11-29 (B10) mend the known gap of the structures' sizes and the ray test's semantics | shots (3), (4), (6); `title memory by address` (pages with no copy a frame); the frame and the card's time; private, the card, textures late | a device loss (B10); slow |
| T28 | card | with T27: `-Extra 'VICTORY_MEMORY_CARD_MB=768'` | ray tracing's arenas took 1,059 MB of the card (run 48) beside the textures, which then waited for room (7,414 slots, run 49); past the cap the arenas' card side is in the PC's memory, read over the bus | textures late and let go; the card's time; `title memory by address` | slower rays |
| T29 | RAM, picture | `-RayTracing -Extra 'VICTORY_LIST_LAZY=1; VICTORY_LIST_LAG=8; VICTORY_LIST_IDLE_MS=5000; VICTORY_ALLOCATOR_TRIM_S=10; VICTORY_AMBIENT_RT=0.4,4; VICTORY_BVH_SIZE_COPY=2; VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1; VICTORY_MEMORY_MAP=6'` | 1,911 host lists alive in run 71, on average 4.4 MB of write-combined memory and 1.7 MB of the driver's command memory a list (8.4 and 3.2 GB); some 700 of them waiting out the bury lag after their run and hundreds held empty in lists between a submission and the next reset (C6); in the loading the ring of 387 size slots comes round within a frame (653 queries in one), and copies of other structures' sizes land on their neighbours; the traced light black or blown out where structures are wrong (B10) | the memory lines and the map against runs 69 to 70; `memory, command memory`; `compacted sizes at the builder's call` (its copies from title memory and with the answer of their call) and `bvh trace summary` in the loading; the first cutscene; the frame | six changes at once: a slower frame or a fault is not pinned on one (then one at a time); a list recorded without a host list would drop its commands (missing draws); with `SIZE_COPY=2` structures built in a burst take the most they may (more of the title's memory) |
| T30 | picture (textures), card | run 72's switches; the targets' room given up once they settle (on by default) | run 72: textures late with rays, 234 let go and 158 made again a minute standing still: the 646 MB kept for targets put the card over the sweep's line (C6) | `memory of textures` (the room weighed), textures let go and made again, shown after waiting; the frame and private against run 72 | targets made later (a cutscene's) find less room: the reserve comes back on 64 MiB of growth, the room line stays at 90 % |
| T31 | RAM, card | run 73 with `VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=0` (the room kept for the run) | run 73: made again 9 a minute (72: 158), but the PC's memory shared with the card 0.7 GB higher and the first cutscene's frames up to 4.1 s (72: 1.05); one run each | `video memory as the system counts it` (shared), private, the map's write-combined and 64 MB blocks, textures made again and shown after waiting, the cutscene's longest frames | none: it is run 72's setting |
| T24 | picture | the reflection stand-in's switch, once B11 is ported (named `..._AMBIENT_SPECULAR=<share>[,<sky>]` in trustno1's tree) | the sky's light in reflections where rays miss (B11) | eyes, floors, windows on shots (1) and (6) | off by default there |

### 2.4 The picture: as close to the console's as possible

**The reference.** On the console the title lights its world by ray tracing (`docs/fork-ray-tracing.md`, read):
the indirect light (probes, bounce), the reflections, and the shadows of lamps and sun. It builds and refits its
dynamic structures every frame with the 52 compute programs of `XboxBvhBuilder.dll` and traces them in 64 programs
of its own (no ray-tracing API: compute shaders and one hardware node test, which this fork emulates). Its
textures are whole (no cap), streamed in as the player moves; it upscales with its own FidelityFX to 1080p
(Series S) or more (Series X), at 30 frames a second. Everything below is measured against that.

**Where the picture here differs, and why.**

| What differs | Cause | Evidence | WP |
|---|---|---|---|
| Rooms, the shade side of faces, lamp-lit places: light that is not the title's | no ray tracing: every ray misses; `VICTORY_AMBIENT=0.8` (the profile) puts an estimate in place of the title's diffuse light (`ambient.rs`); without it they are black (run 10) | read; measured (run 10) | B10 |
| The builder off on this card | only because `VICTORY_BVH_BUILDER` is unset (`pipeline.rs` `builder_runs`): all 52 builder programs translate and make pipelines on the RTX 3070, and every program of `shaders.rpf` but the 195 unused geometry shaders translates at 32 lanes | measured offline (2026-11-28); runs 44 and 45: 250 builder stages dropped a frame, as the switch says | B10 |
| Reflections far too bright and blue: eyes glowing blue-white, blue patches on floors, windows washed out | every reflection ray misses, and `CS_RayMiss` (`06bb6e728c7c99bf`) writes the sky's light into the rays' texture, 100 to 1,000 times the room's | read (trustno1 `2db59d4`, measured in their capture `haze2`); here a guess: the overexposed window of run 8, the bright rim on hair against glass (B8) | B11 |
| Lamp and sun shadows that are ray traced: missing or soft | as above | read (fork-ray-tracing.md); not looked at here | B10 |
| Textures softer everywhere, loading screens blurry | `VICTORY_TEXTURE_MAX=512` in the profile (the 8 GB card) | measured (runs 8, 11; the user's notes) | B12, B5 |
| Pipelines the title asks for through device method `0x1c8`, never made | not implemented: the title "goes without this pipeline"; 16,384 calls or more by run 45 | measured (counts); whether the title then makes them another way is not known | B9 |
| (not a difference) device method `0x218` | a lookup of precompiled compute pipelines: on a miss the title makes the pipeline from its shader at `0x1f0` | read (kelvaroq `0047`) | B9 |
| A visual effect missing: `vfx_triangleClip:CS_CollectTriangles_Meshlets` (`6b82bc7d`) | the driver refuses its pipeline (`E_INVALIDARG`); guess: its own shared memory is the host's whole 32 KiB and the translator's exchange words come on top | measured (runs 44, 45) | B17 |
| The phone's screen black; glass black or wrong | shader writes into textures the title placed itself are not mirrored ("placed unordered texture view not mirrored (null: writes through it are lost)") | measured (the warning in every run); the link not proven | B1 |
| The window's glass over Lucia, grainy hair against glass | the glass draws test depth EQUAL on a depth target whose source already has the cut; the bright reflections above may add to it | measured (captures of 2026-11-27) | B8 |
| Textures late after loading, wrong or black for a moment | streaming waits (3.3 s), slots that show zeros meanwhile, 200 textures a run "changed after its upload with nothing to tell of it", 13 kinds of "placed texture view with no texture at its address" | measured (run 45) | B13, C4 |
| Faces of coloured blocks in the cutscene | not known | seen (run 31) | B2 |
| Three compute passes of the title's own FidelityFX upscaler missing (only without DLSS) | `amd_fidelityfx_upscaler_xbox.dll` at `0x7e680`, `0x8e6e0`, `0x95020`: a branch on a lane mask's condition in a group of 64 written for 64-lane waves | measured offline | B4 |
| Hair and edges cleaner than on the console | DLSS in place of the title's FidelityFX | measured (A5) | B14 |
| The Series S picture (1280x720 drawn, 1080p out) | the profile; the Series X profile draws more | read | B14 |
| Light too bright or dark after walking indoors; far objects flicker | inherited from the 7900 XTX fork's list | reported there | B15 |
| Brightness and colour of the output | the swap chain is SDR here; whether the title outputs HDR on the console is not known | read (no colour space in `dxgi.rs`) | B16 |
| (checked, no difference) the samplers | filter, anisotropy (1 to 16), LOD bias and clamps as the title gives them (`sampler.rs`) | read | none |

**Order and why.** B10 changes the most: the title's own light, reflections and shadows. Nothing has to be made
first (checked offline): its first step is T23 (run 47), then the builder's known gaps; it costs the card time
(about 40 ms a frame more on the RX 7900 XTX). Until it holds, B11 takes the worst of the missing rays out of the
reflections for under 0.15 ms a frame. B12 is the sharpness; it competes with the memory work for the card. B9 may be
nothing (if the title makes those pipelines another way) or a whole class of draws. B4 matters only for the
console's own upscaling (B14).

**How a picture is compared.** Fixed shots, the same in every run: (1) the opening's window shot from outside; (2)
Lucia in the playable room, side view, the pane's edge across the hair above the ear (B8, frame 4800 of run
`2026-11-27_22-50-13`); (3) the room lit by its lamps; (4) the courtyard in daylight; (5) the phone in the
cutscene; (6) a face in shade. At each, `scripts\ask.ps1 capture` saves the frame (with
`-Extra 'VICTORY_DUMP_TARGETS=1'` the render targets too); put the pictures of two runs side by side. If the user
has pictures of the same shots from the console (an own Xbox, or a recording), they go in `out\reference\`
(git-ignored) and are the yardstick. Light and reflections are judged on (3), (4) and (6); textures on (1), (4) and
the loading screen; B8 on (2).

### 2.5 The translation: shaders, pipelines, list calls

Measured offline on 2026-11-28, and read against NVIDIA's and Microsoft's advice:

| Step | Measured | What follows |
|---|---|---|
| Console programs to DXIL (`victory shaders`) | 26,084 programs of `shaders.rpf` in 102 to 112 s on 16 threads; at run time they come from the shader cache | not a limit; only a new translator version makes them again |
| The clean-up passes over the DXIL (`VICTORY_SHADER_OPT`) | none: 172.6 million host instructions; the default (`63`): 100.0 million (-42 %); with pass 64 (`127`, four dword loads as one): 98.4 million (-1.6 % more). Per program some 3,900 instructions: arithmetic 45 M, selects 12 M, bit casts 12 M, math calls 11.5 M, extracts 6 M (`VICTORY_SHADER_CENSUS`) | pass 64 is little; the selects and bit casts are where a smaller translation would come from (E4) |
| DXIL to the card's code (the NVIDIA driver) | 1,291 slow pipelines in `slow-pipelines.txt`: median 1.7 s, p90 4.3 s, longest 30 s, 50 minutes in all the first time; from the driver's cache some 8 ms | the cache must hold them (E1), and every translator version compiles them again (E2) |
| The driver's cache | `%LOCALAPPDATA%\NVIDIA\DXCache` 3.29 GB in 134 files | forums report the D3D12 cache stopping near 4 GB unless the control panel's "Shader Cache Size" is raised (anecdotal) |
| Pipelines the title makes twice | each creation made a host pipeline of its own, also for the same shaders and state; now one per key while it lives (`VICTORY_PIPELINE_SHARE`) | built: `title_pipelines` and `shared` on the line `host pipelines all made` say what it saves |
| Fields that do not count, set alike (NVIDIA's advice) | this PC's pipeline book: 88,594 different pipelines, 88,587 with those fields set alike | the title's states are consistent already: not done |
| List calls translated at run time (`VICTORY_THIN`) | run 45: 38,700 calls a frame in 424 ms of all threads (inflated by `VICTORY_ALLOC_SITES`); 6 us a call on the 12900K | the biggest of the three at run time (E5) |

Already as advised: pipelines made on worker threads at the lowest priority, one worker for passes over the screen,
a wait budget a frame (NVIDIA: create pipeline state objects on worker threads, at idle priority when there is no
hurry); a pipeline library filled by miss and update (`host-pipelines.bin`, mapped, its pages let go after the
loads); root signatures 1.1. Not for this layer: `all_resources_bound` (bit 8 of the DXIL shader flags: the layer
reads zeros through null slots on purpose), and data or descriptors marked static in the root signature (the layer
writes descriptors at submission, and shaders write what later draws of the same list read).

Sources: NVIDIA, [Advanced API Performance: Pipeline State Objects](https://developer.nvidia.com/blog/advanced-api-performance-pipeline-state-objects)
and [Shaders](https://developer.nvidia.com/blog/advanced-api-performance-shaders); Microsoft,
[background shader optimizations](https://devblogs.microsoft.com/directx/background-shader-optimizations/);
forum reports on the D3D12 cache size ([NVIDIA forum](https://forums.developer.nvidia.com/t/pre-compiled-shader-cache-cleaned-by-nvidia-driver-causing-stutter-when-launching-vulkan-apps/336196),
[AVSIM](https://www.avsim.com/forums/topic/664673-nvidia-dx-cache-location/)).

---

## 3. Work packages

### A1: The host FidelityFX upscaler (closed)
Built (`apps/victory/src/run.rs`, `VICTORY_FIDELITYFX_DIR` at any profile). Run 34: 84.5 ms, the 21 MB buffer gone,
but the picture soft with artefacts (runs 35, 36). Superseded by DLSS (A5).

### A2: The 21 MB buffer's two whole copies a frame
**Measured** (run 30): `0x1412200` bytes copied whole twice a frame (`shadow.rs` `Shadow::update` â†’
`update_free`), 46 % of host-copy traffic, bound by sixteen compute programs of the title's upscaler. With DLSS the
title's upscaler does not run; check in a DLSS run's traffic line whether the copies are gone before doing more.

### A3: Rank the card's passes by time
The card's "96 % busy" is time in its queue, not shader saturation. `VICTORY_GPU_TIMING` and the timeline rank the
passes; pick the next target by measurement. With T23 the trace passes join (B10). Run 59 ranked them: one dispatch, `compute 02384a60fda6f2d0`, takes 8.5 ms a frame (up to 13.8) of 45 to 58 ms
of noted commands; then `f22a76fcb967ee59` (indirect) 3.2, `14264103296aa43a` 2.6, `cb6adcc6da2613ff` 2.2 (section 4).
**It is the title's `CS_DefragHeap_ComputeRelocations`**, the decal heap's defragmentation (trustno1-coder's
`672442b`: a wave64 program run on 32-lane host waves that meet by spinning; 11.85 ms a frame there, gameplay 45 -> 51
ms). trustno1 leaves it out by default (its leave-out switch, `02384a60fda6f2d0,731a39171b568298`, with the heat-haze
pass), "until it is fast"; nothing newer on GitHub (2026-11-29). Here diagnostics builds can do the same with
`VICTORY_SKIP_PIPELINES=02384a60fda6f2d0`. Test (run 60): standing still against run 57, and a picture check of
decals (marks on walls and roads, posters, blood) over some minutes: a heap never defragmented may lose decals
once it is full. If it holds: take trustno1's leave-out switch (`672442b`, release builds too) into the profile; making
the program fast (a wave64 meeting without spinning) is the real fix. **Measured** (runs 57 to 64, three a side,
alternating): 85.1 ms median with it, 79.4 without, the sides not overlapping; decals as always in every run of six
minutes or so. `VICTORY_SKIP_PIPELINES=02384a60fda6f2d0` is in the NVIDIA profile since 2026-11-29 (diagnostics
builds, which `play-logged.ps1` runs). Still open: decals over a long session, and release builds (trustno1's switch).
**Ranked again** without it (run 65, section 4): on top the tree culling (`InstanceCulling:CS_Tree_BatchCull`, 4.5 ms
standing still in two dispatches, exact in its translation), then the light probes and screen probes (1.7 to 2.5 ms
each). Larger than any of them is the card's time that is not the title's commands: some 21.5 ms a frame in the
title's lists beside their noted commands, 9.2 ms of preludes, 2.2 ms of compares. **What the 21.5 ms is** (read in
the code, 2026-11-29): a list's noted time runs from the stamp before its first noted command to the stamp in
`HostList::close`, so barriers and commands of ours between noted ones are already in the noted commands' times; the
rest is a list's time from `ExecuteCommandLists` on the CPU to the thread waking on the signal outside those stamps:
the sending, the card starting a list on its own (a timing run sends each list alone onto an idle card), what is
recorded before the first noted command, the signal and the wake. Bounded by a normal run: there the card is busy
the whole frame (runs 63 and 64: something of ours always queued), 79 to 80 ms without the defragmentation, of which
the title's commands take some 62: so all of the card's time outside them is at most 18 ms in a normal run against
33 in the timing run, and at least some 15 ms of it is the timing's own. **The preludes are real work**: they bring
the changed ranges of copies up from the PC's memory before a submission's lists (`preparing: copies` 44 MB a
frame, run 64), PCIe-bound, while the drawing queue does nothing else. That is what T12 (`VICTORY_UP_QUEUE`,
`host/upq.rs`) moves to a copy queue of its own, and it counts now that the card sets the frame: **next run (66): T12
as an A/B run**.

### A4: The submitting thread
With DLSS it worked 51 to 54 ms a frame and waited about 0 ms (runs 38 to 42); run 45 (not a timing run) waited
36 ms a frame for flights, for two small fills of upload memory (`+0xf0` at `0x992738280`, `+0xb0` at
`0x97aeff540`) inside 3 KB ranges that shaders declare written. `VICTORY_FILL_TITLE=2` lets such a fill go on when
no shader's write landed in its page in the last 600 frames (`host.rs` `fill_is_titles`; before THIN 88.8 against
100.5 ms): T8. Then T9 to T12; the heap pass (deduped now) and the copies back (17 to 20 ms). foxhound's
submit-thread patches (trustno1 tree, about 1 ms each): `a7b8667` taken by hand (`VICTORY_FRESH_OPEN`), `19720fe`
in part (`KeptBatch`); `2ad55e6`, `abf1020`, `4cee21f` apply no more and would be ported by hand. VIctory-Fast's
O(1) clean-shard skip in `watch.rs` (`79a92c7`) if a profile shows that query.

**Solved (run 57), by two pieces together.** Runs 52 and 53: both fills wait 35 to 45 ms a frame together, refused
by the card's steps because a copy at its place in the same submission writes what they read. Some 9 a frame stand
behind the copy **in its own list**: `place_constants` (`host/place.rs`, `VICTORY_CONSTANTS_IN_PLACE`, on) reads
them on the card at their place, as `place_source` does for textures. The rest, 0.1 to 0.3 a frame, stand in a
later list (the line `refused for a copy at its place (A4)`, runs 55 and 56): `VICTORY_PLACED_ORDER=1` (the NVIDIA
profile) cuts the submission behind the copy's list and the card does them in front of the second part
(`card_steps.rs` `cut_for`). With both (run 57) the waits are gone, the submitting thread 24 ms a frame lighter,
the frame not faster (the card sets it now: A3). Mistaken at first: `place_constants` was read as never firing
(run 54's last lines were the loading screen's; in the world it did 9 a frame), taken out after run 57, and the
waits came back in runs 58b and 60, which were blamed on `THIN_BACK_EARLY` at first; it is back since run 60.
Left to check: residency and mapping waits rose with the cuts' extra calls (16 ms a second of mapping).

### A5: DLSS in place of the title's upscaler (done)
In the profile since run 42 (86.6 against 94.3 ms). The preset: the launcher's `-DlssPreset` (B14).

### B1: The phone's screen
**Seen**: black in runs 11, 12 and 31 to 33; blue-grey in run 10 (the surface drawn, nothing on it). **Measured**:
the phone's app is drawn into a 736x1280 target nothing reads (runs 31 to 33, `VICTORY_TARGET_WATCH`). Every run
warns "placed unordered texture view not mirrored (null: writes through it are lost)" for textures of 4x4 to
1024x1024: what a shader writes into a texture the title placed itself goes nowhere (`descriptor/host.rs`, the
shortcut there). Run 12: the unordered views on block-compressed textures (method `0x238`, over 4,096 times) have
address 0 in words 10 and 11 and the shape of a shader-resource view.
Steps: (1) at the phone shot, `scripts\ask.ps1 capture` with `VICTORY_DUMP_TARGETS=1`: the ops file names the draw
of the phone's surface and the view it samples; (2) is that view one of the placed textures shaders write and that
are not mirrored, or the 736x1280 target under another view of the same memory? (3) code, depending: mirror shader
writes into placed textures (a host texture for the placed memory, which the sampling views then show), or show
the target's host copy through the view the surface samples. Done: the phone shows its app. Risk: a mirror late by
a submission shows the previous frame's screen.

### B2: Faces of coloured blocks
**Seen** in the cutscene (run 31, frame 2450). Candidates: `VICTORY_TEXTURE_NO_WAIT=1` (a texture read while its
pages move: T16), or a slot that shows another texture until the new one is up (`VICTORY_KEEP_SHOWN`; 1, the
default, shows one "of the same kind in another place or size": T15). Then a capture of the frame with the target
dumps: which texture the face samples, from which slot. Done: faces whole in the cutscene.

### B3: The window's reflection layer; B6: light in shade
Both are the missing rays: B10 (the title's own) and B11 (a stand-in for the reflections until then).

### B4: Three compute programs of the title's upscaler that do not translate
**Measured** (runs 43 to 45, and offline on 2026-11-28): `17af85f170e66f30`, `477b52e73ddeb6f2` and
`8b437ab61d8008fe` fail at GFX10 code `0x218` with "a lane mask exchanged where not every lane runs is not
supported". Offline (`VICTORY_HOST_WAVE=32 victory translate <file>`) they are the only compute programs of the
title that fail, all three in `amd_fidelityfx_upscaler_xbox.dll` (at `0x7e680`, `0x8e6e0`, `0x95020`): the title's
own FidelityFX upscaler. The reason line (`emit/mod.rs` `say_lane_refusal`) names the instruction:
`s_cbranch_scc0`, a branch on a lane mask's condition, in a group of 64 written for 64-lane waves. Here a console
wave is two host waves of 32, and a half whose lanes all skip the block never reaches the exchange the other half
waits at. Tried and taken out again (no program more translated): kelvaroq's `0033` (a mask proven empty read as 0)
and the second lane-mask case of its `0047` (a copy of a mask the entry block wrote). What would do it is
kelvaroq's `0052-wave64` (two console lanes in each host lane, so that a 64-lane wave is one host wave and needs no
exchange; some 930 lines in `crates/victory-shader`, `paired.rs`). Worth it only for the console's own upscaling
(B14, T19); with DLSS these passes do not run.

The mouth that does not move (the user's notes on run 11) is therefore not these: candidates are B9 and B17; a
capture of the talking face and its ops say which draws make the face.

### B5: Sharp loading screens
Blurry since `VICTORY_TEXTURE_MAX=512` (run 8 against run 11, the "PHIL'S" screen). Part of B12, step 2.

### B7: Blocky light on hair (solved)
Gone with the volumetric light's two programs widened (run 43).

### B8: The window's glass drawn over Lucia
**Seen**: grainy hair against glass; a straight boundary through the head along the pane's edge; in the user's
close-up, patches with straight horizontal and vertical edges above the ear.
**Measured** (captures of 2026-11-27, `VICTORY_CAPTURE_TRIGGER=1` with `VICTORY_DUMP_TARGETS=1`):
- Run `22-25-11`, frame 4516: a rear view facing the wired window; bright stippling along the right hair edge in
  the presented image and in colour target 07; glass ops 8376 and 8383 bind that target and depth 08.
- Run `22-31-23`, frame 3220, with `VICTORY_SKIP_PIPELINES=c720c39d47924869` (the glass off): the bright granular
  rim no longer apparent, but the camera further back and the room much brighter.
- Run `22-39-31`, frame 11728: both glass draws (ops 9154, 9161) test depth EQUAL, write mask 0, stencil off,
  blending on. Draw 9012 (a fullscreen triangle, pixel shader `4dd4a3d69c1bd8ca`, ALWAYS, depth writes) reads an
  R32_FLOAT target and writes the depth the glass draws test; its source already has the jagged coverage.
- Run `22-50-13`, frame 4800: the straight boundary through the head lies on the left pane edge in depth target 36;
  dispatch 2361 (`53bf43a0abccda0e`) reads it at 1280x720 and writes target 122 at 1920x1080 with the same cut, and
  in the glass-off frame 3220 the same dispatch's input also cuts across the silhouette: not the glass shader's own
  doing.
Diagnostics built and committed (`2283c5a`): the capture trigger, mesh draws' state, DLSS's input addresses in the
frame ops. Next: which depth resource DLSS gets, and whether the pane's cut is in it at evaluation; then B11 (the
bright rim may be the sky's light in the reflections).

### B9: The pipelines of device method `0x1c8`
**Measured**: at least 16,384 calls by run 45, each refused (`device.rs` `unknown_pipeline`): the title "goes
without this pipeline". **Read** (kelvaroq `0047`): method `0x218` looks up a precompiled compute pipeline (a cache
entry: our root signature, then four pairs of address and length, the first of 28 bytes); on a miss the title
makes the pipeline from its shader at `0x1f0`. The samples logged here have that shape (run 45: our root
signature, then `(â€¦141d0, 0x1c)`, `(â€¦141ec, 0x14)`, `(0x948a20000, 0x180)`, `(â€¦14200, 0x118)`, two addresses, a
64-bit hash). **Guess**: `0x1c8` is the graphics counterpart, and harmless if the title then makes the pipeline
through the ordinary graphics path. Steps: (1) a diagnostic: for each `0x1c8` refusal, whether the same thread
creates a graphics pipeline right after (both counted on the frame line); every refusal followed by a creation
closes B9; (2) if not: the first descriptions with the bytes of every pair, matched against the native programs of
shaders the cache knows, to find the stages; then the host pipeline from them (`Shader::programs`). Done: proven a
lookup, or those pipelines made.

### B10: The title's ray-traced light on this card
Goal: the console's indirect light, reflections and shadows (`VICTORY_BVH_BUILDER=1`, the launcher's
`-RayTracing`), without the stand-in. **Read** (`docs/fork-ray-tracing.md`): on the RX 7900 XTX with the builder
rooms get their indirect light (runs light-10, light-11, n19). **Measured** here: 250 builder stages dropped a frame
(the builder off). Steps:
1. Done (offline, 2026-11-28): the 52 builder programs translate and make pipelines on the RTX 3070
   (`VICTORY_HOST_WAVE=32 victory translate --pipelines XboxBvhBuilder.dll`), and every compute program of
   `shaders.rpf` translates at 32 lanes, the trace programs among them. Before the run: `victory warm --used`
   (play-logged runs it) says which pipelines the runs used this card does not make.
2. T23 (run 47): shots (3), (4), (6); the dropped builder stages go to 0; the card's time.
3. The known gaps (fork-ray-tracing.md): dynamic structures over one another (8 of 65 good in run light-10), the
   compacted size read before our submission landed. Read what fxceless changed (ray tracing on by default there
   since 2026-11-27) and kelvaroq's public `0056-raytracing.patch` (its DXR build is not public).
4. The cost: +40 ms a frame on the RX 7900 XTX (the dorm). Measure here; A3's ranking of the trace passes
   (`RaytraceVBuffer` 7.9 ms, screen probes 6.4, irradiance cache 3.5, primary probes 2.3, shadows 1.6 on AMD).
Risk: the title died within a second of the first builder submission once (pointers that were bounding-box bit
patterns): that is why the builder runs whole or not at all; captures made with the builder hung the card in a
replay (do not replay them).

**Research of 2026-11-29 (day)**, after runs 48 and 49 (the builder whole on this card, rooms lit by the title's
own light, but 7 fps, +3 GB of RAM, textures late):
- **Measured** (runs 48, 49): 1,059 MB of pages held in 19 arenas of 64 MB on the card; **read** (`shadow.rs`
  `by_address`): each arena has its CPU side in the PC's memory as well, a shared buffer of its size, most likely
  the 23 more blocks of 64 MB of run 49; 410-420 pages a frame touched that had no copy
  (`title memory by address`), at addresses such as `0x90000` and `0x3720000` that are no title memory: walks
  through garbage. The A4 wait (78-93 ms a frame for one fill) is solved since run 57.
- **Read** (trustno1-coder, since `f9dfb76`): the known gap of the structures' sizes is mended there twice:
  `801070ae` (PR #718) answers the compacted size at the builder's call from the size its prebuild method told
  the title, and keeps the builder's late store off the slot; `655611b6` puts the title's small copies out of the
  size slots behind their list. Their figures with rays on an RTX 5080: 84.2 ms, 68.6 with the first, 50.8 with
  the second. `49269a79`: a packed structure that replaces another at the same address keeps its pages (else rays
  walked packed bytes until their iteration limit, frames of seconds). Their `findings.md` (RTX 5080, before
  these): "blown-out light and black patches, more broken than without the builder". Not needed here: `b4e8a757`
  (three builder programs refused on 32 lanes there; all translate here), `14209276` (the cache key of
  a switch of rays missing at the root, which this tree does not have), `d1486134` (the wave-wide fallback, not in this tree),
  `920e4eef` (five shadow-mask programs the title never created here), `bc34ae72` (arenas counted against the
  windows' card room: ours is 0, `VICTORY_CARD_WINDOWS_MB`). Not taken yet: `388714ee` (the
  stand-in kept on as a band around the traced light while structures are partly wrong; this tree's `ambient.rs`
  differs) and `3cf71f5b` (a summary of the copies made from stale sizes, for `VICTORY_BVH_TRACE`).
- **Read** (online, the GPU vendor's own emulation of the node test, GPURT `src/shaders/IntersectCommon.hlsl`):
  the slab planes are picked by the sign of the inverse direction (so a box whose minimum lies above its maximum
  is never entered; ours took min and max and entered such a box at minus infinity whenever its pointer was not
  `0xffff_ffff`); the entry is clamped to 0 and compared with the extent inclusively, grown by some units in the
  last place (`BOX_EXPANSION_DEFAULT_AMOUNT`, value not found); the sort key is the clamped entry; the network is
  (0,2), (1,3), (0,1), (2,3), (1,2) with "swap when the second is there and nearer, or the first is not there";
  "User defined node. HW returns -1" for kinds 6 and 7. The open-source Vulkan driver's software path (this
  tree's source so far) builds its own structures, which never hold inverted boxes, so it never had to care.
- **Built** (section 1, "Built on 2026-11-29"): the three trustno1 fixes and the ray test as GPURT has it
  (translator 7). Next: T27 (run 69), then T28 if textures still wait for room; `388714ee`'s band if black
  patches stay.
- **Research before run 69** (after run 68, the user's wish): the title imports the two builder methods by
  exactly the names `dxr.rs` wraps (`victory inspect --imports`); all 52 builder programs translate at 32 lanes here
  (`translate --list XboxBvhBuilder.dll`), so trustno1-coder's `b4e8a757` is not needed, but whether the forms of
  its three hard programs are right is not proven offline. Run 48 again: 134-141 ms a frame, 86-91 of them the
  submitting thread waiting for the card (the A4 wait among it, solved since run 57); pages with no copy 1,324,
  then 321-542 a frame, nearly all at addresses that are no title memory (`0x10000`, `0x420000`): walks through
  broken structures, which the size fixes are for. And **the faults' pages were a limit for the run**: 2,048,
  reached in run 48 ("faults in all 2048"); after it every page rays came to read zeros for good (fxceless
  `3e573d2` found the same: a budget now, the oldest given back). Taken: that budget (`room_for_fault`,
  `VICTORY_MEMORY_FAULT_PAGES`), the cheaper walkers (`VICTORY_MEMORY_NEAR`, trustno1-coder `f7de45ee`) and the
  trace's summary (`3cf71f5b`). The other forks set nothing more with ray tracing than the builder's switch. Not
  taken: fxceless's "ray guide" (`de57b01`: the card's own ray tracing hardware finds candidates for the title's
  walkers; off there, large).
- **Research after runs 69 to 70** (2026-11-29, afternoon; one run at the end, T29). **Measured** (run 69b's
  trace, the loading, frames 1211 to 1811): at the builder's size program each slot holds our answer, the most the
  builder said a structure of that shape may take (`0x16a400`, `0xf6800`, ...); one frame later (1,224 times; two
  frames 39 times) it holds the builder's own compacted size (`0x82580`, `0x58400`: 40 to 50 % of it), so the
  builder's store reaches title memory after all. In the same window 1,429 copies to a place of a compacted size,
  368 of them on another copy of that frame or the ten before (59 MB written over); standing still 0 to 2 a window
  (runs 69, 69b, 70 alike). **Read**: the title takes memory of the size it reads and copies the structure in (the
  copy's length is the structure's own); our answer and the builder's size are both enough, so a copy lands on
  another only where the title read a third value: a slot of the ring asked again for another structure before
  the title read it (bursts of hundreds of queries in a loading frame, our lists landing a frame or two later than
  the console's), or a query we did not answer. **Not known** which: `dxr.rs` counted nothing. **Built**: the
  line `compacted sizes at the builder's call` (answered with the size told to the title, asked again, not
  answered by reason; late stores kept off answered slots). **Measured** after that (the same trace): the loading
  asked 1,285 compacted sizes into **387 slots**, **653 of them in frame 1271 alone**, and 554 times a slot was
  asked again within three frames: the ring comes round within a frame, so a copy out of a slot done when its list
  has run (`VICTORY_BVH_SIZE_COPY=1`) reads another structure's size; at submission (off) it would read the last
  answer put there. **Built**: `VICTORY_BVH_SIZE_COPY=2`, the copy taken at the title's call with the slot's
  answer and generation, and done when its list has run from title memory only if no other answer came into the
  slot since, else with the answer of its call (the most that structure may take; more of the title's memory for
  those structures, never one over another); the line above counts both kinds. And
  `VICTORY_AMBIENT_RT=<least>,<most>` (trustno1-coder `388714ee`, by hand on this tree's stand-in): the traced
  diffuse light kept between two multiples of the estimate while rays run, against the black and blown-out
  places the user saw in the first cutscene of run 69b ("everything loads slower, things black at times that came
  right later"; textures waited 6.2 s for room as well: C4).
- **Not taken** (trustno1-coder's tree, read): `23cd9aa4` and `0721b910` (a node test that misses asks nothing of
  memory, every node a miss while the builder is off): without rays the walkers here read 5 pages in all and
  none without a copy (run 71), nothing to win; `ac24e23b` (passes of dead rays left out): a picture risk for 560
  lines; `e2d7854e` (no sky for opaque rays that missed): B11.

### B11: Reflections without rays, until B10
Port trustno1's stand-in by hand (`2db59d4`, `f89b79d`, `9b91d27`, `9f6fb77`: some 330 lines in `ambient.rs` and
`draw.rs`; they no longer apply here, and our merge of `0cef07e` left them out). Right after each `CS_RayMiss` of
opaque surfaces a pass of ours reflects the view direction about the normal made from the depth `CS_RayMiss` reads
and writes a share of the diffuse stand-in's estimate along it, mixed with some of the title's sky and never
brighter than the estimate; sky pixels keep the title's value, and `CS_ResolveScreenSpace` writes its own hits over
it (screen-space reflections stay). Water and the alpha layer stay as the title has them (on water that depth is
the bottom: dark patches following a boat in trustno1's play session). Under 0.15 ms a frame there. Behind its own
switch, off by default; T24. Done: no blue-white eyes or blue patches on floors; shots (1) and (2) looked at again.

### B12: Textures as sharp as on the console
Every streamed placed 2D texture with levels is cut to 512 on a side (`resource.rs` `over_cap`), so that the 8 GB
card stays in its budget (run 8 without a cap: 7,917 MB in use against about 7,250, 2,387 textures let go a
minute; run 10 at 80 %: black rooms). Steps:
1. No code: T17 (1024) and T18 (the layer's own rule) after T1: if the card holds without letting textures go, the
   larger cap goes into the profile.
2. Code (B5): what is shown whole on screen keeps its size: loading screens and other 2D pictures made whole at once
   rather than streamed, or large ones with few levels; a switch.
3. Code: by need rather than by size: when the card runs short, a texture loses levels instead of its whole copy
   (kelvaroq `0054`'s level budget), so that what is near keeps its top level.
Risk: textures let go, rooms black: shots (3) and (4) in every such run.

### B13: Textures late, stale or zeros
**Measured** (run 45): 200 times "a texture picked by index changed after its upload with nothing to tell of it:
uploaded again" (a frame or more of the old picture), 13 kinds of "placed texture view with no texture at its
address (null: reads give zeros)", 36 times "a view record in the title's heap that no store told of (found by the
fallback; made now)" (renderer port 2 misses a few writers: the slot is made late). Steps: (1) T15 in the cutscene
and after loading; (2) C4; (3) for the zero reads: log whether title memory at that address is mapped later (a view
made before its texture's pages); (4) port 2's writers: the warning names the store (`writer=title+<rva>`), which
can join the patched places in `port_descriptors.rs`. Done: no black or old textures for a moment in the shots.

### B14: Upscaler and resolution as on the console
The console upscales with its FidelityFX: Series S draws 1280x720 and shows 1080p, Series X draws more. DLSS here
(A5) is faster and cleaner on hair, so less like the console. T19, T20, T21. The user decides between "as on the
Xbox" and "as good as it gets"; the launcher offers both (`-Upscaler`, `-DlssPreset`, `-Console`).

### B15: Exposure after walking indoors; far objects that flicker
Reported in the 7900 XTX fork's list, not looked at here. Steps: one run, walk from the courtyard into the room and
note the time; `scripts\ask.ps1 capture` before and after; if the title's exposure is read back by the CPU (a
small target among the ops file's read-backs), a late read-back gives frames of the wrong exposure. Far objects: two
captures in a row where it flickers; candidates are the depth twin's 16-bit steps (`VICTORY_DEPTH_TWINS`) and a
level of detail chosen from a constant read late.

### B16: Brightness and colour of the output
The swap chain here is SDR (no colour space in `dxgi.rs`); whether the title outputs HDR on the console is not
known. Step: log what the title asks of its swap chain and display at the start (format, colour space). Only if it
asks for HDR, and the user has an HDR display, is there anything to do. Low.

### B17: The effect `vfx_triangleClip:CS_CollectTriangles_Meshlets`
**Measured**: the driver refuses its pipeline (`6b82bc7d22016cb5`, `E_INVALIDARG`, runs 44 and 45: the only
refusal); it translates (`shaders.rpf` at `0xf66f17b`). What it clips is not known (its sibling
`CS_CollectTriangles` is made). **Guess**: its own shared memory is the host's whole 32 KiB, and the translator adds
words for a console wave split in two host waves (`emit/lower.rs`: two exchange dwords per console wave and a wave
counter past the program's own, more with pair meetings), over D3D12's 32 KiB for a compute group. Steps: (1)
offline, the program's shared-memory size and the words added (a line in `translate --list`); (2) code: the counter
in the program's first word until its first instruction (kelvaroq `0052` does so), the exchange words in shared
memory the program does not reach or in a small buffer of ours; one translator bump (E2). Done: no refusal in a
run, and the effect looked at.

### C1: RAM, the window grid
**Measured** (run 45): 3,244 MB of windows over 3,088 MB of title memory; only 1,863 MB lie between the lowest and
highest address asked for; 2,244 MB are of asks without a length, which keep the 4 MiB grid unless tails are on
(`shadow.rs` `window`, `grid`). Every window was shown by a descriptor slot, so a budget for loose windows
(`VICTORY_WINDOW_BUDGET_MB`) would let none go. T5. Expect -0.5 to -1.4 GB.

### C2: VRAM, textures whose title memory is gone
About 219 MB of host copies of placed textures whose memory is unmapped (run 30's census; 28 to 253 MB later), none
of them shown by a slot (run 45). Free them after their last fence, excluding live aliases and pending GPU writes;
with the headroom (T1) the card's own rules may let them go first.

### C3: Dynamic slots in long sessions (closed)
Run 33 (3 h 12 min): every `dynamic slots` line said 0 refused.

### C4: Textures late after loading
3.3 s for those that wait for the game's streaming (run 18). `VICTORY_TEXTURE_STORE` (the launcher's
`-TextureStore`, 512 MB kept) shows a texture seen in an earlier run whole at once; two runs (the first fills it).

### C5: Leaks in long sessions (closed)
The shapes of placed views (`descriptor.rs` `Views`) kept the words nothing reads (the filler of the resource
description, the view's padding and unused union words, the console's words 12 to 15): 2.95 million after three
hours, ~920 MB, 250 a second. `without_filler` clears them (`VICTORY_PLACED_FILLER=1` undoes it). Confirmed in run
45. Then `memory by site` found each list's `Indirects` and `states` keeping their busiest room (+8 MB in five
minutes): given back now.

### C6: RAM to 16 GB, room on the card for other programs
Where the memory is: section 1. What was weighed:
- **Command allocators**: a host list keeps what it recorded until the title resets its list (the title may submit
  a closed list again), so a list's allocator stays taken. What can go are the lists nobody uses: the idle pool and
  our lists waiting for a recording (10 s, T1); a recording's list of ours as soon as its submission took it (T2);
  a recording given the idle list whose allocator has its room (T2).
- **The write-combined memory is the driver's** (run 45, read against the memory line): 9,419 MB committed
  (2,874 MB in memory), 67 blocks of 64 MB and 110 of 32 MB; ours are 102 staging buffers (32 MB) and 590 upload
  buffers made in the whole run (1,768 MB). What fits that size is the command allocators' room (2,046 host lists,
  1,604 preludes): taken last-in first-out, each idle list in turn recorded one of the title's big lists and kept
  that room. A guess until T2.
- **The five private blocks of 1 GiB** (3,954 MB, in memory): not ours. Candidates: the runtime's breadcrumbs
  (`VICTORY_D3D12_DRED=light`: T3) or the driver's arenas.
- **Room on the card**: `resource.rs` `room()` makes texture copies up to 90 % of the budget; `host.rs`
  `vram_keep` lets idle ones go from 85 % (5 s idle, down to 80 %) and 93 % (3 s, down to 84 %).
  `VICTORY_VRAM_HEADROOM_MB` takes the headroom off the budget once, for every rule. At 512 the 6,644 MB of run 45 is
  past the 93 % mark, so about 1 GB of idle textures goes: fewer at once, mostly on 8 GB cards.
- **Empty texture blocks**: 64 of 64 MB were kept below 85 % (4 GiB, half the card); now one per 2 GiB of budget
  (fxceless pull request 1500's test `idle_pool_does_not_keep_four_gib_on_an_eight_gib_gpu`).
- **The shared pool holds three times its buffers** (run 45): 23 blocks, 1,472 MB, for 611 MB of pieces. A shared
  buffer of a few KB takes a 64 KiB piece (a buffer's placement), 3.85 million were cut in 16 minutes (4,000 a
  second), and each piece rests 2.5 s before it is cut again: some 640 MB resting (T4). Packing small buffers into
  one placement would win most of the 611 MB too, but every caller of `Host::shared_buffer` (90) takes the buffer
  whole at offset 0: not done.
- **Our own heap** (run 45, `memory by site`): `Indirects::note` 250 MB (before its room was given back; nothing
  with `VICTORY_D3D12_DRED=faults`), pipeline shader bytes 113 MB, shader decoding 36 MB, the heap pass 30 MB in one
  buffer. The shader containers (189 MB) and translations (184 MB) stay for the run; letting containers go after
  translation would break the pipeline book's notes for later pipelines: not done.
- **Kept on purpose**: spare scratch chunks up to 1 GiB, staging and windows for five minutes with 12 GiB free
  (`VICTORY_KEEP_FREED`): two device losses on 2026-11-25 were reads in memory given back seconds before.
- **Not used**: `VICTORY_WINDOWS_BAR_MB` (in this tree since the trustno1 merge, off): windows in the card's
  memory, filled by the CPU through the bus, with no copy in RAM; they go there only while a fifth of the card's
  budget is free, which this card never has in the world, and they would take room the headroom keeps.
  **Not ported**: kelvaroq's new memory layer (not public), its `0063-uma` (2,000 lines on another tree, off
  there), `0039` ReBAR copies.
- **Next code**: a texture's lower levels instead of none when the card runs short (kelvaroq `0054`, fxceless
  `2eade68`); preludes from a pool, once a run says how many are in flight.
- **Research of 2026-11-29** (run 66's memory lines and map, standing still; the other forks; online). Private
  24.5 GB, 22.9 GB in memory, 3.9 GB of the PC free. The map: other private allocations of 1 MB and more 7,794 MB
  (7,682 in memory), of them **five of exactly 1,024 MB, 4,126 MB, all in memory**, at host addresses (not the
  title's: `xmem` keeps its allocations below 1 TiB) and not our own heap (1,519 MB in all): whose is still open;
  `VICTORY_MEMORY_MAP=6` in run 67 walks the map every 30 s, so the time they appear names their owner (the
  device, Streamline, the title's start, the world). Write-combined 8,839 MB committed (2,777 in memory): 60 of
  64 MB, 99 of 32 MB, one of 512 MB; 4.7 MB a host list alive, as in run 45. Windows 2,651 MB in memory, the
  title's heaps 1,912, views of its pages 3,536, process heap segments 1,572, the shared pool's 24 blocks of 64 MB
  (1.5 GB committed for 579 MB of pieces held), files and mappings 2,745.
  - Online: a command allocator never shrinks; `Reset` keeps its room for reuse and only its release gives it back
    ([ID3D12CommandAllocator::Reset](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12commandallocator-reset),
    [gamedev.net](https://gamedev.net/forums/topic/673336-dx12-m_commandallocator-62reset-is-necessary-every-frame/));
    the advice is to pool allocators by size and to recreate one after a spike, not to keep one per list
    ([recording command lists](https://learn.microsoft.com/en-us/windows/win32/direct3d12/recording-command-lists-and-bundles);
    OpenJDK went back to one allocator a frame for the same reason,
    [JDK-8374900](https://bugs.openjdk.org/browse/JDK-8374900)). Memory the card uses can count in a process's
    private bytes with its working set barely moving
    ([NVIDIA forum](https://forums.developer.nvidia.com/t/rtx-spark-on-windows-cuda-allocations-consume-system-commit-even-with-96-gib-dedicated-gpu-memory/386453)).
  - **skornuta/victory-memory-stack** (taken into trustno1-coder's tree, `64d4931b`, `63b902fe`: on by default
    there): with all of it on, private commit 26.0 to 20.3-20.6 GB and the working set 15.1 to 12.85 GB (RTX 5080,
    Series X at 4K, three minutes in). Its parts for the PC's memory: each command allocator taken anew every 30 s,
    preludes shared from one pool (about 0.85 MB a list on NVIDIA), indirect budgets packed into one buffer,
    refreshes compared through 1 MiB pieces (some 270 MB of compare buffers). For the card: slot eviction, the
    shaders' own feedback of what they read, texture detiling on the card.
  - Built here from that (off by default, `host.rs`): `VICTORY_PRELUDE_POOL=1` (a list takes its prelude from a
    pool when it first needs one and gives it back at its reset; at most 256 spares kept) and
    `VICTORY_ALLOCATOR_TRIM=1` (`VICTORY_ALLOCATOR_TRIM_S`, 30: a host list's allocator at its reset, a prelude's
    before it records again, taken anew once that old). The memory line `memory, command memory` counts both.
  - Already here and never run: T4 (the shared pool's rest 1 s: some 640 MB of pieces rest at 2.5 s) and T5
    (the window grid 1 MiB, tails cut at the ask: 2,028 MB of windows are of asks without a length). Measured
    before: T3 (`VICTORY_D3D12_DRED=faults`, 0.2-0.3 GB of our heap).
  - Not for the PC's memory: foxhound's write-combined switches (fewer compares, or a copy in the card's memory
    through the bar, which an 8 GB card has no room for), its lazy views (mapping calls, not memory: views of
    the same pages take no more RAM). Not ported: the memory stack's card side (VRAM), compare pieces (our compare
    buffers are another code; look first).
  - **Run 67 tests them together** (the user's choice: one run at the end): T25. **Result**: private -2.4 GB
    (23.97 to 21.56), commit -3.3 GB, the working set -2.3 GB, the PC's free memory +2.3 GB, the frame no
    slower (75.6 against 77.7 ms). By the map the most came from the windows (-0.5 GB of host copies, though
    finer windows copy 759 MB twice), the command memory (-0.5 GB write-combined) and the 1 GiB blocks
    (-0.8 GB committed: whose, and whether the allocators' trim did that, is open); the shared pool grew (the
    1 MiB windows are cut from it). Next: the picture (the user), then the profile; the 1 GiB blocks' owner
    (they come with the title's loading, run 67); the 32 MB blocks; windows without the double copies.
- **Research of 2026-11-29 (day)** (run 67's log, the other forks, online):
  - **The five 1 GiB blocks** are in use all the time: standing still their committed part went up and down
    between 3,115 and 3,364 MB from one map to the next (every 30 s). They are not the driver's compiler: in run 67
    no pipeline was compiled (`made=0` from the start; all 2,825 loaded from the library) while they grew from
    three to five. The memory line's own heap is not them, nor our buffers. Online nothing names such blocks; an
    Unreal Engine thread reports D3D12 and the driver committing gigabytes of the PC's memory for heaps of the card
    with nothing of the engine's to explain it
    ([forum](https://forums.unrealengine.com/t/fd3d12memorypool-init-huge-virtual-memory-allocations/2663643)).
    Candidates: the driver's or the runtime's own memory for command lists, heaps or pipeline state. Built: T26
    (`VICTORY_BIG_ALLOCS=1`, `bigalloc.rs`) names who reserves every private allocation of 16 MiB and more.
  - **Not ported**: trustno1-coder's `804fc9af` (no host list for a submitted list until its
    reset): with `VICTORY_THIN` the lists submitted are lists of ours that `back_list` takes again without a reset,
    so they must keep a host list; the title's own lists have none there. GPU upload heaps (the card's memory filled
    by the CPU through the bus, Agility SDK 1.613; [GPUOpen](https://gpuopen.com/learn/using-d3d12-heap-type-gpu-upload/),
    [NVIDIA](https://developer.nvidia.com/blog/optimizing-dx12-resource-uploads-to-the-gpu-using-cpu-visible-vram)):
    they would move copies out of the PC's memory, but this card has no room for them in the world (as
    `VICTORY_WINDOWS_BAR_MB` above).
  - **Ray tracing's share** (runs 48, 49): +3 GB, of it most likely the arenas' CPU sides (about 1.2 GB, one
    64 MB shared buffer an arena) and the title's heaps (+1.3 GB). T28 caps the arenas on the card, not their CPU
    side.
  - **Run 68 (T26) names them**: four of the five 1 GiB blocks are the NVIDIA driver's memory for command lists (reserved when we make a host list and when we send lists; 3.2 GB committed standing still), the fifth its shader compiler's (0.5 GB in the loading screen, 74 MB later). So every host list alive, and every recording a list keeps, costs the PC's memory twice: the allocators' write-combined room and the driver's own. Next, without a build: `VICTORY_ALLOCATOR_TRIM_S=10` (allocators taken anew three times as often) and `VICTORY_LIST_IDLE_MS=5000` against run 68, one run each, `VICTORY_BIG_ALLOCS=1` to read the driver's part; with code: fewer host lists alive (1,830 to 1,950 in run 68).
  - Next code after T26: whatever it names; windows without the double copies (759 MB in run 67, overlapping 1 MiB
    windows).
- **Research of 2026-11-29 (afternoon)**, after runs 69 to 71 (the user's wish: one run at the end, T29):
  - **Measured** (run 68's map, standing still, 21.5 GB private): write-combined 8,424 MB committed (2,382 in
    memory: 59 blocks of 64 MB, 94 of 32 MB, one of 512 MB), the driver's four 1 GiB blocks of command memory
    3.2 GB, the title's heaps 3,137 MB, other blocks of 64 MB 2,752 MB (the shared pool's: 2,174 MB held in run 71),
    of 32 MB 1,194 MB, process heap segments 1,421 MB. Run 71 (no rays): **1,911 host lists alive**, 59 idle,
    223 in lists of ours waiting for a recording, 206 recordings a frame, 17 flights a frame. So 8.4 GB of
    write-combined memory and 3.2 GB of the driver's are some 4.4 and 1.7 MB a host list alive.
  - **Read** (the code): a host list is an allocator and a list (and a prelude from the pool when it needs one); its
    allocator keeps the room of the most it recorded. Where the 1,911 are: (1) **the landed flights' lists wait the
    bury lag before their reset** (`host.rs` `land`: the last 64 flights, made for objects let go after the device
    losses of 2026-11-25, `a0b4909`, "about two frames" then; at 17 flights a frame some four frames, about 200
    lists a frame: some 700 lists); (2) **every submitted list gets a new host list at once** (`list.rs` `detach`),
    from the idle pool, so with an allocator that kept a big recording's room, and it waits open and empty until
    the list's next recording: with `VICTORY_THIN` the lists of ours (223 waiting, plus those the title's lists hold
    between a submission and their next recording); (3) the flights in the air, the idle pool (at most 512, 10 s).
    `THIN_BACK_EARLY` (run 58b) moved (2) into the waiting lists of ours, each still with its host list: 1,828
    against 1,900 alive, no gain.
  - **Read** (online): an allocator only grows; its `Reset` keeps its room, only its release gives it back
    ([ID3D12CommandAllocator::Reset](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12commandallocator-reset));
    NVIDIA's advice is as many allocators as recording threads times buffered frames, not hundreds
    ([DX12 Do's and Don'ts](https://developer.nvidia.com/dx12-dos-donts-updated); the GPUOpen talk
    [Practical DX12](https://gpuopen.com/wp-content/uploads/2016/03/Practical_DX12_Programming_Model_and_Hardware_Capabilities.pdf):
    "allocators only grow"); a list can be reset onto another allocator right after its submission
    ([gamedev.net](https://www.gamedev.net/forums/topic/674945-d3d12-command-allocator-command-list-usage/5272417/)).
    Nothing online gives the driver's own memory per list.
  - **Built** (section 1, "Built on 2026-11-29 (afternoon)"): `VICTORY_LIST_LAZY=1` for (2) (trustno1-coder
    `804fc9af`, which this plan called not portable with `VICTORY_THIN`: wrongly, a recording's translation always
    begins with a reset, which takes the host list), `VICTORY_LIST_LAG=<flights>` for (1) (textures and windows the
    title let go still wait the bury lag through `retire`, and a landed list runs nothing), and the count of both on
    the line `memory, command memory`. With them T29 also sets `VICTORY_LIST_IDLE_MS=5000` and
    `VICTORY_ALLOCATOR_TRIM_S=10` (no build). **Guess**: some 1,000 fewer host lists alive; if the write-combined
    and driver memory go with them, several GB less private.
  - **Not taken** (trustno1-coder's tree, 1,150 commits since 2026-11-26, read by subject): its RAM work for 16 GB
    PCs (`158d3177`, `227b7aad`) sizes pools this tree does not have; its texture budgets (`409d3a7c`, `5b6d24c7`,
    `739f8339`) are another texture layer.

### D1: The measuring protocol
Rules 5 and 6; A/B runs (section 2.3).

### D2: Tools that read runs
`scripts\compare-runs.ps1` (two runs side by side, world frames only), `scripts\ab-summary.ps1` (A/B runs; tested
on a made-up log only), `scripts\watch-run.ps1 -LiveSeconds 30` and `-Replay <run>` (tested on run 45),
`scripts\ask.ps1`. Open: `compare-runs.ps1` to read the memory and growth lines too.

### D3: The NVIDIA profile and the launcher's defaults
What a run confirms goes into `scripts\play-logged.ps1`'s card profile or the launcher's defaults, for 8 GB cards
first. `victory replay` resets this card's driver (rule 1).

### E1: The driver's shader cache (the user, no code)
NVIDIA Control Panel, Manage 3D settings, "Shader Cache Size": 10 GB or Unlimited. After a few runs, look whether
`%LOCALAPPDATA%\NVIDIA\DXCache` grows past 4 GB. If the slow pipelines come back in runs without a new translator
version, the cache let them go.

### E2: Translator versions
Every `TRANSLATOR_VERSION` bump changes every DXIL, so the driver compiles all again (the 1,291 slow ones: some
50 minutes of worker time). Gather translator changes (B4, B17, E4) into one bump; after it `victory shaders` and
`victory warm --used` with the game closed (the launcher's "Prepare now").

### E3: Pipelines this card cannot make
`victory warm --used` (play-logged runs it before each start) lists the pipelines earlier runs used that this card
does not make (B10, B17).

### E4: A smaller translation
Where the census says it is big: selects (likely lanes kept out of a write) and bit casts between integer and float
views of one register. Measure each change with `VICTORY_SHADER_CENSUS` and `translate --pipelines` on a few files
before a version bump (E2).

### E5: The list calls
One `scripts\ask.ps1 profile 20` standing still (run 46): the `victory-list-*` threads' stacks say where the 11 us
a call go (6 us on the 12900K). T13 after that.

### E6: The driver's background work
`VICTORY_D3D12_BACKGROUND=0` (T14) asks for `DISABLE_BACKGROUND_WORK`, which Microsoft allows in Windows' developer
mode only; the log line says `ok=false` otherwise.

---

## 4. The runs

The full table of runs 1 to 44 is in `git show 2283c5a:docs/PLAN-NVIDIA.md` (section 4). The ones that matter now:

| Run | Folder | What changed | Frame (world, standing still) | Found |
|---|---|---|---|---|
| 3 | `2026-11-26_21-07-44` | the start | 249 ms | |
| 8 | `2026-11-26_22-41-09` | `VICTORY_CARD_BUFFERS_MIN_MB=1` | 100 ms | the biggest step |
| 30 | `2026-11-27_11-...` | the window's translator fix | 94.5 ms | private 23.7 GB; the 21 MB buffer (A2) |
| 33 | `2026-11-27_12-29-00` | long run (3 h 12 min) | 93.8 ms | the card flat; shapes 192,000 to 2.95 million (C5); 0 slots refused (C3) |
| 38-42 | `2026-11-27_19-56-43` ... `20-40-21` | DLSS, three a side | **86.6** against 94.3 ms | A5 |
| 43 | `2026-11-27_21-13-58` | the trustno1 merge, translator 5 | 74.6 ms | B7 solved; B8 seen |
| 44 | `2026-11-27_21-57-03` | translator 6 | 85.6 ms (more draws) | three pipelines made |
| 45 | `2026-11-28_01-41-23` | the shapes fix, `VICTORY_ALLOC_SITES=1` | 81.8 ms (not a timing run) | leak gone; memory map (section 1) |
| 46 | `2026-11-28_20-12-21` | T1 (section 2.1): everything on by default, headroom 512 | 84.6 ms (run 45 81.2 in the same window; one run, within the spread) | private 24.7 GB (24.5), write-combined 8.8-9.0 GB (9.4), card 6.7 GB (7.1), textures let go 470 a minute (1,157); 203 of 204 resets skipped (`VICTORY_FRESH_OPEN`); host lists still grow (2,361 to 2,677 standing still) and a private 2 GiB block new in the map grew 265 to 628 MB: RAM +90 MB a minute standing still against +2 in run 45. **Found** (offline): our waiting lists let go (`list/thin.rs` `give_back_list`) were never freed: lists of ours count no reference, so `list_release` left them and their host lists alive (757 let go, alive +316 = the trimmed ones in the window); freed directly now |
| 47 | `2026-11-28_20-33-05` | T1 again with the leak fix | 83.9 ms (run 45 81.2; one run, within the spread) | **leak gone**: standing still private +9 to 13 MB a minute over ten minutes (run 46 +90), host lists flat at ~1,930 (run 45 2,046), the 2 GiB block gone; private 23.6 GB median (run 45 24.5), RAM free 2.6 GB (1.8), write-combined 8.6 GB (9.4), card 6.65 GB (7.14), textures let go 261 a minute (1,157), made again 7.5 (7.4). Lists still made and freed ~50 a minute (churn of the 10 s idle rule): try `VICTORY_LIST_IDLE_MS=30000` |
| 48 | `2026-11-28_20-52-24` | T23: `-RayTracing` (`VICTORY_BVH_BUILDER=1`) | **127-139 ms** standing still (7.2-7.9 fps) | the builder runs whole (0 draws dropped), no device loss; rooms get the title's indirect light (capture frame 1879). Cost: the card 78-90 ms a frame (35 without), and the submitting thread waits 78-93 ms a frame for one 176-byte fill of upload memory (`+0xb0` at `0x97aeff540`, the A4 fill) that the builder's writes now hold back. RAM 27.5 GB private, 0.6-1.0 GB free, 2.6 GB paged out to the page file; write-combined 9.2 GB; the card 6.7 GB. Next: T8 with ray tracing |
| 49 | `2026-11-28_21-00-22` | T23 + T8: `-RayTracing -Extra 'VICTORY_FILL_TITLE=2'` | 136-155 ms standing still | **the phone's screen showed in the cutscene for the first time** (the user; the capture came too late): ray tracing or `FILL_TITLE=2`, not known which (B1). `FILL_TITLE=2` did not help: the 176-byte fill still waits 78-95 ms a frame, as shaders do write that page every frame (A4: do it on the card instead). Textures late with ray tracing: shown after 3.3 s with their memory there (0.14 s without) and 11.5 s after waiting (1.9 s), 7,414 slots waiting for their memory (~250 without), the card past the texture budget (6,714 of 6,562 MB, 728 passes without room). RAM 27.8 GB private but only 20.0-20.2 GB in memory: ~7.7 GB paged out, the title's heaps among it (4.4 GB, 3.1 without ray tracing); ray tracing costs about +3 GB of RAM (heaps +1.3, 23 more 64 MB blocks +1.5, write-combined +0.4). Ray tracing waits for C6 |
| 50 | `2026-11-28_21-08-16` | A/B `VICTORY_AB=10,VICTORY_PLACED_ORDER` (no ray tracing) | 85.4 ms | **no gain**: 14 phases a side standing still, median 88.0 off against 85.8 on, paired +0.2 ms, faster in 13 of 27 (`ab-summary.ps1`). The 176-byte fill still waits; it needs code (A4). The title quit cleanly (exit 0); just before, a command queue method not implemented (`slot=0xb8`), likely part of shutting down |
| 51 | `2026-11-28_21-20-18` | T3: `VICTORY_D3D12_DRED=faults` | 93.2 ms (short run) | **the five 1 GiB blocks stay** (4.3 GB): not the breadcrumbs, the driver's or the runtime's own. Our heap 1,384 MB (1,526 in run 47), process heap segments 1,404 MB (1,608): some 0.2-0.3 GB less, one memory map only. The command queue's `slot=0xb8` again at quitting |
| 52 | `2026-11-28_21-26-22` | T2 + A4 count: `VICTORY_LIST_FIT=1; VICTORY_THIN_BACK_EARLY=1; VICTORY_PLACED_ORDER=1` | 82.6 ms (run 47 83.9 in the same window; one run) | private **22.82 GB** (23.61), RAM free **4.78 GB** (2.57), textures let go 0.1 a minute (261), write-combined about the same (6.8 GB in the big blocks against 6.9). **But textures later**: shown after waiting 3.0 s (2.2), "memory there to upload" 965 ms (1 ms): one of the two list switches holds texture uploads back (101,296 list exchanges by `LIST_FIT`: the suspect). A4 confirmed: 0.5 submissions a frame with the copy at its place and the step in its way **in the same list**, 0 that a cut could help: the fill must be done on the card at its place in the list. Next: `VICTORY_THIN_BACK_EARLY=1` alone |
| 53 | `2026-11-28_21-38-53` | `VICTORY_THIN_BACK_EARLY=1` alone | 84.5 ms (83.9) | private 23.26 GB (23.61, -0.35), RAM free 4.49 GB (2.57; partly other programs), textures let go 0 a minute (261), made again 3.5 (7.5); textures after waiting 2.18 s (2.16: run 52's 3.0 s was `LIST_FIT`'s or `PLACED_ORDER`'s), with their memory there 0.32 s (0.12). Host lists ~1,830 |
| 54 | `2026-11-28_22-47-09` | A4: `VICTORY_AB=10,VICTORY_CONSTANTS_IN_PLACE` | 104.5 ms in the world (203 s, loading mostly; no standing still) | **read wrong at first**: the last lines (the loading screen) said 0.00, but in the world it did 8 to 9 a frame in the phases on (corrected after run 60). The fills `+0xf0` and `+0xb0` still wait 25 to 35 ms a frame, and one of `+0xd0` (`0x9944ffe00`) 9 ms. The refusal does not say the copy stands ahead of the fill: with `PLACED_ORDER` off it refuses wherever the step in its way stands. Built for the next run: the line `refused for a copy at its place (A4)` names what is in the way and where. The title quit cleanly (exit 0) |
| 55 | `2026-11-28_22-52-51` | the A4 line (plain launcher, 254 s, walking in) | 90.0 ms in the world | **what is in the way is always the waiting fill itself, through a slot, behind the copy, and never in the copy's own list**: a later list of the same submission (about 0.3 a frame; nothing ahead only, no buffer fill, no buffer copy). These are what is left beside `place_constants`, which did some 9 a frame in their own list (corrected after run 60). Guess: the fill's list is named twice, ahead of the copy's list and behind it (`split` then refuses a cut). Built for the next run: two more counts on the line, its list named ahead of the copy's too, and named twice |
| 56 | `2026-11-28_23-22-03` | the A4 line with the two counts (plain launcher, 187 s) | 112.7 ms in the world | the guess is wrong: the fill's list is **never named twice and never ahead of the copy's list** (0.00 both); it is a later list of the submission, 0.4 to 1.0 a frame. So a cut behind the copy's list should work. (The same-list cases run 52 counted were there, but `place_constants` took them from run 54 on.) Next: one run with `-Extra 'VICTORY_PLACED_ORDER=1'` alone, the cut count and the A4 line side by side |
| 57 | `2026-11-28_23-25-40` | `VICTORY_PLACED_ORDER=1` alone; standing still from 23:29:16 | **85.3 ms** median (run 53 84.3), p95 **93.1** (105) | **A4 solved**: submissions cut behind the copy's list 0.12 to 0.31 a frame, none refused, no A4 refusal left; the `+0xb0` and `+0xf0` fills wait no more (waiting for flights 0.1 ms a frame; before 25 to 45). The submitting thread works **45.1 ms** a frame (69.1) and waits on the card 10.2 (33.1), the title waits at present 0.5 ms (13.5); but the frame is not faster: the card is 99 % busy, which sets it now (A3). Costs: residency waits 108 a second (29), 45 ms a second (29); mapping waits 106 (7), 16 ms a second (2): the cuts' extra calls. Picture as always (the user): no glitches. Private 22.94 GB (23.26). With `place_constants` in the build (some 9 a frame in their own list); run 52, before it, saw those as "same list". One run: no speed claim |
| 58 | `2026-11-28_23-50-28` | meant: `VICTORY_THIN_BACK_EARLY=1`; **not valid** | 362 ms (118 s, loading) | the launcher's remembered choices (saved at 23:39, `%LOCALAPPDATA%\victory\launcher.json`) put in Series X, ray tracing, 1920x1080, render scale 0.667, DLSS preset e and a 30 fps cap; `-NoGui` takes them. Private 26.1 GB, 0.43 GB free; stopped. Both runs with these choices (also `2026-11-28_23-39-39`) warn of black frames while starting (frames 1 to 134, no draws): those choices', not the build's. Run it again with the old choices on the command line (section 2.1) |
| 58b | `2026-11-28_23-52-31` | `VICTORY_THIN_BACK_EARLY=1` with `PLACED_ORDER` (the profile), the old launcher choices; standing still from 23:55:12 | 85.0 ms (run 57 85.1) | **no RAM gain**: private 23.34 GB against 22.99 (run 57; one run each), commit 38.6 against 39.4, write-combined 8.7 GB against 8.0. None cut, 0.3 to 0.56 a frame "same list", the fill behind the copy in its own list (0.33 a frame): **not `THIN_BACK_EARLY`'s doing** (run 60 shows the same without it) but `place_constants` taken out before this run. The `+0xb0` and `+0xf0` fills wait again (25 to 40 ms a frame), the submitting thread 67.8 ms (45); the frame the same (the card sets it). Textures shown after waiting 1.5 s (2.6). `THIN_BACK_EARLY` stays off for want of a RAM gain |
| 59 | `2026-11-29_00-08-23` | A3: `VICTORY_GPU_TIMING=1; VICTORY_D3D12_DRED=1` (105 s, about a minute in the world: 6 frame lines) | 215 ms (timing run, not a frame-rate figure) | **the card's passes ranked** (each list on its own): the title's lists 70 to 78 ms a frame from sending to signal, their noted commands 45 to 58 ms (dispatches 27 to 32, indirect 13 to 15, mesh 2 to 4). One dispatch stands out: **`compute 02384a60fda6f2d0`, 8.5 ms a frame in one dispatch (up to 13.8)**, about a sixth of the commands' time; then indirect `compute f22a76fcb967ee59` 3.2 (up to 10.7), `compute 14264103296aa43a` 2.6, `compute cb6adcc6da2613ff` 2.2, 76 alias copies 1.6, the skinning pass `55679a0547649d0b` 1.1. Next (A3): what `02384a60fda6f2d0` is and why it is slow (its dispatch size, what it binds: a capture at the shot, or the translated program offline) |
| 60 | `2026-11-29_00-14-47` | A3: `VICTORY_SKIP_PIPELINES=02384a60fda6f2d0` (the decal heap's defragmentation left out); standing still from 00:17:35 | 83.6 ms (run 57 85.1), p95 86.3 (92.4) | **decals as always** (the user, after six minutes). About 1.5 ms a frame, not the timing run's 8.5: in a normal run the pass overlaps other work. Not a clean comparison: this build was without `place_constants` (taken out after run 57 by mistake), so the `+0xf0`/`+0xb0` fills waited again (20 to 40 ms a frame) and the submitting thread worked 57.5 ms (45). Next: the same with `place_constants` back (run 60b) |
| 60b | `2026-11-29_00-29-49` | A3: `VICTORY_SKIP_PIPELINES=02384a60fda6f2d0` with `place_constants` back; standing still from 00:33:21 | **79.4 ms** (run 57 85.1), p95 **84.2** (92.4) | the first clean look: 5.7 ms a frame faster standing still, the submitting thread waits on the card 0.9 ms (10.1), `place_constants` 6 to 13 a frame, waiting for flights 0.1 ms, private 22.56 GB (22.99). Decals as always (the user). **But the first cutscene slow and stuttering** (the user; picture right): its first 20 world lines 6.1 fps on average, frames of 400 to 650 ms, against 8.3 (run 57) and 8.5 (run 60); the time is not in preparing (27 to 55 ms), copying back or waiting for flights, so most likely loading (textures waiting for room on the card, 15,000 to 22,000); one run each, so chance is not ruled out. One run: no speed claim. Next: the same again (run 61) |
| 61 | `2026-11-29_00-39-37` | run 60b again; standing still from 00:42:15 | **83.1 ms** (60b 79.4, run 57 85.1), p95 93.6 | **the slow cutscene was chance**: its first 20 world lines 9.7 fps on average, the fastest of all (57: 8.3, 60: 8.5, 60b: 6.1). Leaving the defragmentation out: two runs about 81 ms against 85 (one run), 2 to 6 ms and inside the spread between runs: **no speed claim** (rule 3 wants three a side, alternating). Decals as always in both. Private 23.83 GB (2.4 GB free: other programs). Next: alternate with and without it, or take it on the picture alone |
| 62 | `2026-11-29_00-46-54` | A3 series, the defragmentation **on**; standing still from 00:49:34 | **84.6 ms** (57: 85.1), p95 91.2 | the side with it so far 85.1 and 84.6, the side without 79.4 and 83.1. Private 23.18 GB |
| 63 | `2026-11-29_00-53-37` | A3 series, the defragmentation **left out**; standing still 00:56:30 to 01:01:30 | **79.3 ms** (run 62 to 00:53:20: 83.5), p95 87.5 | the side without: 79.4, 83.1, 79.3; with: 85.1, 83.5 (run 62 measured to the end of its standing still). Private 23.82 GB |
| 64 | `2026-11-29_01-13-40` | A3 series, the defragmentation **on**; standing still 01:16:04 to 01:21:04 | **85.5 ms** (63: 79.3), p95 92.7 (87.5) | **the sides do not overlap**: with it 85.1, 83.5, 85.5 (median 85.1); without 79.4, 83.1, 79.3 (median 79.4): about 5.7 ms a frame (7 %) faster without, though 61 and 62 lie only 0.4 ms apart. The card still 99 % busy; the submitting thread waits on it 7.2 ms a frame (63: 0.8, 60b: 0.9), the defragmentation's card time. Private 23.20 GB |
| 65 | `2026-11-29_01-27-37` | A3 timing again with the profile (the defragmentation left out by it): `-Extra 'VICTORY_GPU_TIMING=1; VICTORY_D3D12_DRED=1'`; standing still 01:30:13 to 01:31:15 (11 frame lines, 34 in the world) | 178 to 185 ms (timing run, not a frame-rate figure) | **the defragmentation is gone from the ranking**: the profile's skip works. The card's time by list 92 to 97 ms a frame in 283 lists (the title's 81 to 86, its noted commands 61 to 63); not comparable with run 59's 73 to 91 (a minute walking in, another scene). Standing still, per frame (names from `translate --list` of `shaders.rpf`): `55679a0547649d0b` `InstanceCulling:CS_Tree_BatchCull`, **4.48 ms in two dispatches** (up to 7.18; over all world lines 3.22; run 59 1.11 in about one: the scene's trees); `14264103296aa43a` `indirect_light_probes:CS_Primary_RegisterAllocationRequests` 2.51 (59: 2.60); `f22a76fcb967ee59` (indirect) `indirect_diffuse_lighting:CS_ScreenProbes_TraceRays_RayBinning_BVH_Mixed_ShaderBinning_WithFar` 1.88 (3.20); `cb6adcc6da2613ff` `indirect_diffuse_lighting:CS_ScreenProbes_EvaluateRayRequests_RayBinning` 1.68 (2.21); alias copies 1.54 in 77; `5cf00dc39042edaf` `shadowmask:CS_GenerateShadowMasks_Checkerboard_NoHair` 1.14; `919bafe017d59512` (indirect) `scattering_transmittance_system:CS_Gather_Classified_11` 1.10; `17af15c4015cb4b6` `InstanceCulling:CS_Prop_BatchCull` 1.06 in two; one indirect draw (`e732a8b4bea4c0dd`, `456f02b52910aabc`) 1.05; `mesh db875f50a166bd91` 1.00 in 363. No pass now near the defragmentation's 8.5. **Offline** (`VICTORY_TRANSLATE_ONLY`, `VICTORY_WAVE_WHY=1`, `VICTORY_HOST_WAVE=32`): the tree culling is a wave64 program (LDS in a group of 64, `v_mbcnt`, `v_readlane`, a mask as data) translated as local waves, the allocation idiom, without early-outs: exact, no meetings, no spinning, so no sign its time is the translation's (sley's `3c1f8bd` widens it instead, with barriers); the probes' pass is plain 32-lane (without skips). **Larger than any pass: the card's time that is not the title's commands**, per frame: in the title's lists 21.5 ms besides their noted commands (what of ours is recorded among them, barriers, the sending), preludes 9.2 ms in 59 lists (refreshes of copies), compares 2.2 ms; but the least a list took was 43 us (12.2 ms a frame at that for every list), so part of it may be the timing's own cost of running each list alone. Run 59 the same (19 to 24, 7 to 10, 2.3) |
| 66 | `2026-11-29_01-47-46` | `VICTORY_CARD_AWAKE=turns` (20 s on, 20 s off; trustno1-coder `42c064de`); standing still 01:50:08 to 02:00:08 | 77.3 ms over the window (OFF 76.5, ON 78.2) | frame lines grouped by phase (a line counts when its five seconds lie in one phase; `scripts\turns-summary.ps1 <run> -From -To`, local times). **Whole window**: OFF 76.5 ms median against ON 78.2 (43 and 41 lines); paired, each phase against its two neighbours, ON slower by 2.3 ms, OFF faster in 20 of 29. **But the halves differ**: the first five minutes ON faster (77.8 against 79.6; paired -2.5, OFF faster in 5 of 14), the card with gaps (idle 2.1 ms a frame OFF, 1.2 ON; preparing 40 to 50 ms, the process at 69 % CPU, textures still coming); the second five ON slower (78.6 against 75.8; paired +3.5, **OFF faster in all 14**), the card without gaps (idle 1.0 and 0.9 ms) and the submitting thread waiting on it 3.9 ms OFF against 4.3 ON. Reading: the compute job fills the card's gaps and keeps its clocks up while there are gaps, and takes card time once there are none (as on the 4070 Ti SUPER). Still standing after the window (02:00:08 to 02:02:30): OFF 76.1, ON 78.5, but paired 0.0 over 6 phases (OFF faster in 3). One A/B run, the halves of opposite sign: no claim yet (rule: a second A/B run confirms). The title quit cleanly (exit 0). **Taken as trustno1-coder did** (the user's choice, without a second run): `VICTORY_CARD_AWAKE` no longer set by `play.ps1` and `play-logged.ps1`; `-Extra 'VICTORY_CARD_AWAKE=1'` turns it on |
| 67 | `2026-11-29_02-24-59` | T25, the RAM research in one run: `VICTORY_PRELUDE_POOL=1; VICTORY_ALLOCATOR_TRIM=1; VICTORY_SHARED_REST_MS=1000; VICTORY_D3D12_DRED=faults; VICTORY_MEMORY_MAP=6`, `-WindowKb 1024 -WindowTails`; standing still 02:27:27 to 02:37:27 | **75.6 ms** (66: 77.7), p95 84.6 (87.8) | **private 21.56 GB against 23.97 (-2.4 GB), commit 36.8 against 40.1 (-3.3), the PC's free memory 6.15 against 3.87 GB (+2.3), the working set 20.6 against 22.9 GB**; the card 6,649 against 6,881 MB. The map against run 66's (in memory, MB): windows of 4 MiB 2,651 to 142 (the host copies of title memory 3,702 to 3,201, windows 3,084 to 2,581 over 1,822 MB of title memory: finer windows overlap, 759 MB copied twice); write-combined 2,777 to 2,312 (committed 8,839 to 8,312); the five 1 GiB blocks committed 4,126 to 3,306; process heap segments 1,572 to 1,414; under 1 MB 230 to 1; the shared pool 25 to 47 blocks of 64 MB (windows of 1 MiB are cut from it now: 2.1 GB of pieces held, 0.58 in run 66) and 13 to 86 blocks of 32 MB (whose: not known yet). `memory, command memory`: 180,640 preludes taken again from the pool, 49 spare; allocators taken anew 11,035 of lists, 2,458 of preludes. **The five 1 GiB blocks** appear with the title's loading: three 40 s after the start (loading screen, 2.2 GB committed), four at 72 s, five on entering the world, then growing with the streaming (3.4 GB): not the device's or Streamline's at their start. Textures let go 284 a minute (81), made again 6 (4), shown after waiting 1.69 s (1.84). New once: `a placeholder of the title's was filled with nobody telling` (last seen 2026-11-27). The title quit cleanly (exit 0). Five changes at once: the share of each is the map's, not proven. **The picture fine (the user): all five in the NVIDIA profile** (`play-logged.ps1`) |
| 68 | `2026-11-29_14-03-46` | T26: `VICTORY_BIG_ALLOCS=1; VICTORY_MEMORY_MAP=6`, translator 7; standing still 14:07:31 to 14:17:31 | 82.0 ms (the first minutes 84-94, the last 72-75; run 67 75.4; one run, the hook on) | **whose are the five 1 GiB blocks** (`memory map, who reserved ...`, 13:05:28 to 13:17:07): **four are the NVIDIA driver's** (`nvwgf2umx`, all reserved at the same place in it, `+0x1e2b9f < +0x1dcd9b < +0x1dcfd7`), one of them from our `Host::new_list` (a host command list made), one from `Host::submit` (lists sent), two whose stacks reached no frame of ours: its memory for command lists, 3,206 MB committed at the end (2,041 + 1,023 + 142); **one is its shader compiler's** (`nvgpucomp64`): 511 MB in the loading screen, 74 MB at the end (14 pipelines compiled in the run, 2,873 loaded). The 44 blocks of 64 MB and the 74 of 32 MB (not write-combined) are no reservation of the process: memory the kernel maps for the card (the shared pool is 43 blocks of 64 MB). Private 21.49 GB median (67: 21.56), the working set 20.95 (20.13), the PC's free memory 3.8 GB (6.2: other programs open), the card 6,651 MB (6,649); standing still -16 to -33 MB a minute: no leak. Host lists 1,830 to 1,950 alive, ours waiting 85 to 270. The picture as always (the user): translator 7 changed nothing to be seen without rays |
| 69 | `2026-11-29_14-36-46` | T27: `-RayTracing` (`VICTORY_BVH_BUILDER=1`, `VICTORY_BVH_SIZE_COPY=1`), with the fixes of 2026-11-29 (`VICTORY_BVH_SIZE_ANSWER`, `replaced`, translator 7, `VICTORY_MEMORY_NEAR`, the faults' budget), `VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1`; standing still 14:40:38 to 14:50:38 | **101.6 ms** (run 48 with rays: 136.3; run 68 without: 82.0), p95 109.3 (155.5) | **ray tracing a quarter faster**: it costs about 20 ms a frame over the title without rays, not 55. **The structures' sizes are right**: `bvh trace summary` standing still, frames 2080 to 6880, 0 copies landing on another but 2 in one window (in the loading, frames 1480-2080: 116 of the same frame and 315 of the 10 before, 73 MB written over); 3-16 copies of 85-117 per 600 frames made while the slot held another value. **Pages touched with no copy 2.1 a frame** (run 48: 321-540): no more walks through broken structures; the faults' pages 2,019 held, none given back. Private 24.43 GB (48: 26.84, 68: 21.49), the working set 20.42 GB; no growth standing still. **The card is full**: 7,350 MB, textures shown after waiting for their memory 7.5 s on average (no rays: about 1.8): T28 next. A capture at frame 2368 |
| 69b | `2026-11-29_14-56-20` | run 69 again, the same settings (a first try at 14:53:29 took the launcher's remembered choices, series-x, scale 0.667, preset e, 30 fps, and stayed on the title screen; closed); standing still 14:59:16 to 15:06:00 | **101.4 ms** (69: 101.8), p95 108.3 (110.1) | **run 69 holds**: the frame, private 24.47 GB, the card 7,383 MB the same. The loading's copies landing on others again (frames 1211-1811: 348 made with a stale size, 130 on a copy of the same frame and 238 of the 10 before, 59 MB written over), standing still 0-1 a window with 34-43 stale of 98-132. **The user: everything loads slower, in the first cutscene things were black at times and came right later** (the loading's overlaps, or textures waiting for room: shown after waiting 6.2 s against 4.8). Pages touched with no copy **127 a frame, 86.5 turned down** (69: 8.1 and 9.8 at its last line), the faults' pages 3,131 held of 4,096: another place, or the budget filling; not known. Big blocks: the driver's four 1 GiB command-list blocks again (3.4 GB committed) |
| 70 | `2026-11-29_15-09-50` | T28: as 69 with `VICTORY_MEMORY_CARD_MB=768` (the arenas' card side at most 768 MB, not 4 GiB); standing still 15:13:25 to 15:22:00 | 102.9 ms (69b: 101.4, 69: 101.8), p95 111.5 | **no gain, no claim**: the card as full (7,341 MB against 7,383), textures shown after waiting 5.8 s (69b 6.2, 69 4.8), let go 175 a minute against 217/221, made again 88 against 132/111 (within the spread of 69 and 69b); the frame and the card's time the same, private 24.52 GB. The loading's copies landing on others as before (frames 1357-1957: 521 stale, 122 + 282 landing, 78 MB written over), standing still 0-2 a window. Pages touched with no copy 2.2 a frame (as 69; 69b's 127 was the place). One frame of 5.1 s in the loading (10,224 draws, RAM free 1.0 GB). Stays off |
| 71 | `2026-11-29_15-23-06` | T12: `-RayTracing:$false -Extra 'VICTORY_AB=10,VICTORY_UP_QUEUE'`; standing still 15:27:36 to 15:37:10 | 75.0 ms in all (run 67: 75.6; run 68, with the hook and the map: 82.3), p95 82.9 | **no gain, no claim**: off 75.4 ms (29 phases), on 75.2 (28), paired +0.1 ms with it on, faster in 26 of 56; the copy queue took 5 submissions, 9.4 MB a frame, none sent on the drawing queue. Private 22.09 GB, RAM free 5.09 GB, the card 7,073 MB, textures shown after waiting 1.4 s; the card 98 % busy, the drawing queue not in the way of these uploads. Stays off |
| 72 | `2026-11-29_17-42-18` | T29: `-RayTracing -Extra 'VICTORY_LIST_LAZY=1; VICTORY_LIST_LAG=8; VICTORY_LIST_IDLE_MS=5000; VICTORY_ALLOCATOR_TRIM_S=10; VICTORY_AMBIENT_RT=0.4,4; VICTORY_BVH_SIZE_COPY=2; VICTORY_BIG_ALLOCS=1; VICTORY_BVH_TRACE=1; VICTORY_MEMORY_MAP=6'`; standing still 17:46:53 to 17:56:53 | **92.9 ms** (69: 101.8, 70: 102.9), p95 100.3 | **RAM down, the frame to confirm**: private 22.19 GB against 24.42/24.52 (-9 %), RAM free 3.72 GB, flat standing still (-60 to +8 MB a minute); host lists alive 925-1,031 (run 71: 1,911), 66-112 that ran waiting before their reset in 8 flights (about 700 in 64), 1.38 million taken at a reset (LAZY); write-combined 8.0 GB (run 68: 8.4), the driver's 1 GiB command-memory blocks 2.4 GB committed (3.2-3.4). The frame -9 % with 7 % fewer draws (4,121 against 4,422): one run, the place may differ; the submitting thread waited 6.6 ms on the card (10.2/16.8). Compacted sizes: every query answered (11-12 a second with the size told, the rest asked again; none unanswered), the title's copies 3-9 a second from title memory and 10-16 with the answer of their call. The loading's copies landing on others fewer, not gone (frames 1980-2580: 403 stale, 39 + 189 landing, 42 MB written over against 74/78), standing still 0; stale standing still 28-39 a window (69: 3-4; the trace counts our answers as another value). Textures: shown after waiting 3.0 s (69: 4.8, 70: 5.8), but made again 158 a minute (111/88) and the waits for memory there to upload 588 ms (114/193); the card full (7,293 MB), 202-229 textures waiting for their memory. **The user: the picture looked good, textures loaded slowly.** Next: the card's room for textures with rays (C6, B10); a second run to confirm the frame |
| 73 | `2026-11-29_18-36-43` | T30: run 72's switches without `VICTORY_MEMORY_MAP=6`, and the targets' room given up once they settle (`VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS`, on by default); standing still 18:39:42 to 18:49:42 | **100.1 ms** (72: 92.9, 69: 101.8, 70: 102.9), p95 109.3 (100.3) | **Textures made again 158 to 9 a minute, the frame of run 72 not confirmed, 0.7 GB more RAM.** The room kept for render targets was 0 in all 114 lines standing still (run 72: 646 MB); it was given up at 18:38:28, came back at 18:38:34 (655 MB, the targets grew again) and was given up for good at 18:39:14. Standing still the card 6,696 MB in use of a budget of about 6,718 with 1,070-1,410 MB of free texture blocks, under the 85 % line: textures let go only in one batch of 4,434 at about 18:44 (none came back), made again 77 in ten minutes (run 72: about 1,580). Textures shown after waiting for their memory: fewer (831 against 1,315 in ten minutes) but slower (8.0 s against 3.0 s, both halves); the waits for memory there to upload 445 ms (588). **The frame**: 100.1 ms with 6 % more draws (4,366 against 4,121), the same per draw; with runs 69 and 70 run 72's 92.9 ms was the place or chance: the list switches make the frame no faster and no slower. **RAM**: private 23.01 GB (72: 22.19; 69/70: 24.42/24.52), flat standing still (-100 to -13 MB a minute); host lists alive 906-1,006 (72: 925-1,031, run 71 without the switches: 1,911), the driver's 1 GiB command-memory blocks 2,446 MB committed (72: 2,435, run 68: 3,206). The 0.8 GB over run 72 is memory shared with the card (`video memory as the system counts it`: 7,792 MB median against 7,075): in the map write-combined 8,428 MB against 8,031 (75 blocks of 32 MB against 72, one of 256 MB new) and 65 plain blocks of 64 MB against 61 (memory the kernel maps for the card); the card's own use the same (6,696 against 6,625). Guess: with the room given up more textures stay (host copies the title fills 19,759, 1,834 MB, against 15,976, 1,536 MB), and what no longer fits on the card is held in the PC's memory; not proven, one run. **The first cutscene (the user: "very stuck")**: frames of 1.4, 1.1, 3.4 and 4.1 s between 18:38:34 and 18:39:03 (run 72 at the same point at most 1.05 s), in which the title itself did not submit (the card 2 to 6 % busy, the submitting thread idle, CPU about 30 %); the PC 1.9-2.3 GB free (72: 2.6-3.0), the memory shared with the card 8.45 GB (72: 7.3-8.0), the working set falling 24.0 to 22.1 GB: likely the title's pages read back from the page file (a guess). The room was kept during most of those stalls (553-655 MB). The loading's copies landing on others back at run 69's level (frames 1433-2033: 531 stale, 117 + 348 landing, 78 MB written over; 72: 42), standing still 0-1; every compacted-size query answered. The title quit cleanly (exit 0). Next: the same run with `VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=0` (run 74), to tell the room's share in the 0.7 GB and the cutscene from chance |
| 74 | `2026-11-29_18-53-48` | T31: run 73 with `VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=0` (the room kept for the run, as run 72; no memory map); standing still 18:56:13 to 19:06:13 | **94.6 ms** (73: 100.1, 72: 92.9), p95 102.9 (109.3) | **The room kept again: less RAM, a quieter cutscene, more textures made again.** Kept for targets 542-557 MB standing still (72: 646, 73: 0); host copies the title fills about 16,000 alive, 1,530-1,560 MB (72: 15,976, 1,536; 73: 19,759, 1,834). Textures made again 108 a minute (73: 9, 72: 158), let go 246 (234 in 72); shown after waiting for their memory 1,045 in ten minutes, 6.2 s on average (73: 831, 8.0 s; 72: 1,315, 3.0 s); the waits for memory there to upload 23 ms (73: 445, 72: 588). **RAM**: private 22.59 GB (73: 23.01, 72: 22.19), the PC's memory shared with the card 7,415 MB median (73: 7,792, 72: 7,075), write-combined 8,015 MB (73: 8,428, 72: 8,031), 64 plain blocks of 64 MB (73: 65, 72: 61); RAM free 4.03 GB (3.69). So the two runs with the room kept lie 0.4 GB apart, and run 73 without it 0.4 GB above the higher: giving the room up costs some 0.4-0.8 GB of the PC's memory (one run against two). **The first cutscene**: the longest frames before standing still 0.80 and 0.51 s (73: 4.1, 3.4, 1.4; 72: 1.05, 0.81). **The frame**: 94.6 ms with 3 % more draws than run 73; the card waited on less (the submitting thread 4.1 ms against 9.0): with the room kept 92.9 and 94.6, given up 100.1 (one run: no speed claim). The loading's copies landing on others 61 MB (73: 78, 72: 42), standing still 0. Reading: giving the room up fills the card further with textures, which then go back and forth less, but more of the title's card memory lands in the PC's memory, and with about 2 GB free the cutscene waited on the page file (a guess) |

---

## 5. Other forks

Cloned beside this repository (read only, never built or run): `C:\Users\milan\Documents\kelvaroq`,
`...\trustno1`, `...\sley`. Match their commits by subject, not `git cherry`.

| Source | What it is | Taken | Worth taking next |
|---|---|---|---|
| **trustno1-coder/VIctory-NVIDIA** | many forks merged; RTX 5070 12 GB, 26 to 30 fps at 1440p with DLSS; fxceless's base since 2026-11-27 | four patches, DLSS (foxhound's Streamline port), the merge of `0cef07e` (volumetrics, raw view clamp, slot heaps, probe filter, window input; not its reflection stand-in), `a7b8667` and part of `19720fe` by hand; on 2026-11-29 for ray tracing `801070ae` (`dxr.rs`), `655611b6` and `49269a79` (B10) | the reflection stand-in `2db59d4`, `f89b79d`, `9b91d27`, `9f6fb77` (B11); `2ad55e6`, `abf1020`, `4cee21f` (A4); `854f57f` |
| **fxceless/victory-fork** | the base of kelvaroq and VIctory-Fast; ray tracing on by default since 2026-11-27 | the spare-block bound (from pull request 1500) | `2eade68` texture blocks gated by the card's budget; the dynamic-slot wait (`a076776`); pull request 1500 (draft) bounds for 16 GiB RAM and 8 GiB cards; its ray-tracing fixes (B10) |
| **maren-halv/VIctory-Fast** | cool_fox syncs; RX 9070 XT 16 GB: Series S 1080p **16.7 GB RAM**, 8.2 GB VRAM, ~30 fps | the heap pass dedup (`79a92c7`) | `allocator_pool_caps` (lists 96 to 128, preludes 16 to 24 by private bytes, `f1d9f52`); VRAM keep marks 82/90 %, texture room 84 %; shared-memory spill counted as pressure; the texture budget let-go (`d32bc4f`, T7) |
| **kelvaroq** (stellarr-studio) | 65 patches on fxceless; its new memory layer and DXR build are not public | ideas; `0033` and a case of `0047` tried for B4 and taken out (no gain); `0047`'s reading of `0x218` (B9) | `0052` paired waves (B4, B17), `0054` texture level budget (B12, C6), `0038` to `0040` direct constants (A4), `0056` ray tracing (B10) |
| **Spaghetih/victory-sley-fork** | cool_fox base, RTX 4070 Ti | the host FidelityFX idea, nine fixes | `VICTORY_TEXTURE_NO_WAIT=0` (B2, T16), `67028e2` readback reuse |
| **Belobug** (upstream) | the base of this fork | merged at `aaf0f31` | sync when it moves |

---

## 6. Reference

### How to read a run

`out\runs\<time>\` holds `victory.log`, `stdout.log`, `stats.csv`, `settings.txt`, `summary.txt`, `world.txt`,
`frames\` and `ask\`.

```powershell
scripts\compare-runs.ps1 out\runs\<run a> out\runs\<run b> -From1 <hh:mm:ss> -To1 <hh:mm:ss> -From2 <hh:mm:ss> -To2 <hh:mm:ss>
scripts\ab-summary.ps1 out\runs\<run> -From <hh:mm:ss> -To <hh:mm:ss>
scripts\watch-run.ps1 -Replay out\runs\<run>
```

| What | Recognised by |
|---|---|
| Frame | `<fps> fps, <ms> ms/frame (<prep> preparing ...; <gpu> on the GPU; <back> copying back ...), <n> draws/frame` |
| The submitting thread | `preparing per frame, the submitting thread: ...`; `waited for flights, per frame: ...` |
| Memory | `copystat: memory: ...`, `memory of textures`, `memory, what holds it` (host lists alive), `memory, windows` (idle host lists, lists exchanged for a fit), `memory map` and `memory map, other private allocations by size` |
| Growth | `memory growth a minute over the last 10 minutes` (private, own, shapes, windows, textures, card, shared, handles) |
| What grows, by code | `memory by site` and `memory by site, grown most` (`VICTORY_ALLOC_SITES=1`) |
| Lists | `list calls translated by threads of ours per frame (VICTORY_THIN)` (with our lists waiting and let go); `new host lists for the title's lists left open per frame` |
| Pipelines | `host pipelines all made` (made, loaded, started early, title pipelines, shared) |
| Placed views | `memory, placed views` |
| The card's budget | `video memory as the system counts it`; with headroom `the card's budget less this much` |
| Textures late | `textures shown, since the start (crate::texlate)` |
| A/B phases | `A/B phase n bits b on [..]` |
| Asks | `asked: ...`; `target capture requested` |

### What stays missing from the picture

| What | Count | WP |
|---|---|---|
| Compute programs that do not translate | 3, all of the title's FidelityFX upscaler (only without DLSS) | B4 |
| Compute pipelines the driver refuses | 1 (`6b82bc7d`, a visual effect) | B17 |
| Pipelines through device method `0x1c8` | 16,384 calls or more | B9 |
| The ray-tracing structure builder (off: `VICTORY_BVH_BUILDER` unset) | 260 to 3,600 draws a frame | B10 |
