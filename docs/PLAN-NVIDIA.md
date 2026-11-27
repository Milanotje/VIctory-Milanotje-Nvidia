# Plan: VIctory on NVIDIA (RTX 3070, 8 GB)

Rewritten from scratch on 2026-11-27 (afternoon), after 33 runs, three independent studies of this repository
and its runs (Dutch, `C:\Users\milan\Documents\Codex\2026-11-27\kan\outputs\`: the code study, the performance
study, the port study and the buffer study) and a reading of four other forks. The plan before this rewrite,
with the full history of every work package, is in git: `git show 2218b60:docs/PLAN-NVIDIA.md`.

The PC: Ryzen 7 5800X (8 cores, 16 threads), 32 GB RAM, pagefile 32 to 48 GB, GeForce RTX 3070 8 GB (driver
621.40), 1080p output, Windows 11, Series S profile (the world drawn at 1280x720 and upscaled).

Each fact says whether it was **measured** (in a run here), **read** (in the code) or is a **guess**. Code is
named by file and function; line numbers move. Raw data: `out\runs\<time>\`.

Contents: 0 rules · 1 where it stands · 2 the plan · 3 work packages · 4 the runs · 5 other forks and studies ·
6 reference.

---

## 0. Rules

### Giving a work package to a session

> Read `docs/HANDOVER.md`, then `docs/PLAN-NVIDIA.md` sections 0 to 2 and work package **<ID>**, and carry it
> out. Keep to section 0. If you need a run, set it up and ask me to start the game.

### Rules

1. **The user starts the game; a session never does, also not when asked.** `game_scarlett_master.exe` is an
   unsigned download. Allowed, because no code of the game runs: `victory config`, `inspect`, `shaders`,
   `translate`, `warm` and `run` without `--execute`. `victory replay` resets this card's driver (K2): only
   with the user's permission, game off.
2. **The game's window stays in front during a run.** When it loses focus the layer suspends and ends the
   title ("window closed: suspending the title", runs 31a and 32).
3. **Building**: `cargo build --locked --profile diag -p victory --features diagnostics` (about 1 minute,
   `target\diag\victory.exe`). It fails while a run holds the exe; never build or test heavily while the user
   measures.
4. **Before a commit**: `cargo test --workspace` and `cargo xtask policy`. The test
   `xtask switches::documented_switches_are_read` fails when a document names a `VICTORY_...` switch the code
   does not read. `watch::port7_tests::no_write_is_lost_with_port_7` and
   `timeline::report::tests::real_waits_are_recorded_with_who_ended_them` fail now and then under load and pass
   alone. **Nothing of the game is ever committed** (`docs/asset-policy.md`).
5. **Measuring speed**: one change at a time, the same place (the first place after the intro), two minutes
   standing still, compared with `scripts\compare-runs.ps1`. Runs with nothing changed spread from **94 to
   112 ms**, and blocks of two minutes inside one long run from 95 to 107 ms. **A speed claim needs three runs
   of each side, alternating** (baseline, candidate, baseline, ...), and a median outside the spread. One run is
   enough for a picture check or a diagnostic. The p95 in our logs is of 5-second interval means: it hides
   single hitches.
6. **Picture check after every change to order, copies or readback**: the window (frosted glass), the phone,
   faces in the cutscene, and a short walk, not only standing still.
7. **New behaviour behind a switch** `VICTORY_...`, off by default, with a comment where it is read. A gain
   confirmed by rule 5 goes into the NVIDIA profile (`scripts\play-logged.ps1`), later on by default (K6).
8. **Translator changes**: bump `TRANSLATOR_VERSION` (`crates/victory-shader/src/lib.rs`) with any change to a
   shader's DXIL, then `target\diag\victory.exe shaders` (about 3 minutes) before the next run. That run makes
   the pipelines again: its timing does not count.
9. **Git**: branch `a-publier`. Commit when the user asks, push (`git push origin a-publier`) when the user
   asks. Messages in English with the measurement; in Windows PowerShell write the message to a file
   (`git commit -F <file>`). Everything on GitHub in English; the conversation in Dutch.
10. **Upstream** is the remote `upstream` (Belobug/VIctory-Belobug-AMD `a-publier`, merged last at `aaf0f31`).
    Other forks are cloned beside this one (section 5); take a commit by `git cherry-pick --no-commit` after a
    trial on a scratch branch, and name its source in the message.

### How a run goes

```powershell
scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -More @{NAME='value'}
```

The NVIDIA profile in the script: `VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5`,
`VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`, `VICTORY_TEXTURE_MAX=512`,
`VICTORY_TEXTURE_LOOK_MS=500`, and DLSS (`VICTORY_DLSS=1`) when NVIDIA's Streamline files are in
`Documents\streamline` (`-NoDlss` leaves it off); `victory warm --used` runs before each start. All on top of the
script's own set (`VICTORY_THIN=1`, `VICTORY_TEXTURE_NO_WAIT=1`,
`VICTORY_AMBIENT=0.8`, ...). `-CaptureWorld` keeps pictures of world frames; `-Profile <from>,<to>` profiles.

The session follows the run with the Monitor tool on `powershell -NoProfile -File scripts/watch-run.ps1`,
checks `out\runs\<time>\settings.txt` for the switch, notes the local time when the user says they stand still
("ik sta stil"), and compares after two minutes.

---

## 1. Where it stands (2026-11-27)

### The frame

- **Measured (runs 38 to 42, three a side)**: with DLSS **86.6 ms** a frame (11.5 fps, best run 78.0), without
  94.3 ms (run 30: 94.5, p95 101). Run 3, before this work: 249 ms. 30 fps needs about 53 ms less. The figures
  below are run 30's, before DLSS took the card's upscaling off.
- **What sets it** (run 30 medians): the submitting thread works **86 ms** a frame and waits for the card 51 ms
  of it; copying back 25 ms; the card is "96% busy". That number is the time the layer's work stands in the
  card's queue, **not** shader or memory saturation: which pass costs most is not known yet (A3).
- **Where the bytes go** (the buffer and port studies, runs 28 to 30): one title buffer of **21,045,760 bytes**
  (`0x1412200`) is copied whole from title memory **twice a frame** (42 MB, 3.9 to 4.8 ms of CPU work in
  `shadow.rs` `Shadow::update` → `update_free` → `copy`, the "copied whole" path for memory not watched), sent up
  21 MB and read back 21 MB a frame: **46% of all host-copy traffic**. Sixteen compute programs bind it (UAV,
  slot s0+88) next to a 1920x1080 output and 1280x720 inputs: the screen-sized pass after the world is drawn,
  most likely the title's FidelityFX upscaler (A1, A2).
- **Memory** (run 30, 11:57:04): private 23.7 GB of 32, free 2.6 GB; card 6.46 of a 7.08 GB budget. Windows
  (copies of title memory ranges) 3,248 MiB over 3,092 MiB of title memory, 2,164 MiB of them ever copied
  (C1). Host copies of textures whose title memory is gone: about 219 MiB (C2).

### What helped (kept)

| Change | Measured |
|---|---|
| Pipelines made ahead (`victory warm --used`), pagefile 32-48 GB | baseline 249 ms; no more running out of commit |
| `VICTORY_SHARED_POOL=1` (small shared buffers from pooled blocks) | 249 to 211 ms |
| `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` | no more passes without room |
| `VICTORY_CARD_BUFFERS_MIN_MB=1` (title buffers on the card from 1 MiB) | **165 to 100 ms**, the biggest step |
| `VICTORY_TEXTURE_MAX=512` | 97 ms, no textures let go (loading screens blurry: B5) |
| `VICTORY_TEXTURE_LOOK_MS=500` | p95 334 to 122 ms over a whole run; late textures 4.0 to 3.3 s |
| Four patches from trustno1-coder (helper priority, fewer wake-ups, BC7 rotation, card copies from a list) | 97.3 ms; the submit thread 94 to 81 ms (within the spread, kept) |
| Translator fix for `CS_AlphTransmissionPrefilterMip` (`2da4beb386509b77`) | **the window's frosted glass back**, the phone white; no cost (94.5 ms) |

### What did not help (do not try again without a new reason)

`VICTORY_LEVELS_ON_DEMAND=1` (card far over budget), `VICTORY_TEXTURE_ROOM_PERCENT=80` (black rooms),
`VICTORY_SUBMIT_FRAMES=2` (no gain), `VICTORY_PLACED_ORDER=1` (fill wait halved, frame the same, more glitches),
`VICTORY_CARD_BUFFERS_MB=1300` with `VICTORY_CARD_WINDOWS_MB=650` (no gain, 183 textures a minute let go),
`VICTORY_SKIP_PIPELINES=c720c39d47924869` (was a stand-in for the window; not needed since run 30).

### What the user sees that is wrong

| What | WP |
|---|---|
| About 10 fps | A1 to A4 |
| The phone's screen is black (its app is drawn, but not shown) | B1 |
| Faces of coloured blocks in the cutscene (the waitress, frame 2450 of run 31) | B2 |
| The window in the cutscene shows too much of the room; no ray-traced light | B3 |
| Lucia's mouth does not move | B4 |
| Loading screens blurry | B5 |
| Textures late after loading (3.3 s for those that wait for the game's streaming) | C4 |

### Built, not run yet (this session, uncommitted until the user asks)

- **The host FidelityFX upscaler at any profile** (`apps/victory/src/run.rs`): with `VICTORY_FIDELITYFX_DIR`
  set, AMD's PC `amd_fidelityfx_upscaler_dx12.dll` serves the title's FSR calls also on Series S (before: only
  with `-Fsr4K`). A1.
- **Nine fixes from the sley fork** (section 5): a use-after-free in `resource.rs` `alias_of` (the alias source
  is now held while copied, `Held`, with `object::add_ref_alive`), null constant buffer views, unaligned shader
  bytecode, dynamic slots after a split submission, and five translator fixes (unsigned conversions, f16
  inline constants, SDWA sign extension, a voxel visibility shader's wave64 mask, immediate samplers chosen
  across uniform branches). `TRANSLATOR_VERSION` 4: refill the shader cache before the next run.
- **`VICTORY_TARGET_WATCH` looks at overlap** (B1): textures and views that share any memory with the watched
  target, also those that start before it.

---

## 2. The plan

Three tracks, in this order of value. Within a track, top to bottom.

**A. Frame rate.** The card's queue is full and the submitting thread waits on it, so first take work off the
card, then off the submitting thread.

1. **A1** the host FidelityFX upscaler (built; needs AMD's DLL from the user) — the largest single candidate.
2. **A2** the 21 MB buffer's two whole copies a frame — if A1 does not remove it.
3. **A3** rank the card's passes by time (the timeline and GPU timing) — to choose the next target by
   measurement, not by guess.
4. **A4** the submitting thread (the fill wait F6, the heap pass, patch 2's misses) — once the card has room.
5. **A5** DLSS in place of FSR (foxhound/trustno1) — a picture choice after A1.

**B. Picture.** One run each, judged by the user.

1. **B1** the phone's screen. 2. **B2** faces of coloured blocks (`VICTORY_TEXTURE_NO_WAIT=0`). 3. **B3** the
window's reflection layer. 4. **B4** the six refused and three untranslated compute programs (wave64), and the
mouth. 5. **B5** sharp loading screens. 6. **B6** the light in shade.

**C. Memory and loading.** 1. **C1** RAM: the window grid. 2. **C2** VRAM: textures whose memory is gone.
3. **C3** dynamic slots in long sessions. 4. **C4** textures late after loading.

**D. Tools and defaults.** D1 the measuring protocol, D2 `compare-runs.ps1` fixes, D3 the traffic counter's
cost, K6 the profile as defaults for small cards, K2 the replay.

### Next three steps

1. **DLSS (A5) done**: 94.3 to 86.6 ms over three runs a side, in the profile. Next for frame rate: the submit
   thread (A4, 51 to 54 ms of work a frame with DLSS) and A3 (what still fills the card).
2. **Loading (C4)**: two runs with `-TextureStore` (the first fills the store, the second shows whether the
   cutscene's textures come at once); the launcher now makes the pipelines before every start.
3. **RAM (C1)**: `VICTORY_WINDOW_KB=1024`, one change, against the run before it. Then B1 and B2 (the phone,
   `VICTORY_TEXTURE_NO_WAIT=0` for the faces), and A3 (rank the card's passes).

---

## 3. Work packages

### A1: The host FidelityFX upscaler

- **Why**: on Series S the title upscales 1280x720 to 1920x1080 with AMD's FidelityFX, and the console library
  (`amd_fidelityfx_upscaler_xbox.dll`, loaded by the title) runs here as translated console shaders on the card.
  **The sley fork measured** on an RTX 4070 Ti, Series S, prison prologue: **GPU 158 to 32-42 ms a frame, 4.6 to
  10-12 fps**, no device removal (its commit `b3c5098`). And our 21 MB buffer (A2) is bound by sixteen compute
  programs next to a 1920x1080 output and 1280x720 inputs: very likely this library's work (**guess**, checked
  in step 3).
- **Read**: `crates/victory-hle/src/modules/fidelityfx.rs` serves `amd_fidelityfx_loader_xbox.dll`'s API with the
  PC DLL (FSR 4.1.2 where AMD offers it, else FSR 3.1: on an RTX 3070 it is 3.1); the work is recorded on the
  host list behind the title's (`crates/victory-gpu/src/external.rs` `record`, which with `VICTORY_THIN` waits
  for the list's earlier calls to be translated: `list/thin.rs` `for_external`). Until now only `-Fsr4K`
  (Series X at 4K) used it; **built**: `run.rs` uses it whenever `VICTORY_FIDELITYFX_DIR` is set.
- **What the user does**: download AMD's signed DLL from AMD's own GitHub, the FidelityFX SDK v2.4.0,
  `Kits/FidelityFX/signedbin/amd_fidelityfx_upscaler_dx12.dll`
  (https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/v2.4.0/Kits/FidelityFX/signedbin), into a
  folder outside the repository, e.g. `C:\Users\milan\Documents\fidelityfx\`. It is AMD's, not part of this
  repository.
- **Run 34** (one run, picture and function):
  `-More @{VICTORY_FIDELITYFX_DIR='C:\Users\milan\Documents\fidelityfx'}`. The log must say
  `FidelityFX: selected PC upscaler` with the version. Check: the picture (sley saw **banding around lights**
  with FSR 2 and 3, not with FSR 4 emulated), the frame line's "on the GPU", the card's busy share, and whether
  the 21 MB buffer is still in the traffic line (`bytes of host copies over the bus per frame`, length
  `0x1412200`).
- **Then** three runs each side (rule 5). If it wins: into the profile, with a note in the launcher on where the
  DLL comes from. If the banding is bad: A5 (DLSS), or the RCAS sharpening switch from sley
  (`c8f0028`, not ported).
- **Done when**: frame median beyond the spread in three-and-three, the picture accepted by the user.
- **Run 34** (`2026-11-27_15-52-39`, the DLL in `C:\Users\milan\Documents\fidelityfx\`, AMD-signed, 4.1.2.4555):
  AMD offers this card FSR **3.1.6**; one context, 1280x720 to 1920x1080, flags `0x29` (HDR, inverted depth,
  auto exposure); the first dispatch had jitter `[-0, -0]`, motion-vector scale `[1, 1]`, no reactive or
  transparency mask. The first 11 minutes made 750 pipelines (translator 4, rule 8). Standing still 16:03:52 to
  16:05:52 against run 30: **84.5 ms** (94.5), p95 **92.2** (101.1), 11.8 fps; the submit thread works 57 ms (86)
  and waits for the card 9 ms (51); the title waits at present 5 ms (40); **the 21 MB buffer is gone from the
  traffic** (all copies 91 to about 42 MB a frame), so it was the console upscaler's. The cost: the card's
  memory 7.2 to 7.7 GB and **2,094 textures let go a minute** (0). **The picture is not acceptable** (the user):
  Lucia soft, her hair full of pixel artefacts, artefacts appear around her when the camera turns. The window
  stays frosted glass. Not into the profile.
- **Next for A1** (the picture first, then three-and-three):
  1. Log jitter and motion-vector scale for the first twenty dispatches, not only the first (`fidelityfx.rs`,
     the "recorded the title's temporal dispatch" line): artefacts around a moving character are what a
     temporal upscaler gives with jitter that does not move, the wrong sign, or vectors at the wrong scale.
  2. Sharpening: the title asks for none; the PC upscaler without RCAS looks soft (the sley fork's `c8f0028`
     adds a sharpening switch).
  3. If FSR 3.1 stays poor on hair (no reactive mask from the title): A5, DLSS on this RTX card.
  4. The card memory it takes: watch textures let go once the picture is right; with `VICTORY_TEXTURE_MAX=512`
     already, the room may have to come from the render target reserve (1900 MB).
- **Built for run 35** (`fidelityfx.rs` `record_dispatch`, after sley `b3c5098` and `c8f0028`): the line
  "FidelityFX: an upscaling's values" for the first twenty dispatches and every 600th (jitter, vector scale,
  sizes, sharpening, frame time, pre-exposure, reset, camera, flags, the resources' descriptions and states);
  `VICTORY_FFX_SHARPNESS=<0..1>` turns RCAS on; `VICTORY_FFX_MV_SCALE=<k>` multiplies the vector scale (an
  experiment for the artefacts).
- **Run 35** (`2026-11-27_16-28-00`, pipelines made ahead by `victory warm --used`, `VICTORY_FFX_SHARPNESS=0.5`):
  the jitter moves each frame (within ±0.5 pixel, a proper sequence), the vector scale is `[1, 1]` and stays so,
  pre-exposure 1, camera near 10000 and far 0.15 (inverted depth), dispatch flags 0. foxhound found the title's
  vectors in render pixels (its `docs/dlss.md`), so `[1, 1]` is right: **jitter and vectors are not the cause**.
  Standing still 16:30:40 to 16:32:40: **89.2 ms**, p95 97.7; the submit thread works 56 ms and **waits 0 ms for
  the card**. The user: sharper, the artefacts around Lucia stay; the opening cutscene loaded almost nothing and
  was very slow.
- **Run 36** (`2026-11-27_16-37-41`, also `VICTORY_SKIP_PIPELINES=731a39171b568298`, the heat-haze pass foxhound
  found writing wrong motion inside characters and trustno1-coder leaves out by default): the user: Lucia better
  but still poor, the cutscene's textures again missing or late. Standing still only 75 s (16:41:29 to 16:42:44):
  81.1 ms, p95 91.6, **4,387 textures let go a minute**.
- **Where A1 stands**: the PC upscaler takes the card off the critical path (the submit thread waits 0 to 9 ms
  for it instead of 51) and gives 81 to 89 ms, but (1) FSR 3.1 without a reactive or transparency mask from the
  title leaves artefacts on hair and around moving characters, which the console's own upscaler did not show;
  (2) its own resources (about 450 MB, made by the DLL on our device, outside the layer's room accounting) push
  the 8 GB card over: textures are let go and the cutscene loads late. Not into the profile. The ways on: DLSS
  (A5), which on this card has no such mask problem and smaller resources at 1080p; or room for FSR made
  elsewhere (the render target reserve of 1900 MB, `VICTORY_CARD_ROOM_FOR_TARGETS_MB`, counted against the
  upscaler's memory).

### A2: The 21 MB buffer's two whole copies a frame

- **Measured** (buffer study, runs 7, 8, 28 to 30): 21,045,760 bytes copied whole twice a frame from title
  memory to the host copy's CPU side (42 MB, 3.9 to 4.8 ms), sent up 21.05 MB and read back 20.97 MB a frame,
  in every run since run 7. Bound as UAV s0+88 by sixteen compute programs in the cutscene (frame 2434 of run 31:
  `6a6c7b7fde59134f` 120x68 groups with a 1920x1080 UAV, `f46117391dd81461`, `8cbd7f5b9ce7530c`,
  `85dea520c893a3d9`, ...). The address differs per run: select it by length.
- **Read**: `shadow.rs` `Shadow::update` (skips pieces still under a GPU write), `update_free` (asks the write
  watch for changed pages unless the range is `NOT_WATCHED`; a failed ask keeps that state, then `copy` whole:
  "copied whole (memory not watched)"); uploads booked in `host.rs` (around the "upload" traffic count),
  read-backs per piece (`host/traffic.rs`). `shadow.rs` notes that an earlier "changed words only" try broke
  indirect light and geometry.
- **Approach** (after A1; skip if A1 removes the buffer):
  1. A diagnostic for this length only: when and why the range became `NOT_WATCHED` (allocation kind; HLE's
     `MEM_WRITE_WATCH` in `xmem.rs` is added to some reservations only), and what triggers each of the two
     refreshes a frame.
  2. `VICTORY_UPCOPY_CHECK` (`host/upcheck.rs`) once, for correctness only: does the CPU side ever hold
     something newer than the card's?
  3. The smallest fix for the cause found: restore write watching for that allocation; or skip the second
     refresh when nothing changed; or, if only the card reads it, keep the card's copy and read back on the
     first CPU read.
- **Done when**: one or no whole copy a frame, three-and-three faster, the picture unchanged (rule 6).

### A3: Rank the card's passes by time

- **Why**: "96% busy" says the queue is full, not what fills it. Without a ranking every card-side fix is a
  guess.
- **Read**: `VICTORY_TIMELINE` (`crates/victory-gpu/src/timeline.rs`: submissions, waits, overlap of queues),
  `VICTORY_GPU_TIMING` (`host.rs`: timestamps per command list; it runs lists apart and changes overlap: for
  attribution only).
- **Approach**: one run with the timeline for two short windows standing still and one while loading; then the
  GPU timing for the costliest lists; group by kind (the title's passes, our hash and compare passes, copies) and
  rank by time a frame and count. Pick the costliest pass that can be avoided or made cheaper.
- **Done when**: a ranked list in this plan, and the next card-side work package chosen from it.

### A4: The submitting thread

Once the card has room (after A1 to A3), the submitting thread (81 to 86 ms of work) becomes the limit. **With
DLSS (runs 38 to 41) it is**: it works 51 to 54 ms a frame and waits 0 to 7 ms for the card.

- **First, where the 51 ms go**: a run with `-Profile <from>,<to>` (the busiest threads' stacks) and the frame
  line's split of the submit thread's time; then port what matches from foxhound (in trustno1-coder's tree):
  new host lists left open for the title's next reset (`a7b8667`, about 200 needless closes and resets a frame,
  about 1 ms), a submission's batch kept and one walk for the spans (`19720fe`), the texture queue's marks and
  batched tells (`2ad55e6`, `abf1020`). None applies as it is: hand ports.

- **F6, the fill wait**: 40 to 80 ms a frame waiting for one 240-byte fill at `0x992738280` (every run), in
  `BEHIND_PLACED`. `VICTORY_PLACED_ORDER=1` halved it but gained nothing while the card was full and showed more
  glitches (run 20). Next: a line in `card_steps.rs` `cut_for` saying why it did not cut; then Kelvaroq's way
  (table constants read on the card in queue order, its patches 0038 to 0040) rather than reordering.
- **The heap pass**: 16 to 24 ms a frame (`host/aside.rs`); let it look only at slots marked since the last
  pass.
- **Patch 2's misses**: about 100 view records a frame no patched store reports
  (`port_descriptors.rs` fallback); many are data written by `create_placed_srv`, not views: count them apart.
- **The traffic counter's own cost** (D3): read-backs are booked one piece at a time under one lock.

### A5: DLSS in place of FSR

- **Where**: foxhound and trustno1-coder route the title's FidelityFX dispatch to DLSS Super Resolution (and
  frame generation) through NVIDIA Streamline (foxhound `fc8b9ca`, `d11233a`, `4fcaebd`; trustno1's F1 menu).
  Streamline's DLLs (about 70 MB) come from NVIDIA, not the repository.
- **When**: after A1, if FSR 3.1's picture (banding) is not acceptable, or as a quality option. Large port
  (foxhound's DLSS and frame generation switches), so not before A1 has shown the path works here.
- **Built (2026-11-27, after runs 34 to 36)**, DLSS Super Resolution only, no frame generation:
  `crates/victory-gpu/src/streamline.rs` (foxhound's, trimmed to the upscaling: load and sign check of
  `sl.interposer.dll`, `slInit` with manual hooking and no downloads, `slSetD3DDevice` when our device is made
  in `host.rs`, then per upscaling the optimal-settings query, `slDLSSSetOptions`, `slSetConstants` and
  `slEvaluateFeature` recorded on the host list behind the title's, through `external::record`),
  `streamline/abi.rs` and `streamline/plan.rs` (foxhound's, unchanged, with their tests), and
  `crates/victory-hle/src/modules/fidelityfx_dlss.rs` (foxhound's `Interpose`): the title's imports of
  `amd_fidelityfx_loader_xbox.dll` stay its own console library for everything (contexts, queries) except the
  upscale dispatch, which DLSS takes. So the console FSR's shaders and its 21 MB buffer's traffic go, and **AMD's
  PC upscaler and its 450 MB are not needed** (`run.rs` skips it when DLSS is on). Switches: `VICTORY_DLSS=1`,
  `VICTORY_STREAMLINE_DIR`, `VICTORY_DLSS_PRESET`, `VICTORY_DLSS_JITTER`, `VICTORY_DLSS_MV`,
  `VICTORY_DLSS_REACTIVE`; the launcher's `-Dlss` sets the first two (folder default `Documents\streamline`).
- **What the user does**: NVIDIA's Streamline SDK v2.14.16 from NVIDIA's GitHub
  (`streamline-sdk-v2.14.16.zip`, about 263 MB); from its `bin\x64` the session copies `sl.interposer.dll`,
  `sl.common.dll`, `sl.dlss.dll` and `nvngx_dlss.dll` into `Documents\streamline` after checking NVIDIA's
  signatures.
- **Run** (one, picture and function): `-Dlss`; the log must say `Streamline: DLSS Super Resolution is supported`
  and `DLSS: upscaling recorded in place of the title's FidelityFX`. Check Lucia's hair and the edges while the
  camera turns (DLSS has no reactive-mask need), the cutscene's textures (no FSR memory), and the frame time.
- **Run 37** (`2026-11-27_19-40-43`; the four DLLs from NVIDIA's `streamline-sdk-v2.14.16.zip`, all signed by
  NVIDIA, in `Documents\streamline`): Streamline 2.14.16, NGX 310.9.16, DLSS supported on the RTX 3070 (driver
  621.40); the title's FidelityFX imports go through ours, its context is made by its own library (1280x720 to
  1920x1080, flags `0x29`), and **every upscaling was done by DLSS** (mode quality, the optimal render size
  1280x720, vector scale 1/1280 and 1/720, no failure). The user: **the hair looks much better than with FSR**.
  Left: blocky squares on the hair's rim light against the window (a staircase of tiles along the backlit edge,
  also squares inside the hair), which look like a tiled lighting or hair pass, not DLSS (B7). Streamline warns
  once: `presentCommon() was not observed`: without its present hook its bookkeeping and garbage collection do
  not run (foxhound's present switch, the swap chain as Streamline's proxy; not ported). The first
  7 minutes were `victory warm --used` (pipelines still to make). No stand-still was timed: the world median
  116.6 ms over the cutscene.
- **Run 38** (`2026-11-27_19-56-43`, `-Dlss`, standing still 19:59:33 to 20:01:33 against run 30): **88.5 ms**,
  p95 93.4 (94.5, 101.1); the submit thread works 54 ms (86) and waits 0 ms for the card (51); the title waits
  6 ms at present (40); **no textures let go** and VRAM 7.37 GB (7.23): DLSS takes about 150 MB where AMD's FSR
  took 450. As fast as FSR (runs 35, 36) with a better picture.
- **The present hook, built after run 38** (`streamline.rs` `present_hooked`, after foxhound's): with DLSS our
  swap chain is Streamline's proxy (`slUpgradeInterface`), so that it sees each present;
  `VICTORY_STREAMLINE_PRESENT=0` leaves it out. Run 39: "our swap chain is Streamline's proxy of it", and the
  `presentCommon() was not observed` error is gone.
- **Three runs a side, alternating (rule 5)**, standing still two minutes at the usual place:

  | | baseline (the title's console upscaler) | DLSS |
  |---|---|---|
  | 1 | run 30: 94.5 ms, p95 101.1 | run 38: 88.5 ms, p95 93.4 |
  | 2 | run 40: 94.3 ms, p95 102.9 | run 39: 86.6 ms, p95 98.3 (with the present hook) |
  | 3 | run 42: 93.0 ms, p95 98.6 | run 41: 78.0 ms, p95 85.0 |
  | median | **94.3 ms** | **86.6 ms** (-8%) |

  The slowest DLSS run is faster than the fastest baseline. With DLSS the submit thread works 51 to 54 ms
  (73 to 86 without) and waits 0 to 7 ms for the card (12 to 51); no textures let go. **Into the NVIDIA profile**
  (`scripts\play-logged.ps1`: on when `Documents\streamline` holds the files; `-NoDlss` for a baseline).
- **Done** (A5). Left: the blocky light on skin and hair (B7, not DLSS's).

### B7: Blocky light on hair

- **Seen (run 37, with DLSS)**: the backlit edge of Lucia's hair against the window is drawn as a staircase of
  square tiles; squares also inside the hair (light or shadow). With FSR (run 34) the hair was full of pixel
  artefacts too, so it is likely not the upscaler.
- **Also on skin** (run 37, the diner): lighter squares on Lucia's cheek and neck, faint ones on the
  waitress's face: a lighting pass per screen tile for skin and hair (subsurface scattering or shadow tiles,
  a guess), not the hair strands alone. In the same shot the waitress's face was whole (runs 21 and 31 had it as
  coloured blocks, B2): DLSS or chance, not known.
- **Candidates**: a pass that lights skin and hair per screen tile with waves of 64 (B4: three programs do not translate,
  six are refused), or the hair strands' own programs. The sley fork leaves out every program whose name holds
  `HairStrand`, `CS_VisHair` or `CSGenerateHair` (its `f4164f8`) as broken on its NVIDIA card: blunt, and it may
  change the hair itself.
- **A lead (2026-11-27, from trustno1-coder's `eeb17cc`)**: the volumetric light's two tiled programs
  (`CS_TransmissionVolumetrics_Tiled`, `_Tiled_LocalLights`) are wave64 programs that here took the approximate
  form (each half-wave its own result: a tile-wide result becomes two half-tile ones). They now take the widened
  form by default (`emit/mod.rs`, by their digests; `VICTORY_WAVE_WIDE=0` turns it off); `victory shaders` found
  exactly 2 translations changed, `TRANSLATOR_VERSION` 5. Light through skin and hair (transmission) computed
  per tile is a fair suspect for the squares; the next run shows it.
- **Run 43** (`2026-11-27_21-13-58`, DLSS, the trustno1 merge): **the squares are gone** (the user). The volumetric
  light runs now; while textures were still loading the picture was white with haze, after that normal. B7 is solved
  by the widened form. Standing still 21:25:23 to 21:27:23 against run 41: 74.6 ms (78.0), p95 81.1 (85.0), at 4,040
  draws (4,463); the card busier (the submit thread waits 19 ms for it, 4 before). The frame no worse.
- **Next**: if the squares stay, target dumps (`VICTORY_DUMP_TARGETS=1`) on the window shot (world frames +15 to
  +33, run 21) to find the target where the tiles first appear and the pass that writes it.

User reference during the 22-17-44 run: in the playable room, a close side view shows the marked area from the temple across the hairline to just above the ear. The blue dotted boxes are annotations. Use this viewpoint for the next skin/hair comparison. Run 43 cleared the squares in its tested shot; the cause of the marked appearance here is open, including whether it is related to B7 or B8.

### B8: The window's glass drawn over Lucia

- **Seen (run 43)**: where Lucia stands in front of the window, the part of her hair and back inside the window's
  rectangle is paler and hazier than beside it: a hard edge along the window's frame. The frosted glass (since run
  30) is laid over what stands in front of it.
- **Guess**: the glass pass (`c720c39d47924869`, B1 and run 27) is not depth tested against Lucia, or tests
  against a depth without her. A lead: foxhound's pixel programs that keep the console's early depth test
  (`41b4a05`, in trustno1-coder's tree, off by default there).
- **Next**: target dumps of the window shot; the glass pass's depth state in its ops line.

User clarification: when glass is behind the character, the part of the hair seen against the glass looks grainy. A distinct edge is visible where the background changes. For B8, compare adjacent parts of the same hairline on either side of the glass edge in the playable room. The screenshot establishes the symptom; the responsible render pass is still unknown.

B8 close-up: directly above the ear, the grain forms adjacent patches with straight horizontal and vertical boundaries. A narrow, smoother vertical strip separates two patches. Use those internal edges as landmarks when comparing intermediate images; the close-up alone does not identify the pass.

B8 investigation (2026-11-27): in the archived 10-27-53 run, frame 1620,
operation 3019 drew four mesh groups with pixel shader c720c39d47924869.
It had a 1280x720 colour target and a 1280x720 depth resource bound. The
trace says `state []`, so it does not establish the depth comparison or
whether the depth buffer contained Lucia. The 21-57-03 run finished normally
(85.1 ms world median), but has no frame ops files. For a picture check,
start the logged launcher with `-CaptureWorld -More @{VICTORY_DUMP_TARGETS='1'}`.
World frame +30 is selected by capture.rs and falls within the +15..+33
window shot observed in run 21. Inspect its presented image, depth target
and glass draw together. The capture run is for diagnosis only.

B8 capture 2026-11-27_22-17-44: settings confirmed. Frame 1350 (+6) shows Lucia facing the camera through wired glass. Glass draw 3678 binds depth 0x22c3d151b00. Its end-of-frame dump (target 270) shows a flat-looking pane with no visible character outline. The dump cannot tell what depth was present at draw 3678. Frame 1374 (+30) is washed out. The reported rear view with the hard edge across her hair is still needed. Capture that specific camera angle before changing depth handling.

At 22:20:36 local time the user reached the playable room. Frame 2096 (+752, saved 22:20:35) shows Lucia in profile with her ponytail against the bright window and the movement prompt visible. This is a later camera setup than +6. Only the presented image was captured at 2096. For a targeted repeat use -CaptureWorld with VICTORY_CAPTURE_WORLD_ALSO=752 and VICTORY_DUMP_TARGETS=1, then verify the shot against frame 2096; timing can shift between runs.

B8 follow-up: fixed frame offsets miss the user-selected angle. Added an opt-in diagnostic trigger in capture.rs. Launch play-logged.ps1 with -More @{VICTORY_CAPTURE_TRIGGER='1'; VICTORY_DUMP_TARGETS='1'}. Leave the game focused. When the user sees the marked hair/glass edge, the session creates an empty capture-next file in that active run's frames folder. At present the layer consumes the file and selects the next frame for the existing presented-image, ops and end-of-frame target dumps. Compare the glass and hair targets and the upscaled output at the marked edge. Live validation pending.

B8 live trigger verified, run 2026-11-27_22-25-11, frame 3789 at 22:28:43 local. The presented image shows the playable room from behind Lucia and to her side. The end-of-frame dump of the 1280x720 colour target 0x2586b5cbb80 already shows stippling across the hair and ponytail. Glass draws 8977 and 8986 bind this target with depth 0x2593f6835b0. Its normalized final dump is mostly white. These snapshots do not isolate the draw that creates the grain, and this wider view does not establish an exact match to the straight edges in the user close-up. Next diagnostic: compare the colour target immediately before and after the glass draws in the same frame.

Second live capture, same run, frame 4516 at 22:29:58 local: rear view directly facing the wired window. The head spans the left window edge. Bright stippling is visible along the right hair edge and upper ponytail in both the presented image and colour target 07. Glass ops 8376 and 8383 bind that colour target and depth 08. Use this camera angle for a before/after comparison; the end-of-frame outputs alone do not attribute the effect to either draw.

Next B8 picture check: use frame 4516 as the baseline. Repeat with VICTORY_SKIP_PIPELINES=c720c39d47924869 and the same capture trigger and target dumps. Match the head across the left window edge. Compare whether the grain boundary moves or disappears with the glass layer; changed background contrast can also affect hair visibility. Diagnostic only, pending.

B8 glass-off comparison (2026-11-27_22-31-23, frame 3220): settings match the requested skip; ops 6084 and 6085 explicitly drop pixel shader c720c39d47924869. Relative to frame 4516 the yard is clear and the bright granular rim on the hair is no longer apparent. The camera is farther back, with much brighter room exposure; this supports a contribution from the glass pass or the contrast it creates. It does not identify a depth-test fault or resolve the rectangular patches in the close-up. Keep the skip diagnostic only.

B8 pipeline-state investigation: the local known-pipelines.bin contains two entries with the exact mesh/pixel pair from frame 4516. One enables depth with EQUAL, the other disables depth. Both disable depth writes and stencil and enable blending on target 0. Pipeline presence alone does not identify the variant used by ops 8376/8383. The existing mesh path returned an empty diagnostics string, explaining state [] in all archived glass ops. Mesh and conventional draws now use the same draw-state formatter (pipeline/host.rs); the graphics pipeline settings themselves are unchanged. Diagnostic build succeeded. Next: glass enabled, live-trigger capture from the window angle. Read the state for each matching glass draw before deciding on a renderer change.

B8 live state confirmed (2026-11-27_22-39-31, frame 11728). Rear view with the left pane edge behind the head. Both glass draws, ops 9154 and 9161, use depth enabled, EQUAL (3), write mask zero, stencil disabled and blending enabled. Both bind the same 1280x720 colour and depth targets. This rules out the depth-disabled variant for these two draws. The trace does not reveal the depth at hair pixels at draw time. Next isolate the depth/coverage at the marked hair edge immediately before the glass draws and the colour change across them.

B8 follow-up on frame 11728: draw 9012 (fullscreen triangle, pixel 4dd4a3d69c1bd8ca, ALWAYS with depth writes) reads R32_FLOAT target 275 and writes depth 276 used by the two glass draws. Both final dumps contain the window with Lucia cut out and a stippled hair outline. In the half-size PNG crop x=207..240, y=74..167, thresholding red at 128 with opposite polarity yields identical masks on all 3196 pixels (1562 on the pane side). This is agreement of normalized end-of-frame masks, not raw depth equality or a per-draw snapshot. The source already contains the jagged coverage; a simple failure to copy the silhouette is unlikely here. This crop covers the outer hairline; the rectangular patches inside the temple still need a close-up capture. Use the existing live trigger with glass enabled at the annotated side-on angle.

B8 side view, run 2026-11-27_22-50-13 frame 4315. Glass enabled; op 8829 uses EQUAL on depth prepared by op 8076. At the captured distance the temple and ear project against the wall/frame, while the rear hair and ponytail overlap the pane. The colour dump has fine stippling, but the rectangular temple patches from the close-up cannot be identified here. For a matching view place the pane edge across the temple just above the ear, then move close enough to distinguish the patches; the existing process can capture again.

B8 frame 4800 in the same run: the left pane edge now crosses the hair above and behind the ear. The presented image shows a straight transition there between the darker stranded hair and a lighter, more uniform patch. Fine stippling is visible in colour target 18. The ops file contains no occurrence of c720c39d47924869; this capture cannot attribute the boundary to a draw using that shader. Use frame 4800 as the visual reference alongside the user close-up.

B8 offline comparison: in frame 4800 the straight boundary through the head aligns with the left pane edge in depth target 36. The pane-shaped region interrupts both head and torso. Dispatch 2361 (53bf43a0abccda0e) reads 36 at 1280x720 and writes target 122 at 1920x1080, which shows the same silhouette cut. In glass-skip frame 3220 the corresponding input to that same dispatch (target 94) also cuts across the silhouette. Skipping c720c39d47924869 therefore does not remove the depth boundary in these final dumps. This is a separate resource path from the EQUAL-test buffer inspected in frame 11728. DLSS reports an f19 input, but its address at evaluation is not established by the format. Next identify the depth resource actually tagged for DLSS on capture and whether the pane cut exists at evaluation time, before considering a depth substitution.

Diagnostics now log the title resource addresses of colour, depth, motion and output for a recorded DLSS evaluation in the selected frame ops. Diagnostic build and asset policy passed. To match addresses to frame-local targets, use the trigger and target dumps with DLSS enabled. This records identities; target PNGs still show end-of-frame contents.

### B1: The phone's screen

- **Measured**: run 31 frame 2434: target `0x2ae9578bc10`, **736x1280 format 29**, holds the app ("ryde me /
  DRIVER ACCOUNT SUSPENDED") exactly as in a PS5 video. Two draws write it (pixel `3bfe730f7e24ee1a`) from
  three R8 planes with the constants 1.402 and -0.714: a YUV video (Bink) made colour. **No operation of the
  frame reads it** by handle, and no copy or alias copy of the frame names it (7 copies, 70 alias copies). Runs
  32 and 33 (`VICTORY_TARGET_WATCH=736x1280`): the target is made (at `0x66f800000`, `0x53fc00000`; 3,932,160
  bytes, flags `0xc00001`) and **no placed view and no title texture starts in its memory**. The user saw the app
  on the screen for a few frames, then black.
- **Built**: the watch now reports anything that **overlaps** the target (a larger texture that starts before
  it and holds it would have been missed).
- **Next (run 35)**: `VICTORY_TARGET_WATCH=736x1280`, watch to the phone. If a texture or view overlaps: it is
  filled from title memory, which nothing writes; give it the target's texels (as `alias_of` does for views at
  the same address, but by offset). If nothing overlaps: the screen gets the picture another way (a copy in
  another frame, a texture picked by index that our ops record shows as `buffer None`): dump the frame after the
  close-up too and follow `buffer None` reads of the phone's draw.

### B2: Faces of coloured blocks

- **Seen**: the waitress's face as coloured blocks (run 31 frame 2450; runs 21 and earlier "a face of coloured
  blocks").
- **The sley fork measured**: `VICTORY_TEXTURE_NO_WAIT=0` → "no more pixelated, noisy skin on characters". The
  switch is in our launcher's base set as `1` (`scripts\play-logged.ps1`): a texture refresh that finds the
  runtime remapping reads through the kernel without waiting and may leave a texture stale for a frame
  (`texture.rs` `no_wait`).
- **Run**: `-More @{VICTORY_TEXTURE_NO_WAIT='0'}`, picture only (with B1 in run 35). If the faces are whole: a
  timing check (the wait it adds while loading), then the default.

### B3: The window's reflection layer

- **Seen**: since run 30 the window is frosted glass, but in the cutscene it shows too much of the room around
  Lucia; on a PS5 mostly Lucia. **Guess**: the glass also adds a reflection the title traces with rays; the
  structure builder is off, so that layer is missing.
- **Where**: foxhound's reflection stand-in, commit `2db59d4` and the five after it (`f89b79d`, `d226814`,
  `bda6e59`, `9b91d27`, `9f6fb77`): after each `CS_RayMiss` (`06bb6e728c7c99bf`, also in our runs) a pass writes
  an estimate of the reflected light into the rays' image; the alpha layer (glass) only with
  a switch of its own for the alpha layer. Conflicts in `ambient.rs` and `draw.rs`: a hand port.
- **Done when**: the cutscene window close to the video, no dark patches on water.

### B4: Wave64 programs, and the mouth

- **Run 43 (the volumetric light widened, B7)**: `5dc3b25986622949` and `6f225b641c5b0708` get their pipelines; they
  are the volumetric light's two tiled programs, refused by the driver in the approximate form. **Four are left**:
  `02384a60fda6f2d0`, `369cbe906ea72764`, `6b82bc7d22016cb5`, `926c46bab3b86bd6`.
- **Translator 6 (after run 43)**: three of the four get a pipeline on this card (`victory translate --pipelines`;
  not yet run in the game). `926c46ba` (`CS_TransmissionVolumetricsSubmerged`, the underwater light) and `369cbe90`
  (the particles' `CS_Visibility`) are groups of 64 and widened like the tiled two (digest list). `02384a60`
  (`CS_DefragHeap_ComputeRelocations`, groups of 128, two console waves) takes readmet3xt-lab's `4f49709` and `89cfae2`
  from trustno1-coder: the two host waves of each console wave meet on their own through an LDS counter, and only
  where LDS order counts (8 branches wave-wide; 11.9 ms of card time a frame before `89cfae2` on their RTX, to
  watch). **Left**: `6b82bc7d` (`vfx_triangleClip:CS_CollectTriangles_Meshlets`, groups of 1024): its own LDS is the
  host's whole 32 KiB, no room for the meetings' counters; it would need them in a buffer instead.
- **Measured (every run)**: six compute pipelines refused (`E_INVALIDARG`): `02384a60fda6f2d0`
  (`CS_DefragHeap_ComputeRelocations`), `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`,
  `6f225b641c5b0708`, `926c46bab3b86bd6`; three do not translate ("a lane mask exchanged where not every lane
  runs"): `17af85f170e66f30`, `477b52e73ddeb6f2`, `8b437ab61d8008fe`. Kelvaroq: the refused ones need waves of
  64 on this card.
- **Candidates**: trustno1-coder `854f57f` (console lanes in groups of several host waves take their threads
  from a group counter; port of Vice-Tay `c125c0c`, fxceless #1243; conflicts in `lower.rs`) with its test
  `2dc3df1`; DoubleGhosty/cool_fox `3c1f8bd` (six one-wave computes lowered to wave 32), `c36f9f4`/`ca7e21a`
  (the face relocation compute), `72944b1` (the defrag program), `0da18ad` (wave32 cascade); Kelvaroq `0052`
  (paired waves). The sley README: two of the refused are the water's tiled volumetrics (`5dc3b259`,
  `6f225b64`), which draw flickering squares in their approximate form; it skips them.
- **Approach**: `victory translate C:\Games\CTA6-CL\shaders.rpf --pipelines --list` with
  `VICTORY_D3D12_DEBUG=1` for the refusal's reason; then one port at a time with a test; rule 8.
- **M1, the mouth**: facial animation is likely a compute pass; check after each port whether the mouth moves
  (the face relocation compute is a strong candidate).

### B5: Sharp loading screens

- **Cause**: `VICTORY_TEXTURE_MAX=512` caps every placed 2D texture, the loading art too (`resource.rs`
  `over_cap`). **Approach**: no cap for textures with one level (count them first), or no cap while frames draw
  fewer than 500 draws. **Done when**: sharp loading screens, timing and card memory unchanged.

### B6: Light in shade

- The title lights shaded areas with rays; a constant stand-in takes their place (`VICTORY_AMBIENT=0.8`). The
  sley fork prefers `constant:1.2` ("shaded sides less black"), and a switch that reads the setting from a file to tune it while
  running (its `376bdfa`, not ported). Picture only; the user's taste.

### C1: RAM, the window grid

- **Measured** (run 30): windows 3,248 MiB over 3,092 MiB of title memory; 540 windows (2,160 MiB) were asked at
  least once without a known length, and the code gives those the 4 MiB cell regardless
  (`shadow.rs` around the window grid); 2,164 MiB ever copied.
- **Run**: `VICTORY_WINDOW_KB=1024` against the 4096 default, then 1024 with `VICTORY_WINDOW_TAILS=1`; measure
  private bytes, working set, window count, unique cover, bytes copied again and p95. Not one change with
  another.

### C2: VRAM, textures whose title memory is gone

- **Measured** (run 30): the census estimates 219 MiB of host copies of placed textures whose title memory is
  unmapped and no slot shows (one in sixteen sampled, `resource.rs`). **Approach**: free them after their last
  fence, excluding live aliases and pending GPU writes; measure DXGI use and re-creations when returning to the
  place.

### C3: Dynamic slots in long sessions

- The sley fork: "after 10-20 minutes some draws are dropped (no free dynamic descriptor slots)" on a heap capped
  at 1,000,000. Ours: 0 refused in runs 20 and 27 (short). The fix for split submissions (`c9f654e`) is ported;
  check a 20-minute run's "dynamic slots: ... refused" lines before doing more (`VICTORY_DYNAMIC_SLOTS` on a
  capped heap is trustno1's `a9632bc`, not ported).

### C4: Textures late after loading

- **Measured** (run 18, the true numbers): textures that wait for the game's streaming show after 3.3 s with
  `VICTORY_TEXTURE_LOOK_MS=500` (memory away 0.6 s, our upload 14 ms). What is left is the game's streaming:
  whether reads wait on the layer's DirectStorage workers (`crates/victory-hle/src/modules/dstorage.rs`, zlib and
  BCPack) or on the disk. Measure requests per codec, queue p95, and when the title needs the data, before
  changing anything.
- **Loading before the cutscene (the user, 2026-11-27: "load everything first, a longer loading time is fine")**:
  - **Holding the title at its first world frame does not work** (read): our texture uploads run inside the
    frames (`draw.rs` `heap_textures` per submission), so a hold in present stops them too; and run 22 showed the
    cutscene runs on its own clock while the title stalls (its shots came at earlier frame numbers), so a hold
    would skip the cutscene's start rather than delay it. Not built.
  - **Pipelines**: the launcher now runs `victory warm --used` before every start (`-NoWarm` skips it): what
    earlier runs used is made before the title starts (run 34 spent 11 minutes making 750 while running).
  - **Textures**: `VICTORY_TEXTURE_STORE` (`texstore.rs`, upstream, never run here) keeps the larger levels of
    textures uploaded whole, on disk, keyed by their smaller levels' bytes; when a texture is first viewed again,
    in this run or a later one, its host copy is made whole at once instead of waiting for the title's streaming.
    Its memory was a fixed 4 GiB; now `VICTORY_TEXTURE_STORE_KEPT_MB` (the launcher's `-TextureStore` sets
    512 MB and the folder `%LOCALAPPDATA%\victory\texstore`). The first run fills it; the second shows the gain.
    Files are never trimmed: watch the folder's size. Only textures under the `VICTORY_TEXTURE_MAX` cap use it.
  - **Room on the card** while the cutscene loads: with DLSS in place of AMD's FSR the 450 MB is not taken
    (runs 35 and 36 let thousands of textures go a minute with it).

### D1 to D3, K6, K2: Tools and defaults

- **D1 the protocol** (rule 5): a fixed baseline (warm cache, the profile, the same place), three runs a side.
- **D2 `compare-runs.ps1`**: memory medians filtered by the world phase, not only the time window; a p95 of
  single presents rather than interval means.
- **D3 the traffic counter**: book read-backs per worker and merge once per report, or switch it off for a
  control run, to know its own cost.
- **K6**: the profile's settings as defaults for cards up to 8 GB, so no switches are needed.
- **K2**: `victory replay` resets the driver on this card; parked (A3 replaces its use for timing).

---

## 4. The runs

Local times (UTC+1), the folder names under `out\runs\`. "World" is the median ms a frame over frame lines with
500 draws or more and nothing being made, standing still unless said.

| Run | Folder | What changed | World | Learned |
|---|---|---|---|---|
| 3 | `2026-11-26_21-07-44` | `victory warm --used` beforehand | **249 ms** | the baseline |
| 4 | `2026-11-26_21-54-34` | `VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5` | 211 ms | waits for residency and mapping were the cost |
| 5, 6 | `22-12-08`, `22-26-51` | pagefile 32-48 GB; a frame capture | 166 to 191 ms | capture `C:\victory-capture\capture-1` |
| 7 | `2026-11-26_22-33-26` | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` | 165 ms | no passes without room |
| 8 | `2026-11-26_22-41-09` | `VICTORY_CARD_BUFFERS_MIN_MB=1` | **100 ms** | the card read title buffers over PCIe |
| 9 | `2026-11-26_22-50-53` | `VICTORY_LEVELS_ON_DEMAND=1` | 2-3 fps | worse |
| 10 | `2026-11-26_22-56-57` | `VICTORY_TEXTURE_ROOM_PERCENT=80` | 100 ms | rooms black |
| 11 to 11e | `23-03-27` and four more | `VICTORY_TEXTURE_MAX=512` | **97 ms**; 94-112 ms over five runs | the spread |
| 12, 13 | `2026-11-27_01-27-42`, `01-42-37` | after the upstream merge | 126, then 101.6 ms | the merge costs nothing |
| 15 | `2026-11-27_02-08-12` | `VICTORY_TEXTURE_LOOK_MS=500` | 96.9 ms | first try |
| 16 | `2026-11-27_02-15-03` | `VICTORY_SUBMIT_FRAMES=2` | 99.9 ms | no gain |
| 18 | `2026-11-27_02-36-53` | the fixed texture-lateness measure | - | waiting textures 4.0 s, our upload 14 ms |
| 02-44 | `2026-11-27_02-44-04` | `VICTORY_TEXTURE_LOOK_MS=500` again | 101.2 ms | p95 334 to 122 over a whole run; into the profile |
| 20 | `2026-11-27_10-08-15` | `VICTORY_PLACED_ORDER=1` | 95.5 ms | fill wait halved, more glitches; off |
| 21 to 27 | `10-17-43` to `10-46-15` | captures, target dumps, pipeline skips (V1) | not timed | the window's black layer is `c720c39d47924869`'s |
| 28 | `2026-11-27_11-25-45` | four trustno1 patches | 97.3 ms | submit thread 94 to 81 ms; kept |
| 29 | `2026-11-27_11-34-23` | `VICTORY_CARD_BUFFERS_MB=1300`, `VICTORY_CARD_WINDOWS_MB=650` | 91.7 ms | within the spread; textures let go; off |
| 30 | `2026-11-27_11-51-33` | translator fix for `2da4beb386509b77` | **94.5 ms** | the window is frosted glass |
| 31 | `2026-11-27_12-14-35` | target dumps at the phone (`12-11-13` ended when the window lost focus) | not timed | the app is drawn into a 736x1280 target nothing reads |
| 32, 33 | `2026-11-27_12-24-11`, `12-29-00` | `VICTORY_TARGET_WATCH=736x1280` | not timed | no view or texture starts in the target's memory |
| 34 | `2026-11-27_15-52-39` | the host FidelityFX upscaler (FSR 3.1.6), translator 4 | **84.5 ms**, p95 92 (one run) | submit thread 86 to 57 ms, the 21 MB buffer gone; the picture soft with artefacts: not kept (A1) |
| 35 | `2026-11-27_16-28-00` | 34 with `VICTORY_FFX_SHARPNESS=0.5`, pipelines warmed | 89.2 ms, p95 98 | sharper; jitter and vectors right; artefacts stay; cutscene loads late (A1) |
| 36 | `2026-11-27_16-37-41` | 35 without the heat-haze pass `731a39171b568298` | 81.1 ms (75 s) | Lucia somewhat better, still poor; 4,387 textures let go a minute (A1) |
| 37 | `2026-11-27_19-40-43` | DLSS (`-Dlss`), translator 4 | not timed (116.6 ms over the cutscene) | every upscaling by DLSS; hair much better; blocky light on the hair's edge (B7) |
| 38 | `2026-11-27_19-56-43` | DLSS (`-Dlss`), timed | **88.5 ms**, p95 93.4 (19:59:33 to 20:01:33) | the submit thread waits 0 ms for the card; no textures let go; VRAM 7.4 GB (7.2); first of three-and-three (A5) |
| 39 | `2026-11-27_20-11-48` | DLSS with the present hook | **86.6 ms**, p95 98.3 | Streamline sees each present; second DLSS run (A5) |
| 40 | `2026-11-27_20-21-18` | baseline (no DLSS) | 94.3 ms, p95 102.9 | second baseline |
| 41 | `2026-11-27_20-31-02` | DLSS | **78.0 ms**, p95 85.0 | third DLSS run |
| 42 | `2026-11-27_20-40-21` | baseline | 93.0 ms, p95 98.6 | third baseline: DLSS 86.6 against 94.3 ms median; into the profile (A5) |
| 43 | `2026-11-27_21-13-58` | the trustno1 merge (volumetrics widened, raw view clamp, slot heaps, probe filter), translator 5 | 74.6 ms, p95 81.1 (4,040 draws) | the squares on skin and hair gone (B7); haze while loading; the glass over Lucia (B8) |
| 44 | `2026-11-27_21-57-03` | translator 6: three more compute pipelines (B4), only `6b82bc7d` refused | 85.6 ms, p95 90.4 (4,466 draws; 22:01:31 to 22:03:31); later samples 78.6 and 83.6 | the picture unchanged (the user); textures felt quicker: shown after waiting 4.0 s (5.7), memory-away waits 184 ms (765). The card's time per sample jumped 9 to 35 ms: whether `02384a60` costs time needs alternating runs |

---

## 5. Other forks and studies

Cloned beside this repository (read only, never built or run): `C:\Users\milan\Documents\kelvaroq`,
`...\trustno1`, `...\sley`. All share commit `0a43566` (the 7900 XTX fork, 2026-11-25) with this one, except
Kelvaroq (patches on fxceless). Most of what they did before 2026-11-26 is already here under other ids: match
by commit subject, not `git cherry`.

| Source | What it is | Taken | Worth taking next |
|---|---|---|---|
| **trustno1-coder/VIctory-NVIDIA** | many forks merged, on foxhound's base since 2026-11-26; RTX 5070 12 GB, 26-30 fps at 1440p with DLSS | runs 28 (four patches), 30 (codec_d's translator fix), DLSS (A5, foxhound's); the merge of 2026-11-27 evening (`0cef07e`): the volumetric light widened (`eeb17cc`, B7), raw views clamped to their buffer (`aec85ef`, `VICTORY_RAW_VIEW_CLAMP`, on), dynamic slots given back only to their own heap (`47747d6`), the violet probe garbage dropped (`826ba15`), fullscreen, English input method and mouse capture (`4a0c8ea`, `06afe63`: `VICTORY_FULLSCREEN`, `VICTORY_IME_ENGLISH`, `VICTORY_MOUSE_CAPTURE`, off by default) | foxhound's submit-thread and texture-queue work (`a7b8667`, `19720fe`, `2ad55e6`, `abf1020`, `4cee21f`: about 1 ms each, hand ports into a changed `host.rs`, after A4 has measured where the 51 ms go), the reflection stand-in (B3), `854f57f` (B4), FSR 3 frame generation (`29d8dbf`, 950 lines; poor at 12 fps), the F1 menu. Not taken: DLSS frame generation and Smooth Motion (RTX 40 and later), the MFG Unlocker (a third party's binary), its shader preload (our launcher's `warm` does it), the water switch (those programs are refused here) |
| **Spaghetih/victory-sley-fork** | DoubleGhosty's cool_fox base, RTX 4070 Ti 12 GB, 17-24 fps Series S | the host FFX upscaler idea (A1), nine fixes (section 1) | `VICTORY_TEXTURE_NO_WAIT=0` (B2), wave32 ports (B4), `67028e2` readback reuse (unmeasured), the ambient setting read from a file (`376bdfa`) |
| **Kelvaroq** | 65 patches on fxceless, RTX 5080 | ideas only | `0038`-`0040` direct constants (A4), `0052` paired waves (B4), `0054` texture eviction (C2) |
| **Belobug** (upstream) | the base of this fork | merged at `aaf0f31` | sync again when it moves |
| **The Codex studies** | four reports in Dutch on this repo and its runs | the measurements behind A2, A3, C1, C2, rule 5 | their per-run tables (the performance study's appendix) |

sley's own measurements worth knowing: `VICTORY_CARD_BUFFERS_MIN_KB=64` with `VICTORY_CARD_BUFFERS_MB=2048` took
its 12 GB card from 14 to 20 fps (CPU compares 180 MB a frame); on our 8 GB card the same direction cost textures
(run 29). Port 1 and port 5, `VICTORY_WINDOWS_BAR_MB` and the touched list of card copies gave it nothing.

---

## 6. Reference

### How to read a run

`out\runs\<time>\` holds `victory.log`, `stats.csv`, `settings.txt`, `summary.txt`, `world.txt` and `frames\`.

```powershell
scripts\compare-runs.ps1 out\runs\<run a> out\runs\<run b> -From1 <hh:mm:ss> -To1 <hh:mm:ss> -From2 <hh:mm:ss> -To2 <hh:mm:ss>
```

| What | Recognised by |
|---|---|
| Frame | `<fps> fps, <ms> ms/frame (<prep> preparing ...; <gpu> on the GPU; <back> copying back ...), <n> draws/frame, dropped ...` |
| Card | `the card's clock per frame: ... (the card about <p>% busy ...) ... the submitting thread stood waiting for the card <ms> ms` |
| Submit thread | `submissions prepared by a thread of ours ... that thread worked <ms> ms; threads of the title waited ... at presents` |
| Traffic | `bytes of host copies over the bus per frame` (the busiest copies, by address and length) |
| Whole copies | `copied whole (memory not watched)` |
| Fill wait | `waited for flights, per frame: ... a fill of upload memory +0xf0 (last at 0x992738280)` |
| Textures late | `textures shown, since the start (crate::texlate)` |
| Memory | `video memory as the system counts it` (budget), `copystat: memory: ...` |
| FidelityFX | `FidelityFX: selected PC upscaler` (A1) |
| The phone | `watched target made`, `a placed view in a watched target's memory`, `a title texture in a watched target's memory` (B1) |

### What stays missing from the picture

| What | Count | WP |
|---|---|---|
| Compute programs that do not translate | 3 | B4 |
| Compute pipelines the driver refuses | 1 (6 before run 43; translator 6, offline) | B4 |
| Pipelines through device methods `0x1c8` and `0x218` | thousands of calls | not planned (large; on every card) |
| The ray-tracing structure builder (off) | 260 to 3,600 draws a frame | intended; B3 and B6 stand in |
