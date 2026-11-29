# VIctory on an NVIDIA RTX 3070

A fork of [VIctory](https://github.com/Marvisak/VIctory), a compatibility layer
that runs an Xbox Series title natively on Windows from files the user supplies.
This fork takes the RX 7900 XTX fork (VIctory-7900XTX, with beloooo's RX 9070 XT
fixes, on-screen panel and FSR 4 port on top) to an **NVIDIA card with 8 GB of
memory on a PC with 32 GB of RAM**.

**This repository contains no game files, code or assets.** You need your own
copy of the game. It is not affiliated with or endorsed by the game's developer
or publisher.

## The goal

To play well on an RTX 3070 (8 GB) with 32 GB of RAM, in this order:

1. **RAM down to 16 GB**, so the PC is not full during a run.
2. **Room left on the card**, so a browser or a recorder does not push textures
   off it.
3. **The picture as close to the console's as possible**: the title's own
   ray-traced light, its reflections and its textures as sharp as on the Xbox.
4. **The frame rate**: a stable 30 fps.

The work packages, what was measured, the tests for the next runs and how a run
is done are in **[docs/PLAN-NVIDIA.md](docs/PLAN-NVIDIA.md)**; the short version
for whoever picks this up is **[docs/HANDOVER.md](docs/HANDOVER.md)**.

## Where it stands (2026-11-29)

Tested on one machine: Windows 11, Ryzen 7 5800X (8 cores), 32 GB RAM with a
32-48 GB page file, GeForce RTX 3070 8 GB (driver 621.40), 1080p, Series S
profile, ray tracing off, renderer patches 1, 2, 5, 6 and 7 on. Standing still
at the first place after the opening:

| Run | What changed | Frame time |
|---|---|---|
| 2 | first run into the world | black, 0.6-3.5 fps while some 1,300 pipelines were made |
| 3 | pipelines made ahead (`victory warm --used`) | 249 ms (4.0 fps), p95 297 ms |
| 4 | small shared buffers from a pool (`VICTORY_SHARED_POOL=1`) | **211 ms (4.7 fps), p95 237 ms** |
| 5-6 | after a restart with a larger page file | 170 ms (5.9 fps), p95 181 ms |
| 7 | 1.9 GB instead of 3 GB kept for render targets (`VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`) | 165 ms; textures no longer wait for room |
| 8 | title buffers in the card's memory from 1 MiB up (`VICTORY_CARD_BUFFERS_MIN_MB=1`) | 100 ms (10 fps), p95 102 ms |
| 11 | textures at most 512 on a side from the start (`VICTORY_TEXTURE_MAX=512`) | **97 ms (10.3 fps), p95 104 ms**; textures load, none let go |
| 11b-11e | the same settings again | 94-112 ms: the spread between runs with nothing changed |
| 13 | after merging 49 upstream commits | 101.6 ms, p95 126 ms: the merge costs nothing measurable |
| 02-44 | texture slots waiting for their memory looked at at least every 0.5 s (`VICTORY_TEXTURE_LOOK_MS=500`) | world 103.7 ms, **p95 125 ms** (334 ms before); such textures arrive after 3.3 s instead of 4.0 s |
| 28 | four patches from [trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) (helper threads at the submit thread's priority, fewer wake-ups, BC7 rotation, card copies from a list) | 97.3 ms, p95 105 ms; the submit thread works 81 ms a frame instead of 94 |
| 30 | the translator fix that lets `CS_AlphTransmissionPrefilterMip` translate | 94.5 ms; **the window in the opening shows frosted glass** instead of black |
| 38-42 | **DLSS** in place of the title's console FidelityFX upscaler (NVIDIA Streamline, ported from foxhound; on in the NVIDIA profile when the files are there) | **86.6 ms** median over three runs against 94.3 over three without (best 78.0 ms, 12.8 fps); no textures let go; cleaner hair |
| 43 | the merge of trustno1-coder's `0cef07e` (volumetric light widened, raw views clamped, slot heaps apart, probe filter), translator 5 | 74.6 ms (one run); **the squares on skin and hair are gone** |
| 44 | translator 6: three of the four compute pipelines the driver refused are made | 85.6 ms (one run, more draws a frame) |
| 45 | the RAM leak of long sessions fixed (shapes of placed views) | not a timing run (81.8 ms with heap profiling on); private memory now grows 1.6-2.1 MB a minute standing still, was 20-40 |
| 57 | constants behind a copy at its place filled on the card at their place, and submissions cut behind the copy's list (`VICTORY_PLACED_ORDER=1`, in the NVIDIA profile) | 85.3 ms, p95 93 (105): the submitting thread works 45 ms a frame instead of 69 and no longer waits for flights; the card (99 % busy) now sets the frame |
| 60b-64 | the decal heap's defragmentation (`CS_DefragHeap_ComputeRelocations`, one wave64 dispatch of 8.5 ms on the card) left out (`VICTORY_SKIP_PIPELINES=02384a60fda6f2d0`, in the NVIDIA profile) | **79.4 ms** median against 85.1, three runs a side, alternating; decals as before |
| 66 | the card no longer kept awake between submissions (`VICTORY_CARD_AWAKE` off, as trustno1-coder did) | 76.5 ms off against 78.2 on, 20 of 29 phases faster off (one run, by turns) |
| 67 | **RAM**: preludes shared from a pool, command allocators taken anew every 30 s (after skornuta/victory-memory-stack), the window grid 1 MiB, shorter rests for shared pieces, lighter device-removed data (all in the NVIDIA profile) | 75.6 ms; **private memory 24.0 to 21.6 GB, the working set 22.9 to 20.6 GB, the PC's free memory 3.9 to 6.2 GB** |

For comparison, the same fork runs at about 45 ms (22 fps) on an i9-12900K with
an RX 7900 XTX and 64 GB.

Reports from other GPUs, as collected upstream (Belobug/VIctory-Belobug-AMD):

| GPU and build | What the contributor observed |
|---|---|
| Radeon RX 9060 XT (16 GB), `cd8dfc0` with local changes | In the same Series X interior at 1080p, 19.8 fps with ray tracing off and 15.6 fps with it on; indirect lighting showed white patches and dark smears. [Run settings and results](https://github.com/Belobug/VIctory-Belobug-AMD/issues/313) |
| GeForce RTX 3090 (24 GB), `a-publier@cd8dfc0` | The prison rendered; two warm Series S runs averaged 545 and 532 ms per frame, with 10.0 and 10.2 GB of VRAM. [Run settings and results](https://github.com/Belobug/VIctory-Belobug-AMD/issues/333) |
| Intel Arc B580 (12 GB), revision unreported | Startup and the first menus worked; further menus slowed to about 0.7 fps before a D3D12 device removal. [Crash report](https://github.com/Belobug/VIctory-Belobug-AMD/issues/98) |

The biggest single step was run 8: on cards up to 12 GB the layer put a title
buffer in the card's memory only from 16 MiB up, so the card read most of them
from the PC's memory over PCIe; its own time per frame went from 110 to 56 ms.
That put the card's 8 GB over its budget; capping textures at 512 on a side
from the start (run 11) keeps them on the card at a softer picture.
Tried and worse here: `VICTORY_LEVELS_ON_DEMAND=1` (the card went far over its
budget, 2-3 fps) and `VICTORY_TEXTURE_ROOM_PERCENT=80` (rooms and characters
went black).

What was found on this card, and what is done about it:

| Found | State |
|---|---|
| About a thousand small shared buffers a second, each made resident and then waited for until mapped (under one lock for every thread): 250 ms + 139 ms of waits per second | **fixed** behind `VICTORY_SHARED_POOL=1` (blocks made once; 297 µs to 9.6 µs a buffer) |
| Title buffers under 16 MiB stayed in the PC's memory, read by the card over PCIe | **fixed** for this PC with `VICTORY_CARD_BUFFERS_MIN_MB=1` (in the NVIDIA profile): 165 to 100 ms |
| 3 GB was kept for render targets that use about 1.5 GB | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` in the NVIDIA profile |
| The card's 8 GB is full again with the buffers on it: textures are let go and made again | `VICTORY_TEXTURE_MAX=512` in the NVIDIA profile (the layer lowered its cap only near a full card); the price is a softer picture ([plan](docs/PLAN-NVIDIA.md), B12) |
| Texture slots waiting for the title's streaming were looked at again only every 16-26 s at 10 fps (the back-off was counted in heap passes, not frames) | `VICTORY_TEXTURE_LOOK_MS=500` in the NVIDIA profile: their arrival noticed after 0.2 s instead of 1.3 s |
| Pipelines known to be slow got a quarter of the workers | `VICTORY_PIPELINE_SLOW_WORKERS=<n>` |
| The driver compiles each pipeline once: 1,291 take over a second (median 1.7 s, the longest 30 s, some 50 minutes of worker time the first time), about 8 ms each from its cache afterwards. The cache (`%LOCALAPPDATA%\NVIDIA\DXCache`) holds 3.29 GB here, and forum reports say it stops near 4 GB unless the control panel's "Shader Cache Size" is raised | `victory warm --used` before each run; set "Shader Cache Size" to 10 GB or Unlimited (plan E1) |
| Translating the title's programs is not a limit: all 26,084 of `shaders.rpf` in about 110 s, every one but 195 unused geometry shaders; the clean-up passes cut the host instructions by 42 % | the plan's translation track (section 2.5, E) |
| The title creates many pipelines with the same shaders and state | one host pipeline is shared while it lives (`VICTORY_PIPELINE_SHARE`, on; not measured yet) |
| NVIDIA caps shader-visible view heaps at 1,000,000: no raw twins, so renderer patch 5 (`VICTORY_PORT_CBV`) does nothing here | open |
| Waves of 32 lanes only: console programs written for 64 lanes run as two host waves. Three compute programs do not translate: all three are the title's own FidelityFX upscaler (`amd_fidelityfx_upscaler_xbox.dll`), a branch on a lane mask in a group of 64, so they matter only without DLSS | open (plan B4) |
| 7 compute pipelines refused by the driver (`E_INVALIDARG`) | one fixed (run 30: a translator fault, after codec_d's `545f890`), more by the trustno1 merge and translator 6 (run 44); 1 open: `6b82bc7d`, the effect `vfx_triangleClip:CS_CollectTriangles_Meshlets`, whose shared memory is the host's whole 32 KiB (plan B17) |
| The title's ray-tracing structure builder (52 programs of `XboxBvhBuilder.dll`) is off: every ray misses, and a stand-in lights rooms (`VICTORY_AMBIENT`) | the launcher's `-RayTracing` turns it on: rooms take the title's own light (runs 48, 49) at 7 fps, with 3 GB more RAM; since 2026-11-29 the structures' sizes are answered at the builder's call and the node test follows the GPU vendor's own emulation: runs 69 and 70, 101 ms a frame standing still (run 48: 136), the sizes right standing still, but in the loading copies still land on each other and the card is full (plan B10) |
| Pipelines the title asks for through device method `0x1c8` (16,384 calls or more a run) are not made | open; method `0x218` was read as a lookup with a fallback (after kelvaroq), `0x1c8` may be the same (plan B9) |
| The submitting thread, the frame's critical path, waits 40-80 ms a frame for one 240-byte fill of constants that a flight's shader may write (`0x992738280`, every run; still 36 ms in run 45) | **fixed** (run 57): such fills in the copy's own list are read on the card at their place, and a submission is cut behind the copy's list for those in a later one (`VICTORY_PLACED_ORDER=1`, in the NVIDIA profile); no waits for flights left ([plan](docs/PLAN-NVIDIA.md), A4) |
| The card is 99 % busy and sets the frame; one wave64 dispatch, the decal heap's defragmentation, took 8.5 ms of it | left out in the NVIDIA profile (runs 60b-64: 85.1 to 79.4 ms); on top now the trees' culling (4.5 ms, translated exactly), then the light and screen probes (plan A3) |
| Five private blocks of exactly 1 GiB (4.1 GB in memory) that are neither the title's nor the layer's heap | they appear with the title's loading (three in the loading screen, five in the world, run 67) and grow with its streaming; not the driver's compiler (none compiled in run 67); `VICTORY_BIG_ALLOCS=1` (diagnostics) names who reserves them, not run yet (plan C6, T26) |
| RAM grew 20-40 MB a minute standing still: every new value of the filler words in a placed view's description was a shape kept for the run (~920 MB in three hours) | **fixed** (run 45: 1.6-2.1 MB a minute); `VICTORY_PLACED_FILLER=1` undoes it |
| 9.4 GB of write-combined memory committed (2.9 GB in RAM) in blocks of 64 and 32 MB that none of the layer's own buffers explain: most likely the command allocators, each of which keeps the room of the biggest list it ever recorded (an allocator's `Reset` gives nothing back); 2,046 host lists were alive at the end of run 45, each with a prelude of its own | preludes shared from a pool (`VICTORY_PRELUDE_POOL=1`) and allocators taken anew every 30 s (`VICTORY_ALLOCATOR_TRIM=1`), both after skornuta/victory-memory-stack and in the NVIDIA profile (run 67: 8.8 to 8.3 GB committed, 2.8 to 2.3 in RAM); idle lists let go after 10 s (on) |
| The shared buffers' pool holds 1.47 GB for 611 MB of buffers: each takes at least 64 KiB, some 4,000 are cut a second, and a piece given back rests 2.5 s | `VICTORY_SHARED_REST_MS=1000` in the NVIDIA profile (run 67) |
| Host copies of title memory on a 4 MiB grid (3.1 GB, 2 GB of them for asks without a length) | a 1 MiB grid with tails cut at the ask (`VICTORY_WINDOW_KB=1024`, `VICTORY_WINDOW_TAILS=1`, in the NVIDIA profile; run 67: 3.1 to 2.6 GB, though finer copies overlap) |
| A window and a phone in the opening were black | **the window and the phone's body fixed** (run 30): the program that blurs the scene for glass, `CS_AlphTransmissionPrefilterMip`, never had a pipeline. The phone's screen is still black: its app is drawn into a 736x1280 target (run 31), but the screen reads it some other way (plan B1) |
| More card room for title buffers and windows (`VICTORY_CARD_BUFFERS_MB=1300`, `VICTORY_CARD_WINDOWS_MB=650`) | measured, no gain on 8 GB (run 29) and textures let go |
| Letting the title run two frames ahead at present (`VICTORY_SUBMIT_FRAMES=2`) | measured, no gain: the title's wait at present went to 0 ms, the frame stayed the same |

What is known to be wrong here:

- **Light and reflections**: without the title's ray tracing, rooms, lamp-lit
  places and the shade side of faces are lit by a stand-in, not by the title's
  own light; reflections are likely far too bright and blue where rays miss
  (trustno1-coder measured this in their capture; plan B10 and B11).
- **Textures** are softer than on the console (cut to 512 on a side for the
  8 GB card) and loading screens are blurry. After loading, a texture whose
  memory the title has not streamed in yet is shown after about 3 s on average,
  and the opening cutscene runs at 1-5 fps while it loads.
- Where Lucia stands in front of the window, its glass is drawn over her hair:
  grainy hair and a straight edge along the pane (plan B8). The phone's screen
  is black (B1). Faces of coloured blocks were seen once in the cutscene (B2).
  Lucia's mouth does not move in cutscenes; the cause is not known.
- **Memory**: the world takes about 21.6 GB of private memory (20.6 GB in RAM)
  and leaves some 6 GB of a 32 GB PC free (run 67; 24.5 GB and under 2 GB free
  in run 45); the goal is 16 GB. With the default 10 GB
  page file a 32 GB PC ran out of commit; set the page file to 32-48 GB. The
  card's 8 GB is 92 % used, so another program that takes video memory pushes
  textures off it; the launcher keeps 512 MB free for that
  (`VICTORY_VRAM_HEADROOM_MB`, not measured yet).
- Replaying a captured frame (`victory replay`) hung the card on this PC
  (`DXGI_ERROR_DEVICE_HUNG`, three driver resets); not yet known why.
- Recording a frame for replay in the world stops the title for about 40 s.
- What the 7900 XTX fork lists still applies: flicker of far objects, lighting
  too bright or too dark after walking indoors, late textures while streaming.
- Only XInput pads are read. A DualShock 4 works through a tool that presents it
  as an Xbox pad.

Built and on by default, but not run yet: room on the card for other programs,
fewer empty texture blocks kept, idle host lists let go, new host lists left
open for the title's reset, a submission's tables kept per thread, pipelines
shared. Built and off, each for a run of its own: lists fitted to recordings,
lists given back early, the copy queue for preludes' uploads (T12). The plan's section 1
lists them with the switch that undoes each, and section 2.3 the test that
measures it.

## How to run it

You need Windows 10/11 x64, a CPU with AVX2, a Direct3D 12 GPU with shader
model 6.6 and mesh shaders, Rust (the toolchain is pinned), the MSVC build
tools, and your own dump of the title.

```powershell
git clone https://github.com/Milanotje/VIctory-Milanotje-Nvidia
cd VIctory-Milanotje-Nvidia
copy victory.example.toml victory.toml      # then set game_dir, outside this folder
cargo build --locked --profile diag -p victory --features diagnostics
target\diag\victory.exe shaders <game dir>\shaders.rpf   # every shader translated, about two minutes
```

### The launcher

`scripts\launcher.cmd` (double-click) or `scripts\launcher.ps1` opens a window
to choose the run's options before it starts `scripts\play-logged.ps1`:
console profile, output resolution, render scale, upscaler (DLSS with its
preset, the title's own, or FSR 4K), ray-traced light, frame rate cap, largest
texture side, renderer, full screen and input, the panel, the texture store,
room left on the card, the window grid, a leak run (`VICTORY_ALLOC_SITES`) and
other `VICTORY_` settings; each option says what it does under the mouse. It
shows the card, its memory and driver, RAM and commit against what a run needs,
whether the DLSS and FSR 4K files are there, the build, whether the shaders are
translated for this translator version, the pipelines made, and the last run's
frame time and peaks. Before the start it can translate every shader
(`victory shaders`) and make the pipelines (`victory warm`: those earlier runs
used, or all); "Prepare now" does that without starting the title. The choices
are remembered in `%LOCALAPPDATA%\victory\launcher.json`. Every choice is an
option on the command line too, so a start script skips the window:

```powershell
scripts\launcher.ps1 -NoGui -Exe <path of your copy's executable>
scripts\launcher.ps1 -NoGui -Exe <path> -Resolution 2560x1440 -Console series-x -RayTracing
scripts\launcher.ps1 -NoGui -Exe <path> -Extra 'VICTORY_LIST_FIT=1; VICTORY_THIN_BACK_EARLY=1'
scripts\launcher.ps1 -NoGui -PrepareOnly -TranslateShaders -Pipelines all   # shaders and pipelines, no run
scripts\launcher.ps1 -NoGui -PrintCommand     # only shows what it would run
```

"Copy command" in the window puts that `-NoGui` line on the clipboard.

### What the launcher starts

`scripts\play-logged.ps1` starts the title with the settings this fork is played
with (those of `scripts\play.ps1`, the renderer patches, and on an NVIDIA card
`VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5`,
`VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`,
`VICTORY_TEXTURE_MAX=512`, `VICTORY_TEXTURE_LOOK_MS=500`, `VICTORY_AMBIENT=0.8`
and DLSS when its files are there), the Series S profile (1080p, no ray
tracing) and the on-screen panel (F3 shows and hides it). It makes the
pipelines earlier runs used before each start and warns when memory is short.
Each run writes `out\runs\<time>\`: the layer's log, a stats line every two
seconds (`stats.csv`), the settings (`settings.txt`), a few pictures, an `ask`
folder for asks while it runs, and a summary with the world's frames apart from
the menus. It works without the launcher too:

| Option | Does |
|---|---|
| `-Safe` | without the newer, faster ways and the renderer patches |
| `-NoPorts` | without the renderer patches |
| `-Console series-x` | the Series X profile, rendered at 1920x1080 |
| `-More @{NAME='value'}` | more settings |
| `-Profile <from>,<to>` | samples the busiest threads' stacks between those seconds |
| `-NoCardProfile` | leaves out the per-card settings |
| `-NoDlss` | the title's own upscaler instead of DLSS |

### Following a run

```powershell
scripts\watch-run.ps1 -LiveSeconds 30           # new kinds of warnings, a LIVE line every 30 s, the end
scripts\ask.ps1 memory                          # the memory lines and the memory map now
scripts\ask.ps1 profile 20                      # the busiest threads sampled for 20 s
scripts\ask.ps1 stacks                          # every thread's stack
scripts\ask.ps1 capture                         # the next frame's picture and its operations
```

`watch-run.ps1` waits for the run's folder and follows its log; its `LIVE` line
has the frame and its parts, the submitting thread's waits, private bytes and
their growth, the write-combined bytes, the card, host lists and pools, and it
reports at once every answer to an ask, every A/B phase and every capture.
`-Replay out\runs\<run>` reads a finished run the same way. The asks work in
diagnostics builds: `play-logged.ps1` gives every run `VICTORY_ASK_DIR` and
`VICTORY_CAPTURE_TRIGGER=1`. For a capture with the render targets, start the run
with `-Extra 'VICTORY_DUMP_TARGETS=1'`.

Two runs side by side (only world frames with no pipelines being made; times
are local, to measure while standing still):

```powershell
scripts\compare-runs.ps1 out\runs\<a> out\runs\<b> -From2 22:00:10 -To2 22:02:10
```

`compare-runs.ps1` also shows how late textures are shown: with their memory
there, after waiting for it, and the wait split into "memory away" and "memory
there to upload".

One switch on and off in the same scene, every 10 seconds, in one run
(diagnostics builds; [plan](docs/PLAN-NVIDIA.md), the test catalogue):

```powershell
scripts\launcher.ps1 -NoGui -Exe <path> -Extra 'VICTORY_AB=10,VICTORY_FILL_TITLE'
scripts\ab-summary.ps1 out\runs\<run> -From 22:00:10 -To 22:10:10
```

### Upscalers and ray tracing

**DLSS** does best on an RTX card. Put NVIDIA's `sl.interposer.dll`,
`sl.common.dll`, `sl.dlss.dll` and `nvngx_dlss.dll` (from `bin\x64` of NVIDIA's
[Streamline SDK 2.14.16](https://github.com/NVIDIA-RTX/Streamline/releases/tag/v2.14.16))
in `Documents\streamline`: `scripts\play-logged.ps1` then runs the title with
DLSS in place of its upscaler (the launcher's `-Upscaler title` or
`play-logged.ps1 -NoDlss` leaves it off; elsewhere `VICTORY_DLSS=1` with
`VICTORY_STREAMLINE_DIR`). The title keeps its own FidelityFX for everything but
the upscaling itself. Measured here: 86.6 ms a frame against 94.3 without, over
three runs each ([plan](docs/PLAN-NVIDIA.md), A5). The launcher's `-DlssPreset`
picks the preset.

For PC FSR 4.1.2 at 4K (`-Fsr4K quality`, `balanced` or `performance` in
`play.ps1`; the launcher's `-Upscaler fsr4k`), set `[paths].fidelityfx_dir` in
`victory.toml` or `VICTORY_FIDELITYFX_DIR` to the folder containing AMD's signed
`amd_fidelityfx_upscaler_dx12.dll` from the
[AMD FSR SDK 2.4.0](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/v2.4.0/Kits/FidelityFX/signedbin).
AMD's SDK offers FSR 4.1.2 for some cards only. Where it does not, the newest
FSR 3.1 it offers is used in its place and the log says so; its picture differs
from FSR 4's. Where it offers neither, the run stops before the title starts
and names the versions that were offered. With the folder set, the PC upscaler
also serves the title at any other profile, in place of the console library
that otherwise runs as translated shaders on the card. On an RTX 4070 Ti the
sley fork measured the card's time a frame going from 158 to 32-42 ms this way.
On this fork's RTX 3070 (FSR 3.1, as AMD's SDK offers NVIDIA cards) it gave
81-89 ms but smeared hair and took 450 MB of card memory (plan A1).

**Ray tracing.** The launcher's `-RayTracing` (`VICTORY_BVH_BUILDER=1`) runs the
title's own structure builder, so that its traced light, reflections and
shadows replace the stand-in. On the RX 7900 XTX it gives rooms their indirect
light, at about 40 ms a frame more; on this card it did so too (runs 48 and 49),
at 7 fps and 3 GB more RAM. The structures' compacted sizes are answered at the
builder's call and copied behind their list since 2026-11-29 (after
trustno1-coder's tree, where they took the frame from 84 to 51 ms), and the node
test follows the GPU vendor's own emulation; not run yet
([plan](docs/PLAN-NVIDIA.md), B10; [docs/fork-ray-tracing.md](docs/fork-ray-tracing.md)).

### Other settings

`scripts\play.ps1` requests light device removal diagnostics (DRED) by default
with `-Build diag`. DRED needs `--features diagnostics`; for a release binary
built with that feature, ask for it with
`-Build release -More @{VICTORY_D3D12_DRED='light'}`.

On a PC with more than one graphics adapter, set `VICTORY_D3D12_ADAPTER` to a
zero-based DXGI index or part of the adapter's name
(`-More @{VICTORY_D3D12_ADAPTER='NVIDIA'}`).

Pipelines earlier runs drew with can be made ahead, with the title closed
(`play-logged.ps1` does it before each start):

```powershell
target\diag\victory.exe warm --used
```

On an NVIDIA card, raise the driver's shader cache: NVIDIA Control Panel,
Manage 3D settings, "Shader Cache Size", 10 GB or Unlimited. Otherwise the
slow pipelines may be compiled again in a later run.

Commands, debugging switches and upstream's own description:
[docs/README-fxceless.md](docs/README-fxceless.md). Recording and replaying a
frame: [docs/replay.md](docs/replay.md). Every `VICTORY_...` switch is
described in a comment where it is read.

## Switches

### Added in this fork

| Switch | What it does |
|---|---|
| `VICTORY_SHARED_POOL=1` | Shared buffers up to 1 MiB cut from 64 MiB blocks made resident and mapped once, instead of a resource of their own each (off by default; on in the NVIDIA profile) |
| `VICTORY_PIPELINE_SLOW_WORKERS=<n>` | How many pipeline workers may make pipelines known to be slow (default a quarter) |
| `VICTORY_BLOCK_TWIN=1` | Unordered views of placed block-compressed textures write a twin that is copied into the texture before it is read; with diagnostics of where such views are made, read and bound (off; no such view was seen in this title so far) |
| `VICTORY_PLACED_FILLER=1` | Keeps the filler words of placed views' descriptions (what the title's stack held) in their shapes and texture keys, as before: off by default, since every new filler value was a shape kept for the run (~920 MB of RAM over three hours; plan C5) |
| `VICTORY_LIST_IDLE_MS=<ms>` | Host lists that ran and wait in the pool for reuse (up to 512), and our lists that wait for a recording, go when they waited this long, the newest 32 always kept (10,000 unless set; 0: kept, as before). Each keeps two command allocators with the room of the most it ever recorded; the memory line says how many are idle and how many went |
| `VICTORY_LIST_LAZY=1` | A submitted list keeps no host list until it is reset: it no longer gets a new, empty one at once (taken from the pool, so with allocators that kept a big recording's room) that waits for its next recording. Off by default; on in the NVIDIA profile with `VICTORY_LIST_LAG=8` (runs 72 and 73 with rays: host lists alive 1,911 to about 950, the driver's command memory 3.2-3.4 to 2.4 GB, private 24.4-24.5 to 22.2-23.0 GB, the frame the same). The memory line counts the lists that took one at their reset |
| `VICTORY_LIST_LAG=<flights>` | Host lists that ran are reset and kept for reuse this many flights after their flight landed (unset: as long as objects let go wait, 64 flights, some four frames of lists here). 8 in the NVIDIA profile, with `VICTORY_LIST_LAZY=1` (plan C6, runs 72 and 73) |
| `VICTORY_BVH_SIZE_COPY=2` | As `1` (the launcher's `-RayTracing`), and the title's 8-byte copies out of the builder's size slots are taken at its call: when their list has run they copy the builder's size only if the slot was not answered again since, else the answer of their call. In the loading the ring of slots comes round within a frame. Not measured yet (plan B10, run 72) |
| `VICTORY_AMBIENT_RT=<least>,<most>` | With ray tracing, the stand-in keeps the traced diffuse light between these multiples of its estimate (without rays the bounds are 1 and 4); the air stays the title's. Off by default; not measured yet (plan B10, run 72) |
| `VICTORY_VRAM_HEADROOM_MB=<n>` | This much of the card's budget is left free for other programs (at most half the budget): every rule that fills the card (texture copies up to 90 %, idle ones let go from 85 %, the pools) works from the smaller budget, so opening a browser does not push textures off the card. More is fewer textures on the card at once. 0 unless set; the launcher sets 512 |
| `VICTORY_ALLOC_SITES=1` | Diagnostics builds: follows our heap blocks by call site (all of 64 KiB and more, one in 64 smaller ones); every fifth minute the log names the sites holding the most and those that grew most. For leak runs, not timing runs |
| `VICTORY_LIST_FIT=1` | A recording takes the idle host list whose allocator already has room for it (by the uses counted on each list), not the one put back last: big allocators stay with big recordings and small ones stay small. Off by default; not measured yet. The memory line counts the exchanges |
| `VICTORY_SHARED_REST_MS=<ms>` | How long a shared buffer's piece rests before it is cut again (2,500 unless set): at 1,000 the pool should hold about 380 MB less. Not measured yet |
| `VICTORY_THIN_BACK_EARLY=1` | With `VICTORY_THIN`: a recording's list of ours (and its host list) goes back for the next recording as soon as its submission took what it recorded, not when the title next resets its list; each of the title's ~630 lists held one. Off by default; not measured yet |
| `VICTORY_PIPELINE_SHARE=0` | Gives every pipeline the title creates a host pipeline of its own, as before. By default one with the same shaders and state as one alive shares that one's host pipeline; the line `host pipelines all made` counts how many were shared |
| `VICTORY_FRESH_OPEN=0` | Closes the new host list each submitted title list gets at once, as before. By default it is left open and the title's next reset skips the driver reset (after trustno1-coder's `a7b8667`; about 1 ms a frame off the submitting thread there) |
| `VICTORY_ASK_DIR=<folder>` | Diagnostics builds: a file put in this folder while the title runs is taken and done: `memory` logs the memory lines and the memory map now, `stacks` every thread's stack, `profile` (its text the seconds, 10 unless given) samples the busiest threads into `profile-<n>.txt` there. `scripts\ask.ps1` writes them; `play-logged.ps1` sets it to the run's `ask` folder |
| `VICTORY_CAPTURE_TRIGGER=1` | Diagnostics builds: a file `capture-next` in the run's `frames` folder has the next frame saved with its operations (with `VICTORY_DUMP_TARGETS=1` its render targets too); `scripts\ask.ps1 capture` writes it. `play-logged.ps1` sets it |

### Renderer patches (from the 7900 XTX fork; measured there)

| Switch | What it does |
|---|---|
| `VICTORY_PORT_CONSTANTS=1` | The title's 174 MB constants heap is read by the card where the title writes it: no uploads, no fills |
| `VICTORY_PORT_DESCRIPTORS=1` | The title's descriptor-table stores are patched (byte-checked) to report the slots they write, instead of a scan of ~600,000 slots a frame |
| `VICTORY_PORT_CBV=1` | Translated shaders read constant buffers in place as raw bytes (-4.7 ms on AMD; **no effect on NVIDIA**, whose view heaps are too small for the raw twins it needs) |
| `VICTORY_PORT_GUARD=1` | The write guards' lock is shared by faults and refreshes, with a claim per 64 KiB block |
| `VICTORY_PORT_JOURNAL=1` | The heaps' records are asked for at the title's submit, and the journal's notes are split into 64 parts with locks of their own |

### Other switches worth knowing

| Switch | What it does |
|---|---|
| `--console series-s` | The Series S profile: 1080p output, faster, a softer picture |
| `VICTORY_OUTPUT=1920x1080` | The title renders to that output size itself (Series X profile) |
| `VICTORY_FRAME_INTERVAL_MS=16.667` | Lets the title go above 30 fps (menus and videos reach 60; the game's clock stays right) |
| `VICTORY_CARD_ROOM_FOR_TARGETS_MB` | The card's memory kept free for render targets (3072 by default) |
| `VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS` | That room is given up once the targets hold half of it and have not grown for this long (unset or 0: kept for the run). Off by default: at 20000 (runs 73 and 74, with rays) textures were made again far less, but private rose 0.4-0.8 GB and the first cutscene stalled up to 4 s a frame |
| `VICTORY_CARD_BUFFERS_MIN_MB`, `VICTORY_CARD_BUFFERS_MB` | From which size, and up to how much in all, title buffers get a copy in the card's memory |
| `VICTORY_LEVELS_ON_DEMAND=1` | Texture copies take the card's memory only for the levels the title holds |
| `VICTORY_RECORD=<folder>` | Records one frame for `victory replay` (when the file `go` appears in the folder) |
| `VICTORY_KBM_GTA=1` | Optional GTA V PC-style keyboard and mouse mapping on the stand-in pad (from upstream): `F2` or `` ` `` toggles mouse-look, LMB/RMB = RT/LT, `Shift` = A, `Space` = X, `R` = B, `F` = Y; `VICTORY_MOUSE_SENS` and `VICTORY_MOUSE_INVERT_Y=1` tune it |

## What the layer does differently from upstream

Inherited from the 7900 XTX fork; the reasons and measurements are in
[docs/findings.md](docs/findings.md):

- List calls are written down, not carried out, on the title's threads
  (`VICTORY_THIN`); eight threads of ours translate them.
- Submissions are prepared by a thread of ours and joined (`VICTORY_ASYNC_SUBMIT`,
  `VICTORY_JOIN_PARTS`).
- What shaders wrote comes back beside the write guards, by the dwords that
  changed, on a thread of its own (`VICTORY_RELAY`, `VICTORY_LAND`).
- Buffer fills that need bytes still on the card are done on the card
  (`VICTORY_CARD_STEPS`).
- Textures go up on a copy queue of their own, and a slot shows one only after
  its upload ran.
- Textures that shaders write and the title's CPU reads go back to title memory.
- Frame record and replay with per-pass times ([docs/replay.md](docs/replay.md)).

## Credits

This is a tree of other people's work with more on top. The history is kept, and
commits taken from elsewhere name the commit and its author.

- **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and its
  contributors: the loader, the runtime services, the Direct3D 12 back end and
  the shader recompiler.
- **VIctory-7900XTX** (avatarmanz): the fork this one is cloned from, with its
  renderer patches, findings and replay.
- **beloooo**: RX 9070 XT fixes, the on-screen panel, title textures uploaded in
  the submission prelude, and the FSR 4 port from
  [DexNom/VIctory](https://github.com/DexNom/VIctory/commit/ab34a8b21477c94da2a6cf07249138e8bc84602e).
- **[fxceless/victory-fork](https://github.com/fxceless/victory-fork)**: the fork
  the 7900 XTX fork started from, and the people whose pull requests it carries;
  here also the bound on empty texture blocks kept (from its pull request 1500).
- **[trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA)**:
  four patches (run 28), the merge of `0cef07e` (volumetric light, raw view
  clamp, slot heaps, probe filter, window input), and by hand `a7b8667` and part
  of `19720fe`; with foxhound's Streamline port, DLSS.
- **[Spaghetih/victory-sley-fork](https://github.com/Spaghetih/victory-sley-fork)**:
  the host FidelityFX upscaler and nine fixes.
- **[maren-halv/VIctory-Fast](https://github.com/maren-halv/VIctory-Fast)**: the
  heap pass's slots deduplicated (`79a92c7`).
- **kelvaroq**: the reading of device method `0x218` as a pipeline lookup with a
  fallback, and ideas the plan follows.
- **[codec-d/cool_fox](https://github.com/codec-d/cool_fox)** (merged in the
  7900 XTX fork): the second presented plane, table plans, a barrier fix,
  residency budgets, fallback heaps; here also codec_d's `545f890` (found in
  trustno1-coder's history), the resource tracer's fix behind run 30's frosted
  glass.
- **[DexNom/VIctory](https://github.com/DexNom/VIctory)**: ray tracing fixes,
  cube gradients, sparse textures, the PC FidelityFX bridge.
- **[Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD)**:
  the upstream of this fork; the ambient light idea, pipeline workers, and work
  by romainhedouin.
- **[FQY55kai/ZJOU-VICTORY](https://github.com/FQY55kai/ZJOU-VICTORY)**.
- **[myokex/victory-amd](https://github.com/myokex/victory-amd)**: the guard over
  every view of a page (with Spexivus, joroyt and tightfall), and Joshua Odom's
  reads into title memory.
- **Geckomacabre** and **cxy0072019-sketch**: the texture read-back.
- **[XCL](https://github.com/ivall/xcl)** (GPL-2.0-only) was read for how the same
  title behaves under another layer; no code of it is here.
- This fork's changes were made with [Claude Code](https://claude.com/claude-code).

## License

GPL-3.0-or-later, as VIctory. See [LICENSE](LICENSE); the one file that is not
covered is named in [docs/asset-policy.md](docs/asset-policy.md).
