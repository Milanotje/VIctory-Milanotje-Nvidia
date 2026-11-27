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

A stable 30 fps without ray tracing, then as high a frame rate as the PC allows:
first on an RTX 3070 (8 GB) with 32 GB of RAM, by finding what costs more on an
NVIDIA card and a smaller PC than on the 24 GB AMD card the fork was built on,
and changing that. The work packages, what was measured and what is next are in
**[docs/PLAN-NVIDIA.md](docs/PLAN-NVIDIA.md)**; the short version and how runs
are done is in **[docs/HANDOVER.md](docs/HANDOVER.md)**.

## Where it stands (2026-11-27)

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
| 38-42 | **DLSS** in place of the title's console FidelityFX upscaler (NVIDIA Streamline, ported from foxhound; the launcher's `-Dlss`, on in the NVIDIA profile when the files are there) | **86.6 ms** median over three runs against 94.3 over three without (best 78.0 ms, 12.8 fps); no textures let go; cleaner hair |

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
from the start (run 11) keeps them on the card at a slightly softer picture.
Tried and worse here: `VICTORY_LEVELS_ON_DEMAND=1` (the card went far over its
budget, 2-3 fps) and `VICTORY_TEXTURE_ROOM_PERCENT=80` (rooms and characters
went black).

What was found on this card, and what is done about it:

| Found | State |
|---|---|
| About a thousand small shared buffers a second, each made resident and then waited for until mapped (under one lock for every thread): 250 ms + 139 ms of waits per second | **fixed** behind `VICTORY_SHARED_POOL=1` (blocks made once; 297 µs to 9.6 µs a buffer) |
| Pipelines known to be slow got a quarter of the workers | `VICTORY_PIPELINE_SLOW_WORKERS=<n>` |
| The driver's own pipeline cache works (300 pipelines: 62 s the first time, 2 s the second) | `victory warm` is enough |
| NVIDIA caps shader-visible view heaps at 1,000,000: no raw twins, so renderer patch 5 (`VICTORY_PORT_CBV`) does nothing here | open |
| Waves of 32 lanes only: console programs for 64 lanes run in two halves; 3 compute shaders do not translate | open |
| 7 compute pipelines refused by the driver (`E_INVALIDARG`) | one fixed (run 30: a translator fault, after codec_d's `545f890`); 6 open |
| Title buffers under 16 MiB stayed in the PC's memory, read by the card over PCIe | **fixed** for this PC with `VICTORY_CARD_BUFFERS_MIN_MB=1` (in the NVIDIA profile): 165 to 100 ms |
| 3 GB was kept for render targets that use about 1.5 GB | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` in the NVIDIA profile |
| The card's 8 GB is full again with the buffers on it: textures are let go and made again | `VICTORY_TEXTURE_MAX=512` in the NVIDIA profile (the layer lowered its cap only near a full card) |
| Texture slots waiting for the title's streaming were looked at again only every 16-26 s at 10 fps (the back-off was counted in heap passes, not frames) | `VICTORY_TEXTURE_LOOK_MS=500` in the NVIDIA profile: their arrival noticed after 0.2 s instead of 1.3 s |
| The submitting thread, the frame's critical path, waits 40-80 ms a frame for one 240-byte fill of constants that a flight's shader may write (`0x992738280`, every run) | `VICTORY_PLACED_ORDER=1` halves the wait but gains nothing while the card is 96% busy (run 20); off ([plan](docs/PLAN-NVIDIA.md), F6) |
| A window and a phone in the opening were black | **the window and the phone's body fixed** (run 30): the program that blurs the scene for glass, `CS_AlphTransmissionPrefilterMip`, never had a pipeline. The phone's screen is still black: its app is drawn into a 736x1280 target (run 31), but the screen reads it some other way; `VICTORY_TARGET_WATCH` follows it |
| More card room for title buffers and windows (`VICTORY_CARD_BUFFERS_MB=1300`, `VICTORY_CARD_WINDOWS_MB=650`) | measured, no gain on 8 GB (run 29) and textures let go |
| Letting the title run two frames ahead at present (`VICTORY_SUBMIT_FRAMES=2`) | measured, no gain: the title's wait at present went to 0 ms, the frame stayed the same |

What is known to be wrong here:

- After loading, textures arrive late: one whose memory the title has not
  streamed in yet is shown after about 3 s on average, and the opening
  cutscene runs at 1-5 fps while it loads. Once the memory is there, the
  layer shows the texture within a frame.
- Loading screens are blurry with `VICTORY_TEXTURE_MAX=512`, and Lucia's
  mouth does not move in cutscenes (probably one of the ten compute shaders
  dropped on this card).
- Memory: the world takes about 23 GB of private memory. With the default
  10 GB page file a 32 GB PC ran out of commit; set the page file to 32-48 GB.
- Replaying a captured frame (`victory replay`) hung the card on this PC
  (`DXGI_ERROR_DEVICE_HUNG`, three driver resets); not yet known why.
- Recording a frame in the world stops the title for about 40 s.
- What the 7900 XTX fork lists still applies: flicker of far objects, lighting
  too bright or too dark after walking indoors, late textures while streaming.
- Only XInput pads are read. A DualShock 4 works through a tool that presents it
  as an Xbox pad.

## How to run it

You need Windows 10/11 x64, a CPU with AVX2, a Direct3D 12 GPU with shader
model 6.6 and mesh shaders, Rust (the toolchain is pinned), the MSVC build
tools, and your own dump of the title.

```powershell
git clone https://github.com/Milanotje/VIctory-Milanotje-Nvidia
cd VIctory-Milanotje-Nvidia
copy victory.example.toml victory.toml      # then set game_dir, outside this folder
cargo build --locked --profile diag -p victory --features diagnostics
target\diag\victory.exe shaders <game dir>\shaders.rpf   # every shader translated, a few minutes
scripts\play-logged.ps1 -Exe <path of your copy's executable>
```

`scripts\play-logged.ps1` starts the title with the settings this fork is played
with (those of `scripts\play.ps1`, the renderer patches, and on an NVIDIA card
`VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5`,
`VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`,
`VICTORY_TEXTURE_MAX=512` and `VICTORY_TEXTURE_LOOK_MS=500`), the Series S
profile (1080p, no ray tracing) and the on-screen panel (F3 shows and hides it).
Before the start it warns when memory is short. Each run writes
`out\runs\<time>\`: the layer's log, a stats line every two seconds
(`stats.csv`), the settings, a few pictures, and a summary with the world's
frames apart from the menus.

| Option | Does |
|---|---|
| `-Safe` | without the newer, faster ways and the renderer patches |
| `-NoPorts` | without the renderer patches |
| `-Console series-x` | the Series X profile, rendered at 1920x1080 |
| `-More @{NAME='value'}` | more settings |
| `-Profile <from>,<to>` | samples the busiest threads' stacks between those seconds |
| `-NoCardProfile` | leaves out the per-card settings |

Two runs side by side (only world frames with no pipelines being made; times
are local, to measure while standing still):

```powershell
scripts\compare-runs.ps1 out\runs\<a> out\runs\<b> -From2 22:00:10 -To2 22:02:10
```

`scripts\watch-run.ps1` follows a run's log and reports new kinds of warnings,
a summary every two minutes and the end.

`scripts\play.ps1` still works as in the 7900 XTX fork. For PC FSR 4.1.2 at 4K
(`-Fsr4K quality`, `balanced` or `performance`), set `[paths].fidelityfx_dir`
in `victory.toml` or `VICTORY_FIDELITYFX_DIR` to the folder containing AMD's
signed `amd_fidelityfx_upscaler_dx12.dll` from the
[AMD FSR SDK 2.4.0](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/v2.4.0/Kits/FidelityFX/signedbin).
AMD's SDK offers FSR 4.1.2 for some cards only. Where it does not, the newest
FSR 3.1 it offers is used in its place and the log says so; its picture differs
from FSR 4's. Where it offers neither, the run stops before the title starts
and names the versions that were offered.

With the folder set, the PC upscaler also serves the title at any other
profile (Series S included), in place of the console library that otherwise
runs as translated shaders on the card. On an RTX 4070 Ti the sley fork
measured the card's time a frame going from 158 to 32-42 ms this way. On this
fork's RTX 3070 (FSR 3.1, as AMD's SDK offers NVIDIA cards) it gave 81-89 ms
but smeared hair and took 450 MB of card memory ([plan](docs/PLAN-NVIDIA.md), A1).

**DLSS** does better on an RTX card. Put NVIDIA's `sl.interposer.dll`,
`sl.common.dll`, `sl.dlss.dll` and `nvngx_dlss.dll` (from `bin\x64` of NVIDIA's
[Streamline SDK 2.14.16](https://github.com/NVIDIA-RTX/Streamline/releases/tag/v2.14.16))
in `Documents\streamline`: `scripts\play-logged.ps1` then runs the title with
DLSS in place of its upscaler (`-NoDlss` leaves it off; elsewhere
`VICTORY_DLSS=1` with `VICTORY_STREAMLINE_DIR`). The title keeps its own
FidelityFX for everything but the upscaling itself. Measured here: 86.6 ms a
frame against 94.3 without, over three runs each ([plan](docs/PLAN-NVIDIA.md), A5).

`scripts\play.ps1` requests light device removal diagnostics (DRED) by default
with `-Build diag`. DRED needs `--features diagnostics`; for a release binary
built with that feature, ask for it with
`-Build release -More @{VICTORY_D3D12_DRED='light'}`.

On a PC with more than one graphics adapter, set `VICTORY_D3D12_ADAPTER` to a
zero-based DXGI index or part of the adapter's name
(`-More @{VICTORY_D3D12_ADAPTER='NVIDIA'}`).

Pipelines earlier runs drew with can be made ahead, with the title closed:

```powershell
target\diag\victory.exe warm --used
```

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

`scripts\compare-runs.ps1` also shows how late textures are shown: with their
memory there, after waiting for it, and the wait split into "memory away" and
"memory there to upload".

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
  the 7900 XTX fork started from, and the people whose pull requests it carries.
- **[DexNom/VIctory](https://github.com/DexNom/VIctory)**: ray tracing fixes,
  cube gradients, sparse textures, the PC FidelityFX bridge.
- **[Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD)**:
  the ambient light idea, pipeline workers, and work by romainhedouin.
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
