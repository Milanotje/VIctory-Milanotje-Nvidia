# Plan: VIctory on NVIDIA (RTX 3070, 8 GB): work packages

Updated on 2026-11-27 after twelve runs, a frame capture and the merge of upstream (Belobug/VIctory-Belobug-AMD
`a-publier`, 4eb6cfd). Each work package (WP) is written so that a new
Claude Opus session can carry it out on its own: the goal, what was measured, where it is in the code, the
approach, how to measure it and when it is done. Section 2 gives the state of each package.

The PC: Ryzen 7 5800X (8 cores, 16 threads), 32 GB RAM, pagefile 32 to 48 GB, GeForce RTX 3070 8 GB
(driver 621.40), 1080p, Windows 11. The fork was developed on an i9-12900K with 64 GB and a Radeon
RX 7900 XTX (24 GB).

Each fact says whether it was **measured** (in a run here), **read** (in the code) or is a **guess**.
Raw data: `out\runs\<time>\`. Findings per run: `out\PROBLEMEN.md` (git-ignored, local only).

---

## 0. Rules for every session that works on this

### How to give a work package to Opus

Open a new session in this folder and paste:

> Read `docs/PLAN-NVIDIA.md`, section 0 and work package **<ID>**, and carry out that work package. Keep to
> the rules in section 0. Also read `out/PROBLEMEN.md` for the context of the runs. If you need a run, set
> everything up and ask me to start the game; never start it yourself.

### Rules

1. **The user starts the game.** `C:\Games\CTA6-CL\game_scarlett_master.exe` is an unsigned download of
   unknown origin. A session never runs that exe (so not `victory run ... --execute` or
   `scripts\play*.ps1`). Allowed, because no code of the game runs: `victory config`, `inspect`,
   `shaders`, `translate`, `warm`, `replay` and `run` without `--execute`. Set up a run (command,
   switches, what the user has to do) and read the logs afterwards.
2. **Building**: `cargo build --locked --profile diag -p victory --features diagnostics`
   (output `target\diag\victory.exe`, about 1 minute). Do not build or compute heavily while the user is
   measuring or while `victory replay` runs: it changes the timings.
3. **Test before every commit**: `cargo test --workspace` (needs no game files; the test
   `xtask switches::documented_switches_are_read` fails when a document names a `VICTORY_...` switch the
   code does not read) and `cargo xtask policy` (the asset policy, `docs/asset-policy.md`).
   **Nothing of the game is ever committed**; short byte patterns as in
   `crates/victory-loader/src/descriptor_sites.rs` only where `docs/asset-policy.md` allows them.
4. **One change per run**, the same place in the game (the first place after the intro), two minutes
   standing still. Compare with `scripts\compare-runs.ps1`. Differences under about 5% do not count.
5. **New behaviour behind a switch** `VICTORY_...`, off by default at first, with a comment where it is
   read (this repo's convention). When a run shows a gain: put it in the NVIDIA profile of
   `scripts\play-logged.ps1`; after a second confirming run, on by default in the code.
6. **Switches that change how shaders are translated** must be in the shader cache's key
   (`crates/victory-gpu/src/shader_cache.rs`, around lines 86 to 150). Such a change makes the shader cache
   and the pipeline library cold (the names in the library contain the shader bytes). The cost afterwards:
   `victory shaders` (about 2.5 minutes) and a run of a quarter of an hour to make pipelines. Bundle such
   changes.
7. **Git**: the user works on the branch `a-publier`; do not make a new branch unless asked. Name and
   email are set for this repo. One commit per work package, with the measurement in the message; commit
   and push only when the user asks. In Windows PowerShell `git commit -F -` does not work: write the
   message to a file and use `-F <file>`. The fork's origin is the remote `upstream`
   (`https://github.com/Belobug/VIctory-Belobug-AMD`, branch `a-publier`): to sync, `git fetch upstream`,
   `git merge --no-ff upstream/a-publier`, test, and then rule 9.
8. Caches are in `%LOCALAPPDATA%\victory\cache\` (`shaders`, `pipelines`, `images`); the config in
   `victory.toml` (git-ignored, points to `C:\Games\CTA6-CL`). The frame capture is in
   `C:\victory-capture\capture-1`.
9. **After a merge or a change of the translator** (`TRANSLATOR_VERSION` in `crates/victory-shader/src/lib.rs`,
   or a switch from rule 6): run `target\diag\victory.exe shaders C:\Games\CTA6-CL\shaders.rpf` (about 3
   minutes; 25,694 shaders, 195 of which do not translate, as before) before the next run. The pipelines
   are then made again during that run, so its timing does not count; compare the run after it.

### How the user starts a run

```powershell
scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe
```

The NVIDIA profile in the script turns on what measured as a gain (now `VICTORY_SHARED_POOL=1`,
`VICTORY_PIPELINE_SLOW_WORKERS=5`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`
and `VICTORY_TEXTURE_MAX=512`). Extra switches with `-More @{NAME='value'}`; `-NoCardProfile` turns the
profile off; `-Profile <from>,<to>` turns the profiler on (seconds after the start). The script warns
beforehand when memory or card memory is tight. `scripts\watch-run.ps1` follows a run and reports new
kinds of warnings, the state every two minutes and the summary at the end.

### How to read a run

Each run writes `out\runs\<time>\` with `victory.log`, `stats.csv`, `settings.txt`, `summary.txt`,
`world.txt` (the world frames only) and `frames\`. To compare:

```powershell
scripts\compare-runs.ps1 out\runs\<run a> out\runs\<run b> -From1 <hh:mm:ss> -To1 <hh:mm:ss> -From2 <hh:mm:ss> -To2 <hh:mm:ss>
```

A world frame is a frame line with 500 draws or more and `being made 0`. The most important log lines
(each about every 5 seconds):

| What | Recognised by |
|---|---|
| Frame | `<fps> fps, <ms> ms/frame (<prep> preparing ...; <gpu> on the GPU; <back> copying back ...), <n> draws/frame, dropped <d> without a host pipeline (<m> being made) and <i> indirect` |
| List calls | `list calls translated by threads of ours per frame (VICTORY_THIN): <n> in <ms> ms (all threads)` |
| Card | `the card's clock per frame: ... (the card about <p>% busy ...) ... the submitting thread stood waiting for the card <ms> ms` |
| The game waiting | `submissions prepared by a thread of ours ... that thread worked <ms> ms; threads of the title waited ... <ms> ms at presents` |
| Heap pass | `the pass over the heap's views per frame: <ms> ms looking at slots` |
| Patch 2 | `renderer port 2 (VICTORY_PORT_DESCRIPTORS=1) per frame: ... <n> view records no store told of ... their writers: ...` |
| Memory | `copystat: memory: <n> MB private ... made so far: <a> upload buffers ..., <b> shared buffers ..., <c> card buffers` |
| Textures | `memory of textures: ... <n> let go <MB> and <m> made again ...; passes that made none for lack of room: <k>` |
| Texture queue | `textures picked by index, the queue: <n> slots, <d> of them due (the oldest written <f> frames ago), <w> waiting for their memory` |
| Waiting for memory | `new memory waited for ...` and `new card memory waited for until it is mapped ...` |
| What is dropped | `dropped <n>/frame without a host pipeline: <reason>`; "a stage of the ray-tracing structure builder, which is off" is intended and not an error |

---

## 1. Where we stand

### The runs

| Run | Start | What changed | World, standing still | Note |
|---|---|---|---|---|
| 1 | 20:37 | - | not loaded | menus 30 fps |
| 2 | 20:52 | - | black, 0.6 to 3.5 fps | over 1300 pipelines in the queue |
| 3 | 21:07 | `victory warm --used` beforehand | **249 ms (4.0 fps)**, p95 297 | baseline; commit 41.8 of 41.9 GB |
| 4 | 21:54 | `VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5` | **211 ms (4.7 fps)**, p95 237 | card 94% busy |
| 5 | 22:12 | after a restart, pagefile 32 to 48 GB; frame capture | 166 to 191 ms (5.2 to 5.9 fps) by the frame lines | capture `C:\victory-capture\capture-1` |
| 6 | 22:26 | (by mistake the same as run 5) | 170 ms (5.9 fps), p95 181 | confirms run 5 |
| 7 | 22:33 | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` | 165 ms (6.1 fps), p95 188 | no more passes without room |
| 8 | 22:41 | `VICTORY_CARD_BUFFERS_MIN_MB=1` | **100 ms (10.0 fps), p95 102** | card 110 to 56 ms a frame; card memory 7.9 GB, over the budget |
| 9 | 22:50 | `VICTORY_LEVELS_ON_DEMAND=1` | 2 to 3 fps | **worse**: card memory 8.7 GB against a budget of 6.9 GB, textures missing; do not use |
| 10 | 22:56 | `VICTORY_TEXTURE_ROOM_PERCENT=80` | 100 ms | textures wait, room and characters black; do not use |
| 11 | 23:03 | `VICTORY_TEXTURE_MAX=512` | **97 ms (10.3 fps), p95 104** while standing still (`summary.txt` over all world frames: 101 ms) | textures load, no textures let go, card 7.5 GB; in the profile |
| 11b to 11e | 23:28, 23:38, 00:23, 00:28 | the same as run 11 (to look at the cutscene and the places the user noted) | 108.2, 112.3, -, **93.7 ms** (`summary.txt`, all world frames) | the spread with unchanged settings: **94 to 112 ms**. Loading screens blurry (L1), mouth does not move (M1), phone black (V1) |
| 12 | 01:27 | after the upstream merge (translator version 2, shader cache rebuilt); `VICTORY_BLOCK_TWIN=1` | **125.8 ms (7.9 fps), p95 226** over 21 frame lines | **slower** (S1): against 11e "on the GPU" 30.7 to 50.1 ms, card 96% busy. The block twin never acted (V1): the phone stays black |

The times are local (UTC+1), as in the folder names under `out\runs\`; runs 1 to 11c were on 2026-11-26,
11d to 12 on 2026-11-27 (run 11e: `2026-11-27_00-28-15`, run 12: `2026-11-27_01-27-42`).

For comparison: on the RX 7900 XTX with the i9-12900K the fork reaches about 45 ms (22 fps).

### What is known now

- **Pipelines are no longer a problem** once they have been made: in run 5, 2755 of the 2805 came from the
  layer's own library and none had to be made. New scenes ask for new pipelines; there
  `VICTORY_PIPELINE_SLOW_WORKERS` and the driver cache (C1) help.
- **The waiting on the processor side is mostly gone** thanks to the pool for small buffers (F1): in run 3
  the layer waited 250 ms a second for residency and 139 ms for mapping.
- **The card is the limit**: 96 to 97% busy. Before run 8 about 112 to 130 ms a frame on the card (about
  36 ms on the 24 GB card), because shaders read the game's buffers from the PC's memory over PCIe; with
  `VICTORY_CARD_BUFFERS_MIN_MB=1` (K3, run 8) about 56 ms, and 31 ms in run 11e. The frame is now about
  95 to 110 ms: roughly 40 ms preparing, 30 ms on the GPU and 30 ms copying back.
- **After the upstream merge (run 12)** the world took 126 ms, with 50 ms on the GPU. One run; it may be
  the merge, the newly made pipelines, or the spread (S1).
- **The black phone and window (V1)** are not fixed yet: the views the game writes them through carry no
  address where the layer looks for one.
- **The black and slow start** comes from the texture queue: a minute and a half after the start over
  26,000, the oldest 71 frames old. The card is full (textures wait for room) and at 0.5 to 4 fps few
  frames go by each second (T1, K4).
- **Memory**: with the larger pagefile the commit limit is 63.9 GB; the game uses about 23 GB. Free RAM
  stays around 3 GB (E1).

### What stays missing from the picture (measured in runs 3 to 5, the same in run 12)

| What | Count | WP |
|---|---|---|
| Compute shaders that do not translate (waves of 32) | 3: `17af85f170e66f30`, `477b52e73ddeb6f2`, `8b437ab61d8008fe` | G1 |
| Compute pipelines the driver refuses (`E_INVALIDARG`) | 7: `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`, `6f225b641c5b0708`, `926c46bab3b86bd6` | G2 |
| Pipelines through device methods `0x1c8` and `0x218` that do not exist | at least 16,384 and 2048 calls | G3 |
| The ray-tracing structure builder (off) | 260 to 3600 draws a frame | none; intended |

---

## 2. Overview, state and order

| ID | Work package | State | Depends on |
|---|---|---|---|
| **A1** | Comparing runs (`scripts\compare-runs.ps1`) | **done** | - |
| **A2** | Start script: checks beforehand, profiler, world apart, NVIDIA profile | **done** | - |
| **A3** | Profile run: what do the threads wait on | open; less urgent since F1 | - |
| **B1 / K0** | Larger pagefile | **done**: 32 to 48 GB, commit limit 63.9 GB | - |
| **B2 / K4** | Room on the card (settings) | step 1 **done** (run 7): `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` takes the passes without room from 701 a minute to 0, same frame rate; in the NVIDIA profile. Step 2 (run 10) and step 3 (run 9) were worse | - |
| **B3** | Thread counts | open | A3 |
| **C1** | Does the driver cache work? | **done**: yes, 62 s to 2 s for 300 pipelines | - |
| **C2** | `victory warm` into the layer's own library | low priority (C1) | - |
| **C3** | More workers for slow pipelines | **built** (`VICTORY_PIPELINE_SLOW_WORKERS`), in the NVIDIA profile | - |
| **D1** | Card memory reserves for 8 GB, as the default | open | K4 |
| **D2** | Skip the largest texture level | **done** with the existing switch: `VICTORY_TEXTURE_MAX=512` (run 11: 97 ms, no textures let go); in the NVIDIA profile | - |
| **E1** | Memory policy for 32 GB | open | - |
| **F1** | Small GPU buffers from a pool | **done**: run 4 -15% (249 to 211 ms), in the NVIDIA profile | - |
| **F2** | Patch 2: missed writers | **investigated**: most are not missed descriptor writers; new approach | - |
| **F3** | The heap pass | partly: 52 to 29 ms through F1 | F2 |
| **F4** | Patch 5 on a heap of 1,000,000 | open, large | - |
| **F5** | What the profile points at | open | A3 |
| **G1** | The three shaders for waves of 64 | open | - |
| **G2** | The seven refused pipelines | open | - |
| **G3** | Device methods `0x1c8` and `0x218` | open, large | - |
| **G4** | Small correctness warnings | open | - |
| **H1** | PS4 and PS5 controller directly | open | - |
| **K1** | Capture one frame | **done**: `C:\victory-capture\capture-1` | - |
| **K2** | Replay and measure the capture | **stuck**: the card hung (three driver resets); diagnosis needed | K1 |
| **K3** | The game's buffers into card memory | step 1 **done** (run 8): `VICTORY_CARD_BUFFERS_MIN_MB=1` gives **165 to 100 ms** a frame (10 fps), the card 110 to 56 ms; in the NVIDIA profile. Card full again: textures are let go (solved by D2). Step 2 (`VICTORY_CARD_BUFFERS_MB`) and the code (a class for 8 GB) open | - |
| **K5** | The most expensive shaders | open | K2 |
| **K6** | The pool on by default, and in the memory line | open | one confirming run |
| **T1** | The black start: the texture queue while loading | **new**, open | K4 |
| **L1** | Loading screens blurry through `VICTORY_TEXTURE_MAX=512` (confirmed: run 8 against run 11) | new, open: let the limit apply to the world only | - |
| **M1** | Lucia's mouth does not move (facial animation) | new, open: probably one of the ten dropped compute shaders (G1, G2) | G1, G2 |
| **V1** | Black glass and black screens: shader writes to textures the game placed itself are lost | **built, does not act yet** (`VICTORY_BLOCK_TWIN=1`, `crates/victory-gpu/src/blocktwin.rs`): the test without the game passes, but in run 12 every such view had address 0 and an SRV-shaped description, so no twin was made. Next: find the address (V1, "After run 12") | - |
| **S1** | The slowdown after the upstream merge (run 12: 126 ms against 94 to 112) | **new**, open: run 13 to confirm first | - |

**Order from now on**: S1 run 13 (confirm or rule out the slowdown; no code change) → V1 step "find the
address" (diagnostic logging, run 14) → K6 → L1 → T1 → K2 diagnosis (with permission) → K3 step 2 → K5 →
G2 → G1 → M1 → F2 (new approach) → D1 → E1 → A3 → the rest. Reason: a slowdown must be understood before
other timings mean anything; the black screens are what the user sees most.

---

## 2b. Phase 2: the card is the limit

### What is known (measured in runs 4 and 5, unless stated otherwise)

| Fact | Why it matters |
|---|---|
| Card memory: 6.3 GB of a budget of 7.0 GB in use; tens of thousands of textures without a place; 3763 passes without room (run 4) | The card is full; textures wait and are moved back and forth |
| **7.8 GB of "shared" memory in use**: PC memory the card reads | What lies there the card reads over PCIe, many times slower than from its own memory |
| The game's buffers only go into card memory from 16 MB, up to 512 MB together (`card buffer limits ... card_buffers_min_kb=16384 card_buffers_max_mb=512`; **read**: `shadow.rs` `default_card_limits_mb`, the class for cards up to 12 GB). On the 24 GB card: from 1 MB, up to about 6 GB | On this card the card reads nearly all of the game's buffers over PCIe |
| Each frame 239 MB of the game's buffers compared on the processor, of which 207 MB in copies of 1 MB or more; the log itself says `VICTORY_CARD_BUFFERS_MIN_MB=1 would have the card look there` | Processor time (21 ms of "snapshots") the card could do |
| Render targets: 1.4 to 1.6 GB; the reserve for them is 3 GB (`VICTORY_CARD_ROOM_FOR_TARGETS_MB`, default 3072) | About 1.5 GB of card memory nobody uses |

**Guess**: the 112 to 130 ms on the card largely comes from shaders that read the game's buffers from the
PC's memory. K2 measures it with `victory replay --compare --buffers vram`. (Run 8 confirmed it without a
replay: 165 to 100 ms.)

### K0: Pagefile: done

32,768 to 49,152 MB on C:, set by the user; after the restart the commit limit is 63.9 GB.

### K1: Capture one frame: done

Made in run 5 at 22:15:58: `C:\victory-capture\capture-1` (33 submissions, 278 lists, 32,530 resources,
1288 pipelines; 2.4 GB of card memory and 1.4 GB of changes from the processor). The game stood still for
38 s and then went on. `notes.txt` only reports what was expected: work of other queues, 50 times
`Barrier` (newer barriers), swap chain waits, and 3645 heaps from existing memory.

Another capture (at another place): set `-More @{VICTORY_RECORD='C:\victory-capture'}`; when the user
stands still, make the empty file `C:\victory-capture\go`. The log says `frame recorder: the frame is
captured` when it is done. See `docs/replay.md`. Delete the `go` file afterwards, or the next run with
`VICTORY_RECORD` captures straight away.

### K2: Replay and measure (without the game)

`victory replay` runs no code of the game, but on this card every attempt so far reset the video driver:
**ask the user first**. The game must be off, and nothing else heavy may run. Output to `out\replay\`.

1. Baseline: `target\diag\victory.exe replay C:\victory-capture\capture-1 --loops 5`, then with
   `--timing detailed` for the most expensive pipelines with their names.
2. Experiments, each with `--compare` (unchanged and with the experiment, alternating):
   - `--buffers vram`: all buffers in card memory. A large gain confirms the guess.
   - `--buffers vram --only-buffers min=1048576`: only buffers of 1 MB and more; that is what K3 can reach
     within 8 GB.
   - `--skip-hash-passes`: what the layer's compare passes cost on the card.
   - `--merge-barriers` and `--batch-clamps`: what barriers and clamps cost.
   - `--awake` and `--pace 2`: whether the card's clock speed plays a part.
3. Write the results as a table below and in `out\PROBLEMEN.md`, and fill in K3 and K5.
- **Done when**: it is known which part of the card's time comes from buffers in PC memory, which part from
  the layer's own passes, and which five pipelines are the most expensive.
- **Result (22:20 to 22:35)**: the replay hung twice with `DXGI_ERROR_DEVICE_HUNG` (0x887A0006): the
  baseline after 223 s, the experiment `--buffers vram` after that after only 8 s. No measurement came out.
  Possibly `victory replay` does not yet play back well on NVIDIA (the replay tests use a capture with AMD
  as the card, `crates/victory-gpu/src/replay/wire.rs`), or the capture contains something the replay does
  not take over well (`notes.txt`: 3645 heaps from existing memory, a resource that disappeared when the
  frame began, 50 times `Barrier`).
- **Diagnosis (22:25)**: `--loops 1 --breadcrumbs` hung after 8 s, without a log line and without a
  breadcrumb report. The Windows event log shows three video driver resets (`nvlddmkm`, event 153) at
  22:21:00, 22:21:11 and 22:25:16. `--flow 0..2` (makes no device) reads the capture without an error. So
  the hang is in playing back on the card, each time at the same early point (the first time 223 s because
  the capture then came from disk). The game itself hung in none of the runs.
- **Further search** (each attempt is a video driver reset: ask the user first):
  1. Without the card, first read what happens early: `--flow` for the first lists, and check in
     `crates/victory-gpu/src/replay/play.rs` what goes to the card before the first list (the 3645 heaps
     "opened from existing memory", restoring the contents). Also look at why no line at all appeared with
     `--breadcrumbs` and `VICTORY_LOG=info`.
  2. Narrow it down with `--loops 1 --only 0..0` and `--until <list>:<command>`: one reset per attempt.
  3. `--loops 1 --wait-lists` (a missing wait), then `--debug-layer` (slow).
  4. Try a small capture with the replay tests on this card:
     `cargo test -p victory-gpu --features diagnostics --test replay` (`tests/replay.rs`).
- As long as the replay does not work: measure K3 and K4 with runs instead of the capture.

### K3: The game's buffers into card memory

- **Step 1 done (run 8)**: `VICTORY_CARD_BUFFERS_MIN_MB=1` (as on the 24 GB card): 165 to 100 ms.
- **Next**: on top of that `VICTORY_CARD_BUFFERS_MB=1024`, compared with run 11.
- **Measure**: ms/frame, card busy, "on the GPU", the processor's snapshots, card memory and textures
  without a place (more buffers on the card means less room for textures).
- **Code, afterwards**: a class of its own for cards up to 8 GB in `shadow.rs` `default_card_limits_mb`,
  with the values the runs give.

### K4: Making room on the card (= B2)

Runs, each one step: `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` (run 7, a gain), then also
`VICTORY_TEXTURE_ROOM_PERCENT` (run 10 with 80: worse), then also `VICTORY_LEVELS_ON_DEMAND=1` (run 9:
worse). Besides ms/frame, measure above all the texture queue and the passes without room. See B2 in
section 3 for the details, and D2.

### K5: The most expensive shaders

Only after K2. What is known about shaders that cost more on NVIDIA than on AMD (**read**, see section 3):
console programs for waves of 64 that run here in two halves of 32 (with exchanges through groupshared and
barriers), the general form of floats instead of the RDNA form, and constant buffers that are copied
because patch 5 does not work here (F4). With `victory replay --dump <name>` you get the DXIL of an
expensive pipeline, and with `--shaders <folder>` and `--compare --shaders-b <folder>` you compare two
translations without the game.

### K6: The pool on by default

- Run 5 is the second run with the pool without problems. Turn `VICTORY_SHARED_POOL` on by default on
  NVIDIA (or for all cards), with `=0` to turn it off; keep the profile in `play-logged.ps1` in line. Do the
  same for the other settings of the profile for cards up to 8 GB (`shadow.rs` `default_card_limits_mb`).
- Add the pool's blocks to the memory line (`copystat.rs`, next to "memory in blocks"), so it shows how
  much memory they hold. In run 4 private memory was about 1 GB higher than in run 3; it is not known how
  much of that is the pool.

### T1: The black start: the texture queue while loading

- **What the user sees**: after loading, everything is black or half there for a long time, and some
  things do not load at all.
- **Measured (run 5)**:
  - It is not the pipelines: `being made 0` from the first world frame.
  - The "textures picked by index" queue: at 22:13:30, 26,629 slots, of which 13,016 "due" (the oldest 71
    frames old) and 11,031 "waiting for their memory"; at 22:16, 5674 were still waiting.
  - Each frame 10 to 173 MB of textures went to the card, while the budget is 192 MB a frame: the budget
    is not the limit. The frame rate in that minute was 0.5 to 4.9 fps, so few frames a second.
  - "the card has no room for more; they wait" and hundreds of passes without room a minute: the card is
    full.
- **Read**: `crates/victory-gpu/src/draw.rs` `heap_textures` (around line 2259): a budget in bytes each
  frame (`staging_budget_per_frame` around line 4698: 192 MiB for a budget between 6 and 12 GiB;
  `VICTORY_TEXTURE_STAGE_MB` sets it), the most recently written slots first, at most 4096 a pass, and no
  new ones when `resource::room` says the card is full. A texture whose memory is not yet mapped is looked
  at again later (1, 2, 4 ... frames, at most about a second).
- **Approach**:
  1. First K4: room on the card. Then measure the queue again (the line "textures picked by index, the
     queue").
  2. Count per second instead of per frame: MB to the card a second and passes without room a second (in
     the frame line or a line of their own; `HEAP_TEXTURES_FULL` already counts the second).
  3. If the queue still stays long: while loading (low frame rate), let the budget apply per time instead
     of per frame, so 1 fps does not starve the queue; and textures that this frame's draws read before the
     rest.
  4. "waiting for their memory" is the game's own streaming (the layer's DirectStorage workers,
     `crates/victory-hle/src/modules/dstorage.rs`, 16 workers): measure how long a texture waits for its
     memory.
- **Done when**: from loading the world, fewer than 1000 textures "due" within 30 seconds, and the user
  sees no more black picture after loading.

### V1: Black glass and black screens

- **What the user sees**: in the opening cutscene the window is black in the shot from outside looking in
  (at Lucia), and her phone's screen is black.
- **Read**: `crates/victory-gpu/src/descriptor/host.rs` around lines 4507 to 4532 (`View::Placed`): an
  unordered access view on a texture the game placed in its own memory is not mirrored ("shortcut: ... not
  mirrored"); the slot becomes null. What a shader writes through it is lost, and whoever reads the
  texture sees zeros.
- **Measured**: in every run the warning `placed unordered texture view not mirrored (null: writes through
  it are lost)`, for textures from 4x4 to 1024x1024 (formats 71, 72, 98), also before the pool (run 3).
  This is not specific to NVIDIA.
- **Worked out (2026-11-26, 23:20)**: the textures in the warning are **BC1 and BC7** (word 8 of the
  resource description: 71, 72, 98) that the game fills itself: word 11 is the layout (261, an Xbox layout)
  and word 12 the flags (`0x300000`, no render target or UAV bit), so `resource.rs` `fills` is true and the
  host copy is filled from the game's memory. On the console a shader compresses something to BC and
  writes the blocks through a UAV with a BC format (view word 0: 71) straight into the shared memory. In the
  layer that is lost; the game's memory stays empty; the host copy shows black. A UAV on a BC texture does
  not exist in D3D12, so redirecting to the host copy (as `placed_texture` does for shader views) is not
  possible.
- **Design**:
  1. A **block twin** for each such texture: a UINT texture the size in blocks of each level
     (`R32G32_UINT` for BC1/BC4, 8 bytes a block; `R32G32B32A32_UINT` for BC2/3/5/6/7, 16 bytes), with
     unordered access. In `descriptor/host.rs` `make` at `View::Placed(true, ...)` of a BC texture: a UAV on
     the twin (the level from the view), instead of null.
  2. In `draw.rs` `readable` at `ResourceType::Uav`: the twin into the UAV state, and mark the texture as
     "twin written".
  3. Before a reader (a shader view of the same texture through `placed_texture`, or a copy), and at the
     latest at the end of the list: `CopyTextureRegion` of each written level of the twin into the BC host
     copy (D3D12 allows copies between BC and a UINT format of the same block size), with the barriers
     needed.
  4. Mark the texture as host-written (`texture.rs` `host_written`), so `upload_from` does not fill it
     again from the game's empty memory. If the game's processor reads the texture, writing back is needed
     too (`texback.rs`, `VICTORY_TEXTURE_BACK`).
  5. Behind a new switch, off at first. Test without the game: a small shader that writes blocks into a
     twin, the copy, and reading the BC texture back (next to the existing BC7 tests in
     `descriptor/host.rs`).
- **Built (2026-11-27)**: `crates/victory-gpu/src/blocktwin.rs` behind `VICTORY_BLOCK_TWIN=1` (off by
  default). `descriptor/host.rs` `block_twin_view` recognises a UAV on a placed BC texture and `make` puts
  the UAV on the twin; `draw.rs` `readable` marks the written level (UAV) and copies before a shader view
  (`blocktwin::flush`); `texture.rs` `forget` cleans up the twin. Test
  `blocktwin::tests::blocks_go_from_the_twin_into_the_compressed_texture`: BC1 through `R32G32_UINT` and
  BC7 through `R32G32B32A32_UINT`, level 1 of 2, byte for byte equal on the RTX 3070. Still to do: a run in
  which the user looks at the phone and the glass.
- **Building blocks** (used while building): `resource.rs` `pc_format` leaves 71/72/98 alone (so really
  BC1/BC7); `HostTexture::base` is the game's level where the host copy begins (twin level `m` goes to host
  level `m - base`, lower ones skipped); `texture.rs` `upload_from` skips host-written textures;
  `list::ensure_state(list, this, 0x400)` puts the host copy in COPY_DEST; `HostList::keep` keeps the twin
  alive; `draw.rs` `readable` is the place for "twin written" (UAV) and "copy first" (SRV through
  `placed_texture`); `descriptor/host.rs` `make` at `View::Placed(true, ...)` and `uav_desc` for the UAV.
  The twin stays in the UNORDERED_ACCESS state and only goes to COPY_SOURCE around the copy.
- **Risk**: mistakes in barriers or formats can hang the card (a driver reset); hence the test without the
  game first.
- **Approach (earlier steps, still useful)**:
  1. Prove these textures are the glass and the phone: a run with
     `-More @{VICTORY_CAPTURE_WORLD='1'; VICTORY_DUMP_TARGETS='1'}` and the frame numbers of those shots in
     `VICTORY_CAPTURE_FRAMES` (first one run with only `VICTORY_CAPTURE_WORLD=1` to find the numbers). The
     dump of the render targets shows which texture is empty.
  2. Look at how the layer does make shader views of the same textures ("as shader views of such textures
     get when a dispatch writes one", `placed_texture` and `resource.rs`): a host copy of the placed texture
     the unordered access view points to, with read-back into the game's memory when the processor reads
     it (like the existing texture read-back, `VICTORY_TEXTURE_BACK`).
  3. Behind a switch, off at first; the user judges the picture in those two shots.
- **Done when**: the glass and the phone in the cutscene show something, and the warning disappears or is
  only given for textures nobody reads.
- **After run 12 (2026-11-27)**: the phone stayed black (the user looked). `blocktwin.rs` logged nothing:
  no twin was made. **Measured**: the warning `placed unordered texture view not mirrored` came more than
  4096 times (`times=4096` at 01:29:40), for BC1/BC7 textures of 32x128 to 1024x1024 (formats 71, 72, 98,
  99), **every time with `address=0x0`**. The view words are always `[<format>, 4, 5768, 0, 0, 15, 0, 0, 0,
  0]`: that is the shape of a shader resource view (5768 = `0x1688`, the default component mapping; word 4
  the first level, word 5 the number of levels, as `placed_texture` reads them), not of a D3D12 UAV
  description. Two mistakes follow:
  1. `block_twin_view` reads the level from word 2 through `uav_desc` (`MipSlice` = 5768), so even with an
     address no level would fit. The level is probably word 4.
  2. `crate::resource::texture_at(0, ...)` finds nothing. Where the real address comes from is **unknown**.
     Guesses: the game makes the descriptor once as a template (method `0x238`, `descriptor.rs`
     `create_placed_uav`) and writes the address into its copy in the heap itself, which renderer port 2
     sees as a view record (`descriptor.rs` `placed_of`: shape plus address); or the address is in words
     12 to 15 of the description (the warning prints only words 0 to 9 and 10/11).
- **Next (find the address)**, a diagnostic run with `VICTORY_BLOCK_TWIN=1`:
  1. Log the whole description (16 words), the handle, the caller (`crash.rs` `locate`) and the heap slot
     for the first such views in `create_placed_uav`, and in `descriptor/host.rs` `make` whether the view
     came from `create_placed_uav` or from a record (`placed_of`), with its address.
  2. Read whether the same slots are later written with an address (port 2's "view record ... made now"
     lines name slots and writers; 33 such lines in run 12).
  3. Then fix `block_twin_view`: the level from word 4, the address from wherever step 1 shows, and a test
     with the real word layout `[71, 4, 5768, 0, level, 15, ...]` next to the existing one.
  4. Run: the user watches the opening cutscene again (window and phone).

### S1: The slowdown after the upstream merge

- **Measured (run 12 against run 11e, `compare-runs.ps1`)**: world median 93.7 to 125.8 ms (+34%), p95 120
  to 226 ms; "on the GPU" 30.7 to 50.1 ms (+63%); preparing 42.1 to 49.7 ms; copying back 30.6 to 38.8 ms;
  the submitting thread waits for the card 29.2 to 52.1 ms; card busy 97 and 96%; draws the same (4350).
  No pipelines were being made in the last two minutes (`being made 0`), and the frame lines were steady
  at 112 to 130 ms.
- **But**: run 12 is one run of 21 frame lines, the first after the shader cache was rebuilt, and runs
  with unchanged settings spread from 94 to 112 ms (runs 11 to 11e). The block twin did nothing in run 12.
- **Read**: what the merge changed that runs on this card: the translator (PR #324: `getDimensions` is no
  longer reused in `crates/victory-shader/src/emit/bitcode/opt.rs`; small), port 2 sync parts and fallback
  counters (#354), the HUD's memory query (#348), the stack walk (#343), and others listed in the merge
  commit `aaf0f31`.
- **Approach**:
  1. **Run 13**: the same command as run 12 but without `VICTORY_BLOCK_TWIN`, standing still at the same
     place for two minutes. Compare with run 11e and run 12.
  2. Back near 94 to 112 ms: run 12 was the spread or the pipelines being made; S1 is closed.
  3. Still about 125 ms: build the commit before the merge (`aaf0f31^1`, in a git worktree, its own
     `target`), make its shader cache (`victory shaders`), and run it once more at the same place. If that
     is fast, bisect the merge's PRs (one build and one run each; ask the user, each costs a run).
- **Done when**: the cause is known, or the slowdown is shown to be the spread.

### L1: Blurry loading screens

- **What the user sees** (run 11): the loading screens are low resolution.
- **Cause (confirmed: run 8 against run 11)**: `VICTORY_TEXTURE_MAX=512` caps every placed 2D texture,
  also the loading art.
- **Approach**: let the limit apply only to textures of the world, for example not to textures read while
  fewer than 500 draws a frame are made (the menus and loading screens), or not to textures that have no
  levels below the largest one. Check in `resource.rs` `over_cap` and `base_level` what is known when the
  host copy is made.
- **Done when**: the loading screens are sharp again and run 11's frame time and card memory stay the
  same.

### M1: Lucia's mouth does not move

- **What the user sees** (run 11): in the cutscenes the mouth does not move while she talks.
- **Guess**: facial animation is often done in a compute shader; one of the ten compute shaders that are
  dropped on this card (G1, G2) may be it. Check after G1 and G2, or find the pass through the first-bind
  lines in the log around a cutscene.

## 3. The work packages

### A1: Comparing runs

- **State: done.** `scripts\compare-runs.ps1` (also reads a log that is still being written, and counts the
  waits for residency and mapping a second); `scripts\watch-run.ps1` follows a run.
- **Goal**: one command that puts two runs side by side, so every other package can show its gain.
- **Approach**:
  1. Read `victory.log` of each run; take only frame lines with 500 draws or more and `being made 0`.
  2. An optional time window (`-From 21:18:47 -To 21:20:48`), because the user says when they stand
     still.
  3. Per run: median and p95 of ms/frame; median of preparing, on the GPU, copying back, draws, dropped;
     from the lines in section 0: list calls (count, ms), heap pass, card busy, waiting at present, shared
     buffers a second (the difference of `made so far` divided by the time), textures let go a minute,
     private memory, commit.
  4. Output as a table with the difference in percent; differences under 5% grey or marked.
- **Done when**: `scripts\compare-runs.ps1 out\runs\2026-11-26_20-52-51 out\runs\2026-11-26_21-07-44
  -From2 21:18:47 -To2 21:20:48` gives run 3's baseline numbers from section 1.

### A2: Improving the start script

- **State: done.** Checks beforehand, `-Profile`, `world.txt`, the world median in `summary.txt`, and the
  NVIDIA profile. Point 5 (`warm` afterwards) is not done: not needed after C1.
- **Where**: `scripts\play-logged.ps1`.
- **Approach**:
  1. **Checks beforehand** and a clear warning (not a stop) when: commit room under 24 GB, free RAM under
     16 GB, VRAM used by other programs over 1 GB (`nvidia-smi --query-gpu=memory.used`), pagefile smaller
     than 32 GB (`Win32_PageFileUsage`). Name the programs that use the most memory.
  2. **Switch `-Profile <from>,<to>`** that sets `VICTORY_PROFILE=<from>,<to>,2,<run>\profile.txt`
     (seconds after the start; see A3).
  3. **`summary.txt`** separately for menu and world (world = 500 draws or more), with the median of
     ms/frame only over frames with `being made 0`.
  4. **Profile per card**: read the card (`nvidia-smi` or `Win32_VideoController`) and set the NVIDIA
     settings that come out of B2 and B3 as a gain.
  5. Optional afterwards: `victory warm --used` with the same switches (see C1 and C2). That runs no code
     of the game.
- **Done when**: a trial run with a fake process (as in the script's first test, with the game exe replaced
  by a PowerShell process) writes all files correctly.

### A3: What do the threads wait on?

- **Measured**: 1635 ms of thread time for list calls a frame, processor 28%, kernel time about a fifth of
  the process. What exactly waits is unknown.
- **Where**: `crates/victory-loader/src/profile.rs` (`VICTORY_PROFILE=<from>,<to>,<ms>,<file>`, the
  busiest 28 threads, stacks as `module+rva`); `crates/victory-loader/src/stacks.rs` (`VICTORY_STACKS`);
  `crates/victory-loader/src/crash.rs` (`locate`).
- **Approach**:
  1. Set up a run with `-Profile 600,660` (the world, after the intro). The user walks to the same place as
     in run 3 and stands still.
  2. Make the stacks readable: first check whether `crash.rs` already resolves names. If not, write a small
     helper (an `xtask` command or PowerShell with `dbghelp`) that turns `victory.exe+rva` into names
     through `target\diag\victory.pdb`, and `ntdll`/`nvwgf2umx`/`d3d12` through their exports.
  3. Count the tops per kind of thread (the names are in the file, for example `victory-list`):
     `NtWaitForSingleObject`, `NtWaitForAlertByThreadId` or `RtlSleepConditionVariable` (waiting for a
     lock), `NtProtectVirtualMemory` (protections), `NtAllocateVirtualMemory` or the driver
     (`nvwgf2umx.dll`, allocations) and own computation.
  4. Write the top 10 per kind of thread in `out\PROBLEMEN.md` and fill in F5.
- **Done when**: for each kind of thread it is known where more than half of the time goes.

### B1: Pagefile (the user does this)

- **Measured**: commit 41.8 of 41.9 GB during run 3; the pagefile was 10 GB and managed by Windows.
- **Approach**: Settings → System → About → Advanced system settings → Performance → Advanced → Virtual
  memory: fixed 32,768 to 49,152 MB on C:. Restart. A session does not change this itself (a system
  setting).
- **Done when**: the commit limit in `settings.txt` of the next run is 64 GB or more.
- **Note**: this solves the crash threat, not the slowness; free RAM stays at 3 GB (see E1).

### B2: Card memory settings (without code)

- **Measured (run 3)**: render targets 1.6 GB (889 of them), but by default the layer keeps 3 GB free for
  render targets: `VICTORY_CARD_ROOM_FOR_TARGETS_MB`, default 3072 (`crates/victory-gpu/src/resource.rs`,
  `targets_room_kept`, around lines 1805 to 1835). That is about 1.5 GB nobody uses. Besides that, textures
  stop at 90% of the budget (`VICTORY_TEXTURE_ROOM_PERCENT`, around line 1855). Result: 91,212 textures let
  go and 17,344 made again in twenty minutes, and 3511 passes "for lack of room".
- **Approach**, each in a run of its own, compared with run 3 using A1:
  1. `-More @{VICTORY_CARD_ROOM_FOR_TARGETS_MB='1900'}` (run 7: a gain)
  2. on top of that `VICTORY_TEXTURE_ROOM_PERCENT='94'` (run 10 tried 80: worse)
  3. on top of that `VICTORY_LEVELS_ON_DEMAND='1'` (textures only take card memory for the levels the game
     holds; according to `docs/README-fxceless.md` 2.2 to 3.0 GB less; needs tiled resources tier 2, the
     RTX 3070 has tier 3; check the log for `host copies of title textures take the card's memory level by
     level ... on=true`). Run 9: worse, card memory over the budget.
- **Measure**: textures let go and made again a minute, "passes that made none for lack of room", waiting
  slots, ms/frame, and whether there are picture errors (the user looks; `frames\`).
- **Done when**: the winning combination is in A2 (profile per card) and the numbers in `out\PROBLEMEN.md`.

### B3: Thread counts (after A3)

- **Read**: `VICTORY_THIN_THREADS` (default 8, `crates/victory-gpu/src/list/thin.rs` line 308),
  `VICTORY_PIPELINE_WORKERS` (default two thirds of the threads: 10,
  `crates/victory-gpu/src/pipeline/make.rs` `worker_count`), landing with 4 threads (`VICTORY_LAND`).
- **Approach**: only if A3 shows that threads wait for each other (locks), try 4 and 6 list threads; more
  threads do not help as long as the processor is only 28% used.
- **Done when**: measured, and the best value in the profile per card.

### C1: Does the NVIDIA driver's pipeline cache work?

- **State: done.** Yes: the same 300 pipelines took 2 s the second time instead of 62 s (median 8.4 ms
  instead of 102 ms). The queue in run 3 consisted of new pipelines.
- **Measured**: after `victory warm --used` (1846 pipelines, median 407 ms, p90 8.1 s, longest 21.8 s
  each) there were still over 600 in the queue while loading in run 3. 928 came from the layer's own
  library (`host-pipelines.bin`).
- **Read**: `crates/victory-gpu/src/pipeline/known.rs` around line 260: "the pipeline library is not used:
  what is made here is the driver's to keep". So `warm` only fills the driver's cache
  (`%LOCALAPPDATA%\NVIDIA\DXCache`).
- **Approach** (without the game, about 10 minutes):
  1. With a run's switches (run 3's `settings.txt` as the environment):
     `target\diag\victory.exe warm --used --again --limit 300` twice in a row.
  2. Compare the median and p90 of the time per pipeline (the last line of the output).

### C2: `victory warm` writes into the layer's own pipeline library

- **Why**: what comes from `host-pipelines.bin` is there at once (928 in the first minute of run 3).
- **Where**: `apps/victory/src/warm.rs` (the parent starts worker processes, `start_worker` line 166,
  `make` line 230); `crates/victory-gpu/src/pipeline/known.rs` (`make`, around line 266);
  `crates/victory-gpu/src/pipeline/library.rs` (`pipeline` line 518 with `StorePipeline`, `save` line 583,
  `folder`, the file names).
- **Problem**: ten worker processes cannot write into one library file at the same time.
- **Approach (recommended)**: separate library files.
  1. Each worker process opens a library of its own `host-pipelines.warm-<n>.bin` and makes its pipelines
     through `library::pipeline`, so `StorePipeline` records them; save at the end.
  2. The run loads, besides `host-pipelines.bin`, all `host-pipelines.warm-*.bin` as read-only libraries;
     `library::pipeline` tries the main library first, then the others.
  3. With another driver or translator: as for the main library. `library.rs` `open` (around line 463)
     starts with an empty library when the driver refuses the file; do the same for each separate file, and
     use the fingerprint of `known::fingerprint` in the file name.
  4. Clean-up: throw away separate files of another fingerprint.
- **Alternative**: after `warm`, one merge step in one process that loads each pipeline from a separate
  file and stores it in the main library. Simpler for the run, but an extra step.
- **Mind the size**: in run 3 about 80 KB a pipeline; all 83,578 known pipelines would be about 6.7 GB.
  Keep it to `--used`.
- **Measure**: in the run after `warm`: `host pipeline library saved ... loaded=<n>` and "being made" while
  the world loads (run 3: over 600).
- **Done when**: fewer than 50 pipelines are in the queue when the world loads and no draws are dropped for
  missing pipelines after 30 seconds.

### C3: More workers for slow pipelines when nothing waits

- **Measured**: 718 slow pipelines (more than 1 s, 5 s on average) in `slow-pipelines.txt`; run 3's queue
  was only empty after about 7 minutes.
- **Read**: `crates/victory-gpu/src/pipeline/make.rs` around lines 506 to 523: slow pipelines no draw has
  asked for yet get a quarter of the workers (`slow_limit`, here 2 of the 10).
- **Built (first step)**: `VICTORY_PIPELINE_SLOW_WORKERS=<n>` sets the number instead of a quarter (slow
  pipelines are only taken when no draw waits anyway). Measured with 5 of the 10.
- **Possibly next**: when the `requested` queue (pipelines a draw waits for) is empty, all workers on slow
  pipelines; as soon as a draw waits, back to a quarter (a new switch).
- **Measure**: the time from loading the world to `being made 0`; ms/frame in that period.
- **Done when**: the queue is noticeably empty sooner without frames becoming slower.

### D1: Card memory reserves for cards up to 8 GB

- **After B2**: make the winning settings the default for small cards.
- **Where**: `crates/victory-gpu/src/resource.rs` (`targets_room_kept`, `room_percent`,
  `texture_floor_bytes`); `crates/victory-gpu/src/shadow.rs` (`default_card_limits_mb` around line 179:
  8 GB now falls in the same class as 12 GB).
- **Approach**: let the reserve for render targets grow with the render targets there really are (for
  example the highest level seen so far plus 20%), instead of a fixed 3072 MB; keep the switch as an upper
  limit.
- **Done when**: without switches the same gain as B2, and the existing tests green.

### D2: Skip the largest texture level on small cards

- **State: done** with `VICTORY_TEXTURE_MAX=512` (run 11). Side effect: L1.
- **Measured**: 76,621 textures without a place (25 GB of game memory); the card is too small for all of
  it.
- **Read**: the layer can already make a host copy from a later level ("textures from the first level
  viewed", `VICTORY_HELD_LEVELS`, `crates/victory-gpu/src/texture.rs` `upload_from` around line 728 and
  `resource.rs` `first_mip` around line 1259).
- **Exists already** (found 2026-11-26, 23:05): `VICTORY_TEXTURE_MAX=<side>` (`resource.rs` `over_cap`
  around line 1298, used by `base_level`): a placed 2D texture with a larger side gets a host copy from a
  smaller level. Without the switch: 1024, from 92% of the budget 512, from 97% 256. On this card loading
  begins with an empty card, so the first thousands of textures are made at 1024 and the room is already
  taken when the limit goes down.
- **Approach (original, not needed now)**: a new switch (a name like "texture skip levels") with value
  `n`: for textures over a threshold (for example 4 MB) put the first level of the host copy `n` higher;
  views begin at that level. One level saves three quarters of such a texture's bytes.
- **Risk**: a softer picture; the user judges `frames\`.
- **Done when**: no more waiting textures and the picture acceptable.

### E1: Memory policy for 32 GB

- **Measured**: 3.2 GB of RAM free; 1898 windows (8.6 GB) let go in twenty minutes and made again.
- **Read**: `crates/victory-gpu/src/host.rs` `ram_idle_for` (around line 407): with less than 4 GB free the
  layer lets windows go after 5 s without use (10 s normally, 300 s with 12 GB or more free). `ram_band`
  (around line 442) would always give "High" on this PC (working set more than half of the RAM), but is
  only used with `VICTORY_WINDOW_BUDGET_MB`.
- **Approach**:
  1. First measure what the window cycle costs: how many windows a minute are let go and made again (add
     that counter if it does not exist), and the time of copying again.
  2. Try: a lower `VICTORY_WINDOW_KB` (the windows partly overlap: 3168 MB over 2764 MB of game memory);
     giving back the lists' spare buffers sooner (176 of the 262 MB unused).
  3. Only then change the policy, for example hold on longer while the commit room is large (after B1)
     instead of only looking at free RAM.
- **Done when**: fewer let go and made again without private memory rising.

### F1: Small GPU buffers from a pool

- **State: done.** `VICTORY_SHARED_POOL=1` (`crates/victory-gpu/src/pool.rs` `shared`), in the NVIDIA
  profile. A buffer costs 297 µs without and 9.6 µs with the pool; run 4 against run 3: 249 to 211 ms a
  frame, p95 297 to 237 ms. The cause turned out to be waiting for residency and mapping per buffer
  (`host.rs` `resident` and `mapped`). Next: K6.
- **Measured**: the counter `shared buffers made` reached over 1,000,000 in run 3; standing still about
  1400 a second (350 to 560 a frame), about 1.5 KB on average. At the same time about a fifth of the
  process's processor time in the kernel and 6600 page faults a second.
- **Read**: `crates/victory-gpu/src/host.rs` `shared_buffer` (around line 10109) makes its own
  `CreateCommittedResource` each time (custom heap, write-back, L0), makes it resident and maps it. A
  committed resource takes at least 64 KB, also for 1.5 KB. The largest caller is probably the host copy
  of title buffers in `crates/victory-gpu/src/shadow.rs` (around line 5270); further `shadow.rs` around
  375, 492 and 5491. A pool for textures already existed: `crates/victory-gpu/src/pool.rs` (on AMD: 310 µs
  an allocation against 6 µs from a block).

### F2: Patch 2: the missed writers

- **Measured (run 3, up to about 21:25)**: 297,983 view records no patched place reported. The writers
  according to the layer:

  | Writer | Count | What it probably is |
  |---|---|---|
  | `title+0x18849c` | 85,392 | another function of the game that writes records |
  | `0x7fffcfeac26f` (not the game's) | 84,538 | probably `memcpy` in a runtime DLL (`vcruntime140.dll`), called by something other than the game's import |
  | `title+0x4e9b4e2` | 31,511 | another function of the game |
  | `0x7ffef9e80000` (not the game's) | 26,032 | exactly aligned to 64 KB: probably the start of a stub page of the layer itself |
  | `0x7fffcfeac2ca` (not the game's) | 14,337 | see the second row |
  | `title+0x4d9f25f` | 13,451 | inside the table filler `+0x4d9efd0`, past the three patched loops: probably a fourth store |

- **Read**: `crates/victory-loader/src/descriptor_sites.rs` (the six places, with byte windows);
  `crates/victory-gpu/src/port_descriptors.rs` (`import` for `memcpy`/`memmove` around line 344, only for
  the game's import; `faulted` around 214; the fallback and the warning around 300 to 331).
- **Result of disassembling (2026-11-26, 22:00)**: the writers in the table are not reliable. The layer
  names the last write fault in the same 64 KB block, not who wrote the record.
  - `+0x4d9f25f` is in a function (`+0x4d9f200`) that reserves `n` bytes from the frame allocator
    (`+0x4d9f3e0`), copies data into it (128 bytes with four `vmovups`, other sizes through the game's own
    `memcpy` at `+0x5f40560`, not an import) and then makes a raw buffer view of it through device method
    `0x230` (`descriptor::create_placed_srv`) (format `0x27`, flag RAW). That is buffer data in the heap's
    memory, not descriptor records of the tables.
  - `+0x18849c` and `+0x4e9b4e2` write nodes of the allocator (a free list), not records.
  - Consequence: the six patches probably miss less than the number says. The fallback makes such data
    that looks like a view record into a view anyway ("made now").
- **New approach**:
  1. First be sure what is missed: for a missed record, also check whether the place lies within a piece
     the game handed out as a buffer through `create_placed_srv` (the layer knows those addresses). If so:
     it is data; count it separately and skip making it.
  2. If real missed records remain after that: a fault handler that keeps the instruction at the first
     write fault on a slot (not per 64 KB block), and disassemble those places.
- **Measure**: "view records no store told of" a frame (run 3: 262), the fallback's time ("9.01 ms sorting
  out"), the heap pass.
- **Done when**: fewer than 10% of the current missed records remain.

### F3: The heap pass

- **Measured**: 52 ms a frame (median, standing still), during the intro up to 121 ms, of which up to
  115 ms waited for at the lists' close. After F1: 29 ms.
- **Read**: `crates/victory-gpu/src/host/aside.rs` (the pass over the heap's buffer views, on a thread of
  its own beside the recording); the line is written in `host.rs` around line 7910; the work itself is in
  `crates/victory-gpu/src/draw.rs`.
- **Approach**: after F2, measure again first. Then: let the pass only look at slots marked since the last
  time (patch 2 gives that list), or spread the pass over several threads.
- **Done when**: the heap pass under 10 ms a frame and "waited for at the lists' close" nearly zero.

### F4: Patch 5 on a heap of 1,000,000

- **Measured**: patch 5 (`VICTORY_PORT_CBV`) does nothing here: 0 constant buffers in place, 9780 a frame
  "not on 16 bytes" and 1100 "not in place" copied; `raw_twins=false`.
- **Read**: `crates/victory-gpu/src/descriptor/host.rs` around lines 1520 to 1606: raw twins need a heap of
  2^22; NVIDIA takes 1,000,000 (`PORTABLE_VIEWS`). The game has 1,245,184 slots; 737,855 fit (1,000,000
  minus the zero slot minus 2^18 dynamic ones). In run 3 the warning `title slot past the host heap` did
  not appear, so no draw used a slot above that.
- **Approach**:
  1. Find NVIDIA's real limit: `CreateDescriptorHeap` with a binary search between 1,000,000 and 2^21 (in
     `probe_view_limit`).
  2. Design twins for only the slots with a constant buffer: a compact area behind the dynamic slots plus a
     small table from slot to twin, which the translated shader reads. That touches the translator
     (`crates/victory-shader/src/emit/lower.rs` `constants_raw` around line 7400 and `shader.rs` around 191
     to 215), so rule 6 from section 0 applies.
  3. Until that works: measure whether `VICTORY_PORT_CBV` off on NVIDIA makes a difference. It costs a cold
     cache, so do it together with another package that changes the translation (G1).
- **Done when**: "read by the card in place" larger than zero and the copies a frame much lower.

### F5: What the profile points at further

Fill in after A3. Candidates already known: changing memory protection (12.8 ms a frame, "changing
protections"), the 6600 page faults a second of the write guard (`VICTORY_PORT_GUARD`), the 8910 tables a
frame that are made again, and the 174 ms the game waits at present.

### G1: The three compute shaders for waves of 64

- **Measured**: `17af85f170e66f30`, `477b52e73ddeb6f2` and `8b437ab61d8008fe`: "a lane mask exchanged where
  not every lane runs is not supported"; each is dropped once a frame.
- **Read**: `crates/victory-shader/src/emit/lower.rs` around lines 4085 to 4105: on a card with waves of 32
  (NVIDIA) a console wave of 64 is run in two halves; a ballot that has to be exchanged between the halves
  where not every lane takes part is refused. `crates/victory-shader/src/emit/mod.rs` around lines 495 to
  510: the fallback form with local waves (`VICTORY_WAVE_LOCAL`, on by default) is tried and apparently
  fails here too.
- **Approach**:
  1. Look up the shaders: `victory translate C:\Games\CTA6-CL\shaders.rpf --list` with
     `VICTORY_EMIT_DUMP=<folder outside the repo>`; which form fails where, and why the local form fails.
  2. Find out which pass it is: a frame capture (`VICTORY_RECORD`, `docs/replay.md`) and
     `victory replay --timing detailed` names pipelines; or the `first bind` lines in the log.
  3. Options, in order of risk: (a) if the ballot is only counted or used as a first bit, allow the local
     form; (b) do the exchange through groupshared and a barrier for all threads of the group, with the
     lanes that do not take part as "not active" in the bits; (c) last: the program as one wave of 32 with
     double loops.
  4. Add a test next to `crates/victory-shader/src/emit/wave64_tests.rs`.
- **Done when**: the three translate, the tests are green and the picture at that place is not worse.

### G2: The seven refused compute pipelines

- **Measured**: `host pipeline refused error=The parameter is incorrect. (0x80070057)` for
  `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`,
  `6f225b641c5b0708`, `926c46bab3b86bd6`.
- **Read**: `crates/victory-gpu/src/pipeline/host.rs` around lines 621 to 633.
- **Approach**:
  1. `victory translate C:\Games\CTA6-CL\shaders.rpf --validate --pipelines --list` with
     `VICTORY_D3D12_DEBUG=1`: the D3D12 debug layer says why.
  2. Likely causes on NVIDIA: a `WaveSize(64)` attribute (`lower.rs` around line 1844 says NVIDIA refuses
     it), more than 32 KB of groupshared (the console has 64 KB of LDS), or a root signature that does not
     fit.
  3. For each cause a form NVIDIA does take; LDS over 32 KB is the hardest.
- **Done when**: each of the seven has a pipeline, or a recorded reason with a follow-up plan.

### G3: Device methods `0x1c8` and `0x218`

- **Measured**: in run 3 at least 16,384 calls of `0x1c8` and 2048 of `0x218`; each time "the title goes
  without this pipeline". This holds on every card, not only on NVIDIA.
- **Read**: `crates/victory-gpu/src/device.rs` around lines 349 to 400 (`unknown_pipeline`), in the table
  at lines 452 and 455. The game calls them from `title+0x2477578` and `title+0x24800d5` with
  `(this, description, interface id, out)` and asks for an `ID3D12PipelineState`. The first calls log the
  words of the description.
- **Approach**: take the description apart (the logged words in `victory.log`, the calling code with
  `dumpbin /disasm`), compare with what is known of D3D12 on Xbox (pipeline state streams,
  `CreatePipelineState` with subobjects); write the method with the existing pipeline paths
  (`pipeline::create_compute_x`, the mesh pipelines). Talk to the user first: large, and possibly already
  solved in upstream VIctory (see `docs/findings.md`, "The other repositories").
- **Done when**: the calls give a pipeline and the warning disappears.

### G4: Small correctness warnings

| Warning (run 3) | Count | Where | What to do |
|---|---|---|---|
| `placed unordered texture view not mirrored (null: writes through it are lost)` | 15 | `crates/victory-gpu/src/descriptor/host.rs` | See V1 |
| `a texture copied back could not be tiled e=Unsupported` | 1 | `crates/victory-gpu/src/texback.rs` around line 234 | Which format; extend the detiler (`victory-formats`) |
| `a texture picked by index changed after its upload with nothing to tell of it` | 200 | `crates/victory-gpu/src/draw.rs` | Which writer this misses |
| `unordered buffer view not on an element of its host copy` and `buffer view not on an element` | 2 | `descriptor/host.rs` | Low |
| `a GPU address above 40 bits` | 1 | `resource.rs` | Low |
| `method not implemented object="command queue" slot=0xb8 caller="+0x24900a5"` (run 12, just before the game closed) | 1 | `crates/victory-gpu/src/queue.rs` | Look at what the game passes; probably part of shutting down |
| `method not implemented object="pipeline state" slot=0x58` and `object="command list" slot=0x1a8` (run 12, while loading) | 1 each | `object.rs`, `list.rs` | Find out what they are; check older runs' logs for them |

### H1: PS4 and PS5 controller directly

- **Why**: the layer only reads XInput (`crates/victory-hle/src/modules/gameinput.rs` around line 1189); now
  "DS4Windows Nexus" from an unknown publisher is needed.
- **Approach**: read the DualShock 4 (`VID_054C`, `PID_05C4`/`09CC`) and DualSense (`PID_0CE6`) as HID
  (`hidapi` or `Windows.Gaming.Input`), translate to the game's pad state, and only use it when there is no
  XInput pad.
- **Done when**: the controller works without an extra program (the user tests).

---

## 4. What is needed from the user

- **Starting the game** for each run, with the command the session sets up, and saying when you stand
  still. Always use the same place (the first place after the intro, as in runs 3 to 5).
- **Keeping the game off** while a session runs `victory replay`.
- **Judging the picture** for V1, L1, D2, G1 and T1.
- **Permission** before anything is committed or pushed. The user pushes.

## 5. Next three steps

1. **Run 13 (S1)**: no code change, no extra switches; the shader cache is already rebuilt and the
   pipelines are in the library since run 12:
   `scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe`. Stand still at the usual
   place for two minutes, then compare with run 11e and run 12.
2. **V1, find the address**: the diagnostic logging and the level fix from V1 "Next", then a run in which
   the user watches the opening cutscene.
3. **K6** (the profile's settings on by default for cards up to 8 GB) and **L1** (sharp loading screens).
