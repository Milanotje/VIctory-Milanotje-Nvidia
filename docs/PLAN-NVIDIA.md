# Plan: VIctory on NVIDIA (RTX 3070, 8 GB)

Updated on 2026-11-27 after twelve runs, a frame capture and the merge of upstream (Belobug/VIctory-Belobug-AMD
`a-publier`, 4eb6cfd). Each work package (WP) is written so that a new Claude Opus session can carry it out
on its own: why, what was measured, where it is in the code, the approach, the cost and when it is done.

The PC: Ryzen 7 5800X (8 cores, 16 threads), 32 GB RAM, pagefile 32 to 48 GB, GeForce RTX 3070 8 GB
(driver 621.40), 1080p, Windows 11. The fork was developed on an i9-12900K with 64 GB and a Radeon
RX 7900 XTX (24 GB), where it reaches about 45 ms a frame (22 fps).

Each fact says whether it was **measured** (in a run here), **read** (in the code) or is a **guess**.
Code is named by file and function (search for `fn <name>`); line numbers move with every merge.
Raw data: `out\runs\<time>\`. Findings per run: `out\PROBLEMEN.md` (git-ignored, local only, in Dutch).

Contents: 0 rules · 1 at a glance · 2 the runs · 3 backlog · 4 open work packages · 5 done · 6 reference.

---

## 0. Rules for every session that works on this

### How to give a work package to Opus

Open a new session in this folder and paste:

> Read `docs/PLAN-NVIDIA.md`, sections 0 and 1 and work package **<ID>**, and carry out that work
> package. Keep to the rules in section 0. Also read `out/PROBLEMEN.md` for the context of the runs. If
> you need a run, set everything up and ask me to start the game; never start it yourself.

### Rules

1. **The user starts the game.** `C:\Games\CTA6-CL\game_scarlett_master.exe` is an unsigned download of
   unknown origin. A session never runs that exe (so not `victory run ... --execute` or
   `scripts\play*.ps1`). Allowed, because no code of the game runs: `victory config`, `inspect`,
   `shaders`, `translate`, `warm`, `replay` and `run` without `--execute`. Set up a run (command,
   switches, what the user has to do) and read the logs afterwards.
2. **`victory replay` has reset the video driver every time on this card** (K2): ask the user before each
   attempt, with the game off.
3. **Building**: `cargo build --locked --profile diag -p victory --features diagnostics`
   (output `target\diag\victory.exe`, about 1 minute). Do not build or compute heavily while the user is
   measuring: it changes the timings.
4. **Test before every commit**: `cargo test --workspace` (needs no game files; the test
   `xtask switches::documented_switches_are_read` fails when a document names a `VICTORY_...` switch the
   code does not read) and `cargo xtask policy` (the asset policy, `docs/asset-policy.md`).
   **Nothing of the game is ever committed**; short byte patterns as in
   `crates/victory-loader/src/descriptor_sites.rs` only where `docs/asset-policy.md` allows them.
5. **One change per run**, the same place in the game (the first place after the intro), two minutes
   standing still. Compare with `scripts\compare-runs.ps1`. Runs with unchanged settings spread from 94 to
   112 ms (runs 11 to 11e): **a difference counts only beyond that spread**, or after a second run.
6. **New behaviour behind a switch** `VICTORY_...`, off by default at first, with a comment where it is
   read (this repo's convention). When a run shows a gain: put it in the NVIDIA profile of
   `scripts\play-logged.ps1`; after a second confirming run, on by default in the code (K6).
7. **Switches that change how shaders are translated** must be in the shader cache's key
   (`crates/victory-gpu/src/shader_cache.rs`). Such a change makes the shader cache and the pipeline
   library cold (the names in the library contain the shader bytes). Bundle such changes.
8. **After a merge or a change of the translator** (`TRANSLATOR_VERSION` in
   `crates/victory-shader/src/lib.rs`, or a switch from rule 7): run
   `target\diag\victory.exe shaders C:\Games\CTA6-CL\shaders.rpf` (about 3 minutes; 25,694 shaders, 195
   of which do not translate) before the next run. That run makes the pipelines again, so its timing does
   not count; compare the run after it.
9. **Git**: the user works on the branch `a-publier`; do not make a new branch unless asked. Name and
   email are set for this repo. One commit per work package, with the measurement in the message; commit
   only when the user asks; **the user pushes**. In Windows PowerShell `git commit -F -` does not work:
   write the message to a file and use `-F <file>`. Everything on GitHub is in English.
10. **Upstream** is the remote `upstream` (`https://github.com/Belobug/VIctory-Belobug-AMD`, branch
    `a-publier`): to sync, `git fetch upstream`, `git merge --no-ff upstream/a-publier`, test, then rule 8.
11. Caches are in `%LOCALAPPDATA%\victory\cache\` (`shaders`, `pipelines`, `images`); the config in
    `victory.toml` (git-ignored, points to `C:\Games\CTA6-CL`). The frame capture is in
    `C:\victory-capture\capture-1`.

### How the user starts a run

```powershell
scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe
```

The NVIDIA profile in the script turns on what measured as a gain: `VICTORY_SHARED_POOL=1`,
`VICTORY_PIPELINE_SLOW_WORKERS=5`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`
and `VICTORY_TEXTURE_MAX=512`. Extra switches with `-More @{NAME='value'}`; `-NoCardProfile` turns the
profile off; `-Profile <from>,<to>` turns the profiler on (seconds after the start); `-CaptureWorld`
keeps pictures of world frames. The script warns beforehand when memory or card memory is tight.

A session follows the run with `scripts\watch-run.ps1` (through the Monitor tool): it reports the start,
each new kind of warning, the state every two minutes and the summary at the end.

---

## 1. At a glance

### Where it stands

- **Best measured**: about 94 to 112 ms a frame in the world, standing still (9 to 10.7 fps), with the
  NVIDIA profile (runs 11 to 11e). Run 3, before any of this work: 249 ms.
- **The frame** (run 11e, medians): about 42 ms preparing on the processor, 31 ms on the GPU, 31 ms copying
  back; the card is 96 to 97% busy, card memory about 7.3 GB of a 7.1 GB budget.
- **After the upstream merge** (run 12): 126 ms, with 50 ms on the GPU. One run; S1 checks it.

### What the user sees that is wrong

| What | WP | State |
|---|---|---|
| The phone's screen and the window in the opening cutscene are black | V1 | the fix exists but does not act yet |
| Loading screens are low resolution | L1 | cause known (`VICTORY_TEXTURE_MAX=512`) |
| Lucia's mouth does not move in cutscenes | M1 | guess: a dropped compute shader |
| After loading, the world is black or half there for a long time | T1 | partly better since run 11 |
| Low frame rate (about 10 fps) | S1, K3, K5, K6, F3 | the card is the limit |

### Next three steps

1. **Run 13 (S1)**: no code change, no extra switches:
   `scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe`. Stand still at the usual
   place for two minutes; compare with runs 11e and 12.
2. **V1, find the address**: diagnostic logging and the level fix (V1, "Next"), then a run in which the
   user watches the opening cutscene.
3. **K6** (the profile on by default for cards up to 8 GB) and **L1** (sharp loading screens).

---

## 2. The runs

Local times (UTC+1), as in the folder names under `out\runs\`. "World" is the median ms a frame over
frame lines with 500 draws or more and `being made 0`, standing still unless said otherwise.

| Run | Folder | What changed | World | Learned |
|---|---|---|---|---|
| 1 | `2026-11-26_20-37-44` | - | not loaded | menus 30 fps |
| 2 | `2026-11-26_20-52-51` | - | black, 0.6 to 3.5 fps | over 1300 pipelines in the queue |
| 3 | `2026-11-26_21-07-44` | `victory warm --used` beforehand | **249 ms**, p95 297 | the baseline; commit 41.8 of 41.9 GB |
| 4 | `2026-11-26_21-54-34` | `VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5` | **211 ms**, p95 237 | waiting for residency and mapping was the cost (F1) |
| 5 | `2026-11-26_22-12-08` | after a restart, pagefile 32 to 48 GB; frame capture | 166 to 191 ms | capture `C:\victory-capture\capture-1` (K1) |
| 6 | `2026-11-26_22-26-51` | (by mistake the same as run 5) | 170 ms, p95 181 | confirms run 5 |
| 7 | `2026-11-26_22-33-26` | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` | 165 ms, p95 188 | no more passes without room |
| 8 | `2026-11-26_22-41-09` | `VICTORY_CARD_BUFFERS_MIN_MB=1` | **100 ms**, p95 102 | the card read the game's buffers over PCIe; card 110 to 56 ms; card memory over the budget |
| 9 | `2026-11-26_22-50-53` | `VICTORY_LEVELS_ON_DEMAND=1` | 2 to 3 fps | **worse**: card memory 8.7 GB against 6.9 GB, textures missing; do not use |
| 10 | `2026-11-26_22-56-57` | `VICTORY_TEXTURE_ROOM_PERCENT=80` | 100 ms | **worse**: room and characters black; do not use |
| 11 | `2026-11-26_23-03-27` | `VICTORY_TEXTURE_MAX=512` | **97 ms**, p95 104 | textures load, none let go; loading screens blurry (L1) |
| 11b to 11e | `23-28-17`, `23-38-29`, `00-23-33`, `00-28-15` | the same as run 11 (to look at the cutscene) | 108, 112, -, **93.7 ms** | the spread with unchanged settings: **94 to 112 ms**; phone black, mouth still (M1) |
| 12 | `2026-11-27_01-27-42` | after the upstream merge (shader cache rebuilt); `VICTORY_BLOCK_TWIN=1` | **125.8 ms**, p95 226 (21 lines) | **slower** (S1); the block twin never acted (V1) |

---

## 3. Backlog, in order

Cost: a rough guess of the session's work plus the runs the user must do.

| # | ID | Work package | Why now | Cost | Depends on |
|---|---|---|---|---|---|
| 1 | **S1** | The slowdown after the upstream merge | every timing after it depends on it | 1 run; maybe 2 builds and 2 runs | - |
| 2 | **V1** | Black glass and phone: find the views' address | what the user sees most | small code, 1 or 2 runs | - |
| 3 | **K6** | The profile's settings on by default for small cards, pool blocks in the memory line | no switches needed for other users of this fork | small code, 1 run | S1 |
| 4 | **L1** | Sharp loading screens with the texture limit | visible, cause known | small to medium code, 1 run | - |
| 5 | **T1** | The black start: the texture queue while loading | visible | medium code, 1 or 2 runs | - |
| 6 | **K3** | Step 2: `VICTORY_CARD_BUFFERS_MB`, then a class for 8 GB cards in code | the card is the limit | 1 or 2 runs, small code | K6 |
| 7 | **G2** | The seven refused compute pipelines | possibly M1, correctness | medium, no run to find the cause | - |
| 8 | **G1** | The three shaders for waves of 64 | possibly M1, correctness | large (translator; cold cache) | - |
| 9 | **M1** | Lucia's mouth | visible | after G1 and G2 | G1, G2 |
| 10 | **K2** | Why the replay resets the driver | unlocks K5 and cheap measuring | medium; each attempt a driver reset | user's permission |
| 11 | **K5** | The most expensive shaders | the card is the limit | large | K2 |
| 12 | **F3** | The heap pass (24 ms a frame) | processor time | medium | F2 |
| 13 | **F2** | Patch 2: what is really missed | feeds F3 | medium | - |
| 14 | **D1** | Render target reserve that follows use | small cards in general | small | K6 |
| 15 | **E1** | Memory policy for 32 GB | windows let go and made again | medium | - |
| 16 | **A3** | Profile run: what threads wait on | less urgent since F1 | 1 run, a helper | - |
| 17 | **F4** | Patch 5 on a heap of 1,000,000 | constant buffer copies | large (translator) | G1 |
| 18 | **G3** | Device methods `0x1c8` and `0x218` | missing pipelines on every card | large; talk to the user | - |
| 19 | **G4** | Small correctness warnings | tidiness | small each | - |
| 20 | **B3** | Thread counts | only if A3 shows locks | runs | A3 |
| 21 | **C2** | `victory warm` into the layer's own library | low since C1 | medium | - |
| 22 | **H1** | PS4 and PS5 controllers without DS4Windows | convenience | medium | - |

---

## 4. Open work packages

### S1: The slowdown after the upstream merge

- **Measured (run 12 against run 11e, `compare-runs.ps1`)**: world median 93.7 to 125.8 ms (+34%), p95 120
  to 226 ms; "on the GPU" 30.7 to 50.1 ms (+63%); preparing 42.1 to 49.7 ms; copying back 30.6 to 38.8 ms;
  the submitting thread waits for the card 29.2 to 52.1 ms; card busy 97 and 96%; draws the same (4350).
  No pipelines were being made in the last two minutes, and the frame lines were steady at 112 to 130 ms.
- **But**: one run of 21 frame lines, the first after the shader cache was rebuilt, while unchanged runs
  spread from 94 to 112 ms. The block twin did nothing in run 12 (no twin was made).
- **Read**: what the merge changed that runs on this card: the translator (PR #324: `getDimensions` is no
  longer reused, `crates/victory-shader/src/emit/bitcode/opt.rs`; small), port 2 sync parts and fallback
  counters (#354), the HUD's memory query (#348), the stack walk (#343), and the others listed in the merge
  commit `aaf0f31`.
- **Approach**:
  1. **Run 13**: the profile alone, no `VICTORY_BLOCK_TWIN`, standing still at the usual place for two
     minutes. Compare with runs 11e and 12.
  2. Back within 94 to 112 ms: run 12 was the spread or the new pipelines; S1 is closed.
  3. Still about 125 ms: build the commit before the merge (`aaf0f31^1`) in a git worktree with its own
     `target`, make its shader cache, and have the user run it once at the same place. If that is fast,
     bisect the merge's PRs (one build and one run each; ask the user first).
- **Done when**: the cause is known and fixed or switched off, or the slowdown is shown to be the spread.

### V1: Black glass and black screens

- **What the user sees**: in the opening cutscene the window is black in the shot from outside looking in
  (at Lucia), and her phone's screen is black. Not specific to NVIDIA.
- **Measured**: in every run the warning `placed unordered texture view not mirrored (null: writes through
  it are lost)`, for BC1/BC7 textures (formats 71, 72, 98, 99) from 32x128 to 1024x1024. The textures'
  descriptions: word 11 is the layout (261, an Xbox layout) and word 12 the flags (`0x300000`, no render
  target or UAV bit), so `resource.rs` `fills` is true and the host copy is filled from the game's memory.
- **Cause (read)**: on the console a shader compresses something to BC and writes the blocks through a UAV
  with a BC format straight into the shared memory. `descriptor/host.rs` `make` (at `View::Placed`) makes
  such a view null, so the writes are lost, the game's memory stays empty and the host copy shows black.
  D3D12 has no UAV on BC formats, so the view cannot point at the host copy.
- **Built (2026-11-27, commit `822f028`)**: `crates/victory-gpu/src/blocktwin.rs` behind
  `VICTORY_BLOCK_TWIN=1` (off by default). A **block twin** per texture: a UINT texture the size in blocks
  (`R32G32_UINT` for BC1/BC4, `R32G32B32A32_UINT` for BC2/3/5/6/7) with unordered access.
  `descriptor/host.rs` `block_twin_view` recognises the view and `make` puts the UAV on the twin; `draw.rs`
  `readable` marks the written level, and before a shader view of the texture `blocktwin::flush` copies the
  written levels into the BC host copy (`CopyTextureRegion`, BC and UINT of the same block size) and marks
  it host-written (`texture.rs` `host_written`, so `upload_from` leaves it); `texture.rs` `forget` cleans up.
  The test `blocktwin::tests::blocks_go_from_the_twin_into_the_compressed_texture` (BC1 and BC7, level 1 of
  2) passes byte for byte on the RTX 3070.
- **Run 12**: the phone stayed black; `blocktwin.rs` logged nothing; no twin was made. **Measured**: the
  warning came more than 4096 times, **every time with `address=0x0`**, and the view words were always
  `[<format>, 4, 5768, 0, 0, 15, 0, 0, 0, 0]`: the shape of a shader resource view (5768 = `0x1688`, the
  default component mapping; word 4 the first level, word 5 the number of levels, as `placed_texture`
  reads them), not of a D3D12 UAV description. So:
  1. `block_twin_view` reads the level through `uav_desc` from word 2 (`MipSlice` = 5768): wrong. The
     level is probably word 4.
  2. `crate::resource::texture_at(0, ...)` finds nothing. **Where the real address comes from is
     unknown.** Guesses: the game makes the descriptor once as a template (method `0x238`, `descriptor.rs`
     `create_placed_uav`) and writes the address into its copy in the heap itself, which renderer port 2
     sees as a view record (`descriptor.rs` `placed_of`: shape plus address); or the address is in words 12
     to 15 (the warning prints only words 0 to 11).
- **Next**:
  1. Log, for the first such views: all 16 description words, the handle, the caller (`crash.rs`
     `locate`) in `create_placed_uav`; in `make`, whether the view came from `create_placed_uav` or from a
     record (`placed_of`), with its address. Behind `VICTORY_BLOCK_TWIN`, so normal runs stay quiet.
  2. Run 14 (the user watches the opening cutscene). Read whether the same slots get an address later
     (port 2's "view record ... made now" lines name slots and writers; 33 such lines in run 12).
  3. Fix `block_twin_view`: the level from word 4, the address from where step 2 shows; a test with the
     real layout `[71, 4, 5768, 0, <level>, 15, ...]` next to the existing one.
  4. Run 15: the user judges the window and the phone. If the game's processor reads these textures too,
     writing back is needed (`texback.rs`, `VICTORY_TEXTURE_BACK`).
- **Risk**: mistakes in barriers or formats can hang the card (a driver reset); test without the game
  first.
- **Done when**: the glass and the phone in the cutscene show something, and the warning disappears or is
  only given for textures nobody reads.

### K6: The profile's settings on by default

- **Why**: every setting in the NVIDIA profile measured as a gain (runs 4, 7, 8, 11) and the pool ran
  without problems in every run since run 4. Now only `play-logged.ps1` turns them on.
- **Where**: `crates/victory-gpu/src/pool.rs` (`VICTORY_SHARED_POOL`), `pipeline/make.rs` `slow_limit`,
  `resource.rs` `targets_room_kept` and `over_cap`, `shadow.rs` `default_card_limits_mb` (8 GB now falls
  in the same class as 12 GB).
- **Approach**:
  1. The pool on by default (or on NVIDIA), with `=0` to turn it off.
  2. A class for cards up to 8 GB in `default_card_limits_mb`: buffers from 1 MB; a render target reserve
     of 1900 MB; a texture limit of 512 (after L1, for the world only). Keep the switches as overrides.
  3. The pool's blocks in the memory line (`copystat.rs`, next to "memory in blocks"): in run 4 private
     memory was about 1 GB higher than in run 3, and it is not known how much of that is the pool.
  4. Empty the profile in `play-logged.ps1` (keep the mechanism), update README.
  5. One run with `-NoCardProfile`: the same timing as the profile.
- **Done when**: without switches the same timing as run 11e/13, and the tests green.

### L1: Blurry loading screens

- **What the user sees** (run 11 on): the loading screens are low resolution.
- **Cause (confirmed: run 8 against run 11)**: `VICTORY_TEXTURE_MAX=512` caps every placed 2D texture,
  also the loading art. **Read**: `resource.rs` `over_cap`, used by `base_level`: a placed 2D texture with a
  larger side gets a host copy from a smaller level. Without the switch the limit is 1024, from 92% of the
  budget 512, from 97% 256; but this card starts loading with an empty card, so the first thousands of
  textures were made at 1024 and the room was gone when the limit went down.
- **Approach**, in order of simplicity:
  1. Exempt textures with one level (loading art and UI usually have no smaller levels; world textures
     do): measure first how many of the capped textures have one level (log the level count in `over_cap`
     for a while).
  2. Or: no limit while frames have fewer than 500 draws (menus and loading), and a limit once the world
     draws; textures made earlier keep their size.
  3. Or: the limit only when card memory is above a share of the budget, with that share lower on cards up
     to 8 GB (the existing 92% is too late here).
- **Done when**: the loading screens are sharp and the timing and card memory stay as in run 11e/13.

### T1: The black start: the texture queue while loading

- **What the user sees**: after loading, everything is black or half there for a long time, and some
  things do not load at all. Better since run 11 (textures load), but the start is still slow.
- **Measured (run 5)**: not the pipelines (`being made 0` from the first world frame). The "textures picked
  by index" queue at 22:13:30: 26,629 slots, 13,016 "due" (the oldest 71 frames old) and 11,031 "waiting for
  their memory"; at 22:16, 5674 still waiting. Each frame 10 to 173 MB of textures went to the card against
  a budget of 192 MB: the budget is not the limit. At 0.5 to 4.9 fps few frames go by each second.
- **Read**: `draw.rs` `heap_textures`: a budget in bytes each frame (`staging_budget_per_frame`: 192 MiB for
  a budget between 6 and 12 GiB; `VICTORY_TEXTURE_STAGE_MB` sets it), the most recently written slots
  first, at most 4096 a pass, and none when `resource::room` says the card is full. A texture whose memory
  is not yet mapped is looked at again after 1, 2, 4 ... frames, at most about a second.
- **Approach**:
  1. Measure the queue again in run 13 (the line "textures picked by index, the queue"), from loading the
     world on, now that the card has room.
  2. Count per second instead of per frame: MB to the card and passes without room a second.
  3. While loading (low frame rate), let the budget apply per time instead of per frame, so 1 fps does not
     starve the queue; textures that this frame's draws read before the rest.
  4. "waiting for their memory" is the game's own streaming (the layer's DirectStorage workers,
     `crates/victory-hle/src/modules/dstorage.rs`, 16 workers): measure how long a texture waits for its
     memory.
- **Done when**: from loading the world, fewer than 1000 textures "due" within 30 seconds, and no black
  picture after loading.

### K3: The game's buffers in card memory, step 2

- **Step 1 done (run 8)**: `VICTORY_CARD_BUFFERS_MIN_MB=1` (as on the 24 GB card): 165 to 100 ms. **Read**:
  `shadow.rs` `default_card_limits_mb`, the class for cards up to 12 GB: buffers from 16 MB, up to 512 MB
  together; on the 24 GB card from 1 MB, up to about 6 GB.
- **Next**: on top of the profile `VICTORY_CARD_BUFFERS_MB=1024`, compared with run 13. Measure ms/frame,
  card busy, "on the GPU", the processor's snapshots, card memory and textures let go (more buffers on the
  card means less room for textures).
- **Then**: the values that win into the 8 GB class (K6).

### G2: The seven refused compute pipelines

- **Measured (every run)**: `host pipeline refused error=The parameter is incorrect. (0x80070057)` for
  `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`,
  `6f225b641c5b0708`, `926c46bab3b86bd6`.
- **Read**: `crates/victory-gpu/src/pipeline/host.rs` (where "host pipeline refused" is logged).
- **Approach**:
  1. `victory translate C:\Games\CTA6-CL\shaders.rpf --validate --pipelines --list` with
     `VICTORY_D3D12_DEBUG=1`: the D3D12 debug layer says why.
  2. Likely causes on NVIDIA: a `WaveSize(64)` attribute (`lower.rs` says NVIDIA refuses it), more than
     32 KB of groupshared (the console has 64 KB of LDS), or a root signature that does not fit.
  3. For each cause a form NVIDIA does take; LDS over 32 KB is the hardest.
- **Done when**: each of the seven has a pipeline, or a recorded reason with a follow-up plan.

### G1: The three compute shaders for waves of 64

- **Measured (every run)**: `17af85f170e66f30`, `477b52e73ddeb6f2` and `8b437ab61d8008fe`: "a lane mask
  exchanged where not every lane runs is not supported"; each is dropped once a frame.
- **Read**: `crates/victory-shader/src/emit/lower.rs` (search for that message): on a card with waves of
  32 (NVIDIA) a console wave of 64 runs in two halves; a ballot that has to be exchanged between the halves
  where not every lane takes part is refused. `emit/mod.rs`: the fallback form with local waves
  (`VICTORY_WAVE_LOCAL`, on by default) is tried and apparently fails here too.
- **Approach**:
  1. Look up the shaders: `victory translate C:\Games\CTA6-CL\shaders.rpf --list` with
     `VICTORY_EMIT_DUMP=<folder outside the repo>`; which form fails where, and why the local form fails.
  2. Find out which pass it is: the `first bind` lines in the log, or a frame capture.
  3. Options, in order of risk: (a) if the ballot is only counted or used as a first bit, allow the local
     form; (b) the exchange through groupshared and a barrier for all threads of the group, with the lanes
     that do not take part as "not active"; (c) the program as one wave of 32 with double loops.
  4. A test next to `crates/victory-shader/src/emit/wave64_tests.rs`. Rule 7 and 8 apply.
- **Done when**: the three translate, the tests are green and the picture at that place is not worse.

### M1: Lucia's mouth does not move

- **What the user sees** (run 11 on): in the cutscenes the mouth does not move while she talks.
- **Guess**: facial animation is often a compute pass (skinning or blend shapes); one of the ten compute
  shaders dropped on this card (G1, G2) may be it. Check after G1 and G2. Before that: compare the log's
  `first bind` lines around a cutscene with the ten hashes, and ask whether the mouth moves on AMD (the
  upstream reports in README).

### K2: Why the replay resets the driver

- **Measured (2026-11-26, 22:20 to 22:35)**: `victory replay C:\victory-capture\capture-1` hung twice with
  `DXGI_ERROR_DEVICE_HUNG` (0x887A0006): the baseline after 223 s (the capture came from disk), the
  experiment `--buffers vram` after 8 s. `--loops 1 --breadcrumbs` hung after 8 s, without a log line and
  without a breadcrumb report. The Windows event log shows three video driver resets (`nvlddmkm`, event
  153). `--flow 0..2` (makes no device) reads the capture without an error. The game itself never hung.
- **Guesses**: the replay is only tested with a capture from an AMD card
  (`crates/victory-gpu/src/replay/wire.rs`), or the capture holds something the replay does not take over
  (`notes.txt`: 3645 heaps opened from existing memory, a resource that disappeared when the frame began,
  50 times `Barrier`).
- **Approach** (each attempt with the card is a driver reset: ask the user first):
  1. Without the card: `--flow` for the first lists, and in `crates/victory-gpu/src/replay/play.rs` what
     goes to the card before the first list. Why no line appeared with `--breadcrumbs` and
     `VICTORY_LOG=info`.
  2. Narrow it down with `--loops 1 --only 0..0` and `--until <list>:<command>`.
  3. `--loops 1 --wait-lists` (a missing wait), then `--debug-layer` (slow).
  4. The replay tests on this card: `cargo test -p victory-gpu --features diagnostics --test replay`.
- **When it works**: `--loops 5`, `--timing detailed` for the most expensive pipelines, and `--compare`
  experiments (`--buffers vram`, `--skip-hash-passes`, `--merge-barriers`, `--batch-clamps`, `--awake`,
  `--pace 2`). That feeds K5.
- **Another capture**: `-More @{VICTORY_RECORD='C:\victory-capture'}`, and when the user stands still the
  empty file `C:\victory-capture\go`. Delete `go` afterwards, or the next run with `VICTORY_RECORD`
  captures straight away. See `docs/replay.md`.

### K5: The most expensive shaders

After K2. What is known about shaders that cost more on NVIDIA than on AMD (**read**): console programs for
waves of 64 that run here in two halves of 32 (with exchanges through groupshared and barriers), the
general form of floats instead of the RDNA form, and constant buffers that are copied because patch 5 does
not work here (F4). `victory replay --dump <name>` gives the DXIL of a pipeline; `--shaders <folder>` and
`--compare --shaders-b <folder>` compare two translations without the game.

### F2: Patch 2: what is really missed

- **Measured (run 3)**: 297,983 view records no patched place reported (run 11e: about 86 a frame, run 12:
  91). **Read** (disassembled 2026-11-26): the writers the layer names are not reliable: it names the last
  write fault in the same 64 KB block, not who wrote the record. `+0x4d9f25f` copies buffer data into the
  heap's memory and makes a raw buffer view of it (method `0x230`, `create_placed_srv`); `+0x18849c` and
  `+0x4e9b4e2` write nodes of the allocator's free list. So the six patches
  (`crates/victory-loader/src/descriptor_sites.rs`) probably miss less than the number says.
- **Approach**:
  1. For a missed record, check whether the place lies within a piece the game handed out as a buffer
     through `create_placed_srv` (the layer knows those addresses). If so: data; count it separately and
     skip making it (`crates/victory-gpu/src/port_descriptors.rs`, the fallback).
  2. If real missed records remain: a fault handler that keeps the instruction at the first write fault
     on a slot, and disassemble those places (locally; commit only what the asset policy allows).
- **Done when**: fewer than 10% of the current missed records remain.

### F3: The heap pass

- **Measured**: 52 ms a frame in run 3, 29 ms after F1, 24 ms in run 11e (of which 9 ms waited for at the
  lists' close).
- **Read**: `crates/victory-gpu/src/host/aside.rs` (the pass over the heap's buffer views, on a thread of
  its own); the work itself is in `draw.rs`.
- **Approach**: after F2, let the pass only look at slots marked since the last time (patch 2 gives that
  list), or spread it over several threads.
- **Done when**: under 10 ms a frame and nearly nothing waited for at the lists' close.

### D1: A render target reserve that follows use

- **Read**: `resource.rs` `targets_room_kept` (default 3072 MB, `VICTORY_CARD_ROOM_FOR_TARGETS_MB`),
  `room_percent`, `texture_floor_bytes`. **Measured**: render targets 1.4 to 1.6 GB.
- **Approach**: let the reserve grow with the render targets there really are (the highest seen so far plus
  20%) instead of a fixed number; keep the switch as an upper limit. Then K6 needs no fixed 1900.
- **Done when**: without the switch the same as run 7 and later, and the tests green.

### E1: Memory policy for 32 GB

- **Measured (run 3)**: 3.2 GB of RAM free; 1898 windows (8.6 GB) let go in twenty minutes and made again.
  Since the pagefile change free RAM stays at 2 to 3 GB.
- **Read**: `host.rs` `ram_idle_for`: with less than 4 GB free the layer lets windows go after 5 s without
  use (10 s normally, 300 s with 12 GB or more free). `ram_band` would always give "High" on this PC, but is
  only used with `VICTORY_WINDOW_BUDGET_MB`.
- **Approach**: first count windows let go and made again a minute (add the counter if missing) and the
  time of copying again; try a lower `VICTORY_WINDOW_KB` (the windows partly overlap: 3168 MB over 2764 MB
  of game memory) and giving back the lists' spare buffers sooner (176 of 262 MB unused); only then change
  the policy (hold longer while the commit room is large).
- **Done when**: fewer let go and made again without private memory rising.

### A3: What do the threads wait on?

- **Measured (run 3)**: 1635 ms of thread time for list calls a frame, processor 28%, kernel time about a
  fifth of the process. Since F1 less urgent (run 11e: 491 ms of list calls).
- **Where**: `crates/victory-loader/src/profile.rs` (`VICTORY_PROFILE=<from>,<to>,<ms>,<file>`, the busiest
  28 threads, stacks as `module+rva`); `stacks.rs` (`VICTORY_STACKS`); `crash.rs` (`locate`).
- **Approach**: a run with `-Profile 600,660`; make the stacks readable (check whether `crash.rs` already
  resolves names; otherwise a small helper with `dbghelp` and `target\diag\victory.pdb`); count the tops
  per kind of thread (waits on locks, `NtProtectVirtualMemory`, allocations in the driver, own work); write
  the top 10 in `out\PROBLEMEN.md`.
- **Candidates already known**: changing memory protection (12.8 ms a frame), the write guard's page faults
  (`VICTORY_PORT_GUARD`, 6600 a second in run 3), about 11,000 tables a frame made again, and the time the
  game waits at present (30 ms in run 11e).

### F4: Patch 5 on a heap of 1,000,000

- **Measured**: patch 5 (`VICTORY_PORT_CBV`) does nothing here: 0 constant buffers in place; about 12,000
  copied a frame (run 11e); `raw_twins=false`.
- **Read**: `descriptor/host.rs` (`PORTABLE_VIEWS`, `probe_view_limit`): raw twins need a heap of 2^22;
  NVIDIA takes 1,000,000. The game has 1,245,184 slots; 737,855 fit. The warning `title slot past the host
  heap` never appeared, so no draw used a slot above that.
- **Approach**: find NVIDIA's real limit (a binary search in `probe_view_limit`); design twins for only the
  slots with a constant buffer (a compact area plus a small table the translated shader reads; touches
  `lower.rs` `constants_raw`, so rules 7 and 8); until then, measure `VICTORY_PORT_CBV` off together with
  G1 (one cold cache).
- **Done when**: "read by the card in place" above zero and the copies a frame much lower.

### G3: Device methods `0x1c8` and `0x218`

- **Measured**: at least 16,384 calls of `0x1c8` and 2048 of `0x218` (run 3; 29 warnings in run 12); each
  time "the title goes without this pipeline". On every card.
- **Read**: `crates/victory-gpu/src/device.rs` `unknown_pipeline`. The game calls them from
  `title+0x2477578` and `title+0x24800d5` with `(this, description, interface id, out)` for an
  `ID3D12PipelineState`; the first calls log the description's words.
- **Approach**: take the description apart (the logged words, the calling code with `dumpbin /disasm`),
  compare with D3D12 on Xbox (pipeline state streams), and write the method with the existing pipeline
  paths. Talk to the user first: large, and possibly solved upstream (`docs/findings.md`, "The other
  repositories").

### G4: Small correctness warnings

| Warning | Count | Where | What to do |
|---|---|---|---|
| `a texture picked by index changed after its upload with nothing to tell of it` | 200 (run 3), 131 (run 12) | `draw.rs` | Which writer this misses |
| `a texture copied back could not be tiled e=Unsupported` | 1 | `texback.rs` | Which format; extend the detiler (`victory-formats`) |
| `unordered buffer view not on an element of its host copy`, `buffer view not on an element` | 1 to 2 | `descriptor/host.rs` | Low |
| `a GPU address above 40 bits` | 1 | `resource.rs` | Low |
| `method not implemented object="command queue" slot=0xb8 caller="+0x24900a5"` | 1 (run 12, as the game closed) | `queue.rs` | What the game passes; probably part of shutting down |
| `method not implemented object="pipeline state" slot=0x58`, `object="command list" slot=0x1a8` | 1 each (run 12, while loading) | `object.rs`, `list.rs` | What they are; check older runs' logs |

### B3: Thread counts

- **Read**: `VICTORY_THIN_THREADS` (default 8, `list/thin.rs`), `VICTORY_PIPELINE_WORKERS` (default two
  thirds of the threads: 10, `pipeline/make.rs`), landing with 4 threads (`VICTORY_LAND`).
- **Approach**: only if A3 shows threads waiting for each other: try 4 and 6 list threads.

### C2: `victory warm` writes into the layer's own pipeline library

- **Why**: what comes from `host-pipelines.bin` is there at once. Low priority: the driver's cache works
  (C1) and the library fills during runs.
- **Where**: `apps/victory/src/warm.rs` (`start_worker`), `pipeline/known.rs` (`make`, `fingerprint`),
  `pipeline/library.rs` (`pipeline` with `StorePipeline`, `save`, `open`).
- **Approach**: each worker process its own `host-pipelines.warm-<n>.bin` (with the fingerprint in the
  name), the run loads them read-only after the main library; or one merge step afterwards. Mind the size:
  about 80 KB a pipeline; keep it to `--used`.
- **Done when**: fewer than 50 pipelines in the queue when a new area loads.

### H1: PS4 and PS5 controllers directly

- **Why**: the layer only reads XInput (`crates/victory-hle/src/modules/gameinput.rs`); now "DS4Windows
  Nexus" from an unknown publisher is needed.
- **Approach**: read the DualShock 4 (`VID_054C`, `PID_05C4`/`09CC`) and DualSense (`PID_0CE6`) as HID
  (`hidapi` or `Windows.Gaming.Input`), translate to the game's pad state, and use it only when there is no
  XInput pad. The user tests.

---

## 5. Done

| ID | What | Result |
|---|---|---|
| A1 | `scripts\compare-runs.ps1` | puts two runs side by side; reads a log still being written; residency and mapping waits a second |
| A2 | `scripts\play-logged.ps1` | checks beforehand, `-Profile`, `-CaptureWorld`, `world.txt`, the world median in `summary.txt`, the NVIDIA profile |
| B1/K0 | Pagefile (the user) | 32,768 to 49,152 MB on C:; commit limit 63.9 GB |
| B2/K4 | Room on the card, settings | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` (run 7: passes without room 701 a minute to 0); `VICTORY_TEXTURE_ROOM_PERCENT=80` (run 10) and `VICTORY_LEVELS_ON_DEMAND=1` (run 9) were worse |
| C1 | The driver's pipeline cache | works: 300 pipelines 62 s the first time, 2 s the second |
| C3 | `VICTORY_PIPELINE_SLOW_WORKERS` | slow pipelines get 5 of the 10 workers when no draw waits; in the profile |
| D2 | Smaller textures | the existing `VICTORY_TEXTURE_MAX=512` (run 11: 97 ms, no textures let go); side effect L1 |
| F1 | `VICTORY_SHARED_POOL` | small shared buffers from pooled blocks: 297 µs to 9.6 µs a buffer; run 4: 249 to 211 ms |
| K1 | A frame capture | `C:\victory-capture\capture-1` (run 5) |
| K3 step 1 | `VICTORY_CARD_BUFFERS_MIN_MB=1` | run 8: 165 to 100 ms, the card 110 to 56 ms |
| - | Upstream sync | merge `aaf0f31` (2026-11-27), shader cache rebuilt |
| - | `scripts\watch-run.ps1` | follows a run for a session |

---

## 6. Reference

### How to read a run

Each run writes `out\runs\<time>\` with `victory.log`, `stats.csv`, `settings.txt`, `summary.txt`,
`world.txt` (the world frames only) and `frames\`. To compare:

```powershell
scripts\compare-runs.ps1 out\runs\<run a> out\runs\<run b> -From1 <hh:mm:ss> -To1 <hh:mm:ss> -From2 <hh:mm:ss> -To2 <hh:mm:ss>
```

The time windows are optional (the times in the log are UTC). The most important log lines (each about
every 5 seconds):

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
| What is dropped | `dropped <n>/frame without a host pipeline: <reason>`; "a stage of the ray-tracing structure builder, which is off" is intended (260 to 3600 draws a frame) |

### What stays missing from the picture (runs 3 to 12)

| What | Count | WP |
|---|---|---|
| Compute shaders that do not translate (waves of 32) | 3 | G1 |
| Compute pipelines the driver refuses (`E_INVALIDARG`) | 7 | G2 |
| Pipelines through device methods `0x1c8` and `0x218` that do not exist | thousands of calls | G3 |
| The ray-tracing structure builder (off) | 260 to 3600 draws a frame | none; intended |
| The PC FidelityFX upscaler DLL (`amd_fidelityfx_upscaler_xbox.dll`) is refused by the host policy | 1 | none; see README for FSR |

### What is needed from the user

- **Starting the game** for each run, with the command the session sets up, and saying when you stand
  still. Always the same place (the first place after the intro).
- **Keeping the game off** while a session runs `victory replay`, and permission before each replay.
- **Judging the picture** for V1, L1, M1 and T1.
- **Permission** before anything is committed; **pushing** to GitHub.
