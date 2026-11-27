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
`VICTORY_PIPELINE_SLOW_WORKERS=5`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, `VICTORY_CARD_BUFFERS_MIN_MB=1`,
`VICTORY_TEXTURE_MAX=512` and `VICTORY_TEXTURE_LOOK_MS=500`. Extra switches with `-More @{NAME='value'}`; `-NoCardProfile` turns the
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
- **After the upstream merge**: run 12 took 126 ms, but run 13 with the same build took 101.6 ms, within the
  spread (S1, closed).

### What the user sees that is wrong

| What | WP | State |
|---|---|---|
| Many textures arrive late, worst in the opening cutscene | T1 | measured (run 18, fixed measure): textures that wait for their memory take 4 s on average, 3.4 s of it the game's streaming; our upload 14 ms |
| The phone's screen and the window in the opening cutscene are black | V1 | window and the phone's body fixed (run 30, `CS_AlphTransmissionPrefilterMip` translated); the window shows too much of the room in the cutscene; the phone's screen still empty |
| Loading screens are low resolution | L1 | cause known (`VICTORY_TEXTURE_MAX=512`) |
| Lucia's mouth does not move in cutscenes | M1 | guess: a dropped compute shader |
| The opening cutscene runs at 1 to 5 fps while it loads | T1 | the title loads; "0.0 on the GPU" in those frames |
| Low frame rate (about 10 fps) | K3, K5, K6, F3 | the card is the limit |

### Next three steps

1. **Runs 28 to 30 done**: four patches from trustno1-coder/VIctory-NVIDIA kept (run 28), K3 step 2 closed
   (run 29), the window fixed by the translator fix for `2da4beb386509b77` (run 30, V1 "Run 30").
2. **V1, the phone's screen**: run 33 with `VICTORY_TARGET_WATCH=736x1280` (built, not run yet): does the
   title make a texture of its own in the screen target's memory (V1, "Run 32")? Then the window's look in the
   cutscene (too clear) against foxhound's reflection stand-in (commit `2db59d4`).
3. **K6** (the profile's settings as defaults for cards up to 8 GB) and **L1** (sharp loading screens);
   then the review's RAM test `VICTORY_WINDOW_KB=1024` (E1).

A new session starts with **[docs/HANDOVER.md](HANDOVER.md)**.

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
| 12 | `2026-11-27_01-27-42` | after the upstream merge (shader cache rebuilt); `VICTORY_BLOCK_TWIN=1` | **125.8 ms**, p95 226 (21 lines) | slower, but see run 13 (S1); the block twin never acted (V1) |
| 13 | `2026-11-27_01-42-37` | nothing (the profile alone, after the merge) | **101.6 ms**, p95 126 (01:44:55 to 01:47:00) | within the spread: the merge costs nothing measurable; run 12 was the new pipelines or the spread (S1 closed) |
| 16 | `2026-11-27_02-15-03` | `VICTORY_SUBMIT_FRAMES=2` (P1) | **99.9 ms**, p95 106 standing still | the title no longer waits at present (38 to 0 ms), but the frame is the same: no gain |
| 15 | `2026-11-27_02-08-12` | `VICTORY_TEXTURE_LOOK_MS=500` (T1) | **96.9 ms**, p95 103 standing still; whole run 100.8, p95 169 | memory noticed 23% sooner, but textures still about 19 s late: the looks were not the main cause |
| 14 | `2026-11-27_01-53-37` | started without `VICTORY_BLOCK_TWIN` by mistake; closed after 66 s | - | - |
| 20 | `2026-11-27_10-08-15` | `VICTORY_PLACED_ORDER=1` (F6) | **95.5 ms**, p95 111 standing still (10:11:15 to 10:13:15) against 101.2, p95 113 in run `02-44-04` at the same time after its start | the fill wait halves (52 to 23 ms a frame), the submit thread waits 54 to 32 ms, but the frame is within the spread (the card is 97% busy); the user saw **more texture glitches in the opening cutscene**: not into the profile |
| 21 | `2026-11-27_10-17-43` | `-CaptureWorld`, `VICTORY_CAPTURE_WORLD_ALSO` every 3rd world frame to +150, then every 15th (V1) | not timed (1.2 fps while capturing) | first world frame 1581; window close-up +15 to +33 (glass dark behind the mesh), phone +87 to +93 (cracked, screen dark), a face of coloured blocks +111 to +120, +132, +176 to +195 (T1 or a texture's memory; the user saw it in some earlier runs, not in run 20) |
| 28 | `2026-11-27_11-25-45` | four patches from trustno1-coder/VIctory-NVIDIA: BC7 rotation only in modes 4 and 5 (`6726920`), the submit thread's helpers at its priority (`80c70b7`, `VICTORY_HELPER_PRIORITY`), spread work wakes only the threads it needs (`8c1fa5d`), card copies taken from a list (`441446d`) | **97.3 ms**, p95 105 standing still (11:29:00 to 11:31:00) against 102.3, p95 113 in run `02-44-04` at the same time after its start | within the spread, but all one way: submit thread works 94 to 81 ms, waits on the card 57 to 36, heap pass waits 9.4 to 4.4, a texture shown after waiting 4.5 to 2.0 s; the card still 96% busy. Kept |
| 29 | `2026-11-27_11-34-23` | on top of run 28: `VICTORY_CARD_BUFFERS_MB=1300`, `VICTORY_CARD_WINDOWS_MB=650` (K3 step 2, after foxhound `2203538`) | **91.7 ms**, p95 100 (11:36:47 to 11:38:47) against run 28 | within the spread; the card stays 96% busy; 183 textures let go a minute (0 in run 28), made again 3 to 40 a minute, shown after waiting 2.0 to 3.1 s. Not into the profile |
| 30 | `2026-11-27_11-51-33` | on top of run 28: the translator fix for `2da4beb386509b77` (`resource.rs`, after codec_d `545f890`), `TRANSLATOR_VERSION` 3, cache refilled with `victory shaders` | **94.5 ms**, p95 101 (11:56:44 to 11:58:44) against run 28 | `CS_AlphTransmissionPrefilterMip` gets its pipeline (refused in every run before); **the window shows Lucia through frosted glass**, as blurred and detailed as a PS5 video at the standing place; the phone is white, no longer black; its screen still empty; in the cutscene the window shows too much of the room around her. Kept |
| 31 | `2026-11-27_12-14-35` | `-CaptureWorld`, `VICTORY_DUMP_TARGETS=1`, `VICTORY_CAPTURE_WORLD_ALSO` +70 to +96 every 2nd (V1, the phone) | not timed | frame 2434 the phone close-up; the app is drawn into a 736x1280 target from a YUV video, but nothing reads the target by its handle and the screen shows black (V1 "Run 31") |
| 32 | `2026-11-27_12-24-11` | `VICTORY_TARGET_WATCH=736x1280` (V1, the phone) | not timed | the screen target is made at `0x66f800000`; no placed view lies in its memory; the screen black (V1 "Run 32") |
| 14b | `2026-11-27_01-54-55` | `VICTORY_BLOCK_TWIN=1` with V1's diagnostics; the user watched the opening cutscene | 120.8 ms over the whole run; **100 ms** standing still (00:57:34 to 00:58:42 UTC) | the V1 hypothesis is wrong (the warnings were null shader views); the cutscene ran at 200 to 1550 ms a frame while loading, textures 16 to 18 s late on average (T1) |

---

## 3. Backlog, in order

Cost: a rough guess of the session's work plus the runs the user must do.

| # | ID | Work package | Why now | Cost | Depends on |
|---|---|---|---|---|---|
| 0 | **F6** | The submit thread waits 40 to 80 ms a frame for one 240-byte fill at `0x992738280` | run 20: halves the wait, no frame gain while the card is 97% busy, more glitches; later, after K3/K5/K6 | a `cut_for` log line, then Kelvaroq's way | K3, K5, K6 |
| 1 | **T1** | Textures that wait for their memory: 4 s on average (3.4 s streaming, 1.4 s of it noticing) | what the user sees most (late textures, black start) | medium code, 1 or 2 runs | - |
| 2 | **V1** | Black glass and phone: prove which texture is black (the BC hypothesis was wrong) | visible | 2 runs with captures | - |
| 3 | **K6** | The profile's settings on by default for small cards, pool blocks in the memory line | no switches needed for other users of this fork | small code, 1 run | - |
| 4 | **L1** | Sharp loading screens with the texture limit | visible, cause known | small to medium code, 1 run | - |
| 5 | **K3** | Step 2: `VICTORY_CARD_BUFFERS_MB`, then a class for 8 GB cards in code | the card is the limit | 1 or 2 runs, small code | K6 |
| 6 | **G2** | The seven refused compute pipelines | possibly M1, correctness | medium, no run to find the cause | - |
| 7 | **G1** | The three shaders for waves of 64 | possibly M1, correctness | large (translator; cold cache) | - |
| 8 | **M1** | Lucia's mouth | visible | after G1 and G2 | G1, G2 |
| 9 | **K2** | Why the replay resets the driver | unlocks K5 and cheap measuring | medium; each attempt a driver reset | user's permission |
| 10 | **K5** | The most expensive shaders | the card is the limit | large | K2 |
| 11 | **F3** | The heap pass (24 ms a frame) | processor time | medium | F2 |
| 12 | **F2** | Patch 2: what is really missed | feeds F3 | medium | - |
| 13 | **D1** | Render target reserve that follows use | small cards in general | small | K6 |
| 14 | **E1** | Memory policy for 32 GB | windows let go and made again | medium | - |
| 15 | **A3** | Profile run: what threads wait on | less urgent since F1 | 1 run, a helper | - |
| 16 | **F4** | Patch 5 on a heap of 1,000,000 | constant buffer copies | large (translator) | G1 |
| 17 | **G3** | Device methods `0x1c8` and `0x218` | missing pipelines on every card | large; talk to the user | - |
| 18 | **G4** | Small correctness warnings | tidiness | small each | - |
| 19 | **B3** | Thread counts | only if A3 shows locks | runs | A3 |
| 20 | **C2** | `victory warm` into the layer's own library | low since C1 | medium | - |
| 21 | **H1** | PS4 and PS5 controllers without DS4Windows | convenience | medium | - |

---

## 4. Open work packages

### F6: The submit thread waits for one 240-byte fill every frame (from the independent review)

- **Source**: an independent review of this repository and its runs (2026-11-27, Dutch, the user's
  `Downloads\VIctory-codeonderzoek.md`; read only, nothing built or run), its point 6.
- **Measured (verified here)**: the line `waited for flights, per frame: <ms> ms in <n> waits for a fill of
  upload memory +0xf0 (last at 0x992738280), in shader writes declared over 0x992738280+0xbd0` names **the
  same address in every run** (1155 lines in run 02-44-04, 365 in run 13, 125 in run 18), and in run
  02-44-04 about 1100 of 2060 frame lines waited **40 to 80 ms** a frame for it. A second, smaller one:
  `+0xb0` at `0x97ae2f780`/`0x97aeff540`. So the submit thread (about 90 ms of work, the frame's critical
  path, P1) stands still for a large part of each frame because 240 bytes it copies at submission lie in
  a range a shader of a flight in the air declares it writes.
- **Kelvaroq found the same** (its `documentation.md`, patches 0038 to 0040): "the submit thread waits
  for the card about 214 ms a frame, the reason logged is 100% a fill of table constants re-reading title
  memory". Its fix: table constants read on the card from the host copy, in queue order (Kelvaroq's
  `DIRECT_CONSTANTS`), and a fill wait only for the 64 KiB block a flight really changed (`FILL_WAIT`).
- **Read first**: where the line is written and what "a fill of upload memory" is (`crates/victory-gpu/src/host.rs`,
  the review points at around line 2153, and `shadow.rs` around 1788); what writes `0x992738280..+0xbd0`
  (a shader's declared write range: by shader, the line says nothing); and whether those 240 bytes are
  ever really written by that shader (declared is not written).
- **Approach**: (1) log producer (the shader and its declared range), consumer (the fill), fence, and
  whether the bytes changed; (2) if the shader does not write those bytes: narrow the declared range or
  compare after the flight instead of waiting; if it does: let the card read them from the host copy in
  queue order instead of the CPU copying them (Kelvaroq 0038), behind a switch. Test byte equality.
- **Done when**: the wait for that fill near 0 ms and ms/frame lower beyond the spread.
- **Read (2026-11-27): the layer has a switch for exactly this.** The profile has `VICTORY_CARD_STEPS=2`
  (`crates/victory-gpu/src/host/card_steps.rs`): fills and copies that flights may still write are done on
  the card in front of the submission instead of the CPU waiting. Our blame line ends "not done on the card:
  a copy at its place in a list writes what it reads, or reads or writes what it writes" (`BEHIND_PLACED`):
  `plan` refuses the whole submission because a copy that its list does on the card (`Step::Placed`) touches
  the bytes. `card_steps.rs` `placed_order` describes our case word for word: "The fills of constant
  buffers read the title's ring, and one copy of a few hundred bytes a frame writes into it at its place in
  a list. The whole submission was refused for it, and stood 40 to 60 ms until the flights had landed (run
  n19)." With `VICTORY_PLACED_ORDER=1` (off by default: "the case did not come up once in runs submit-1 to
  submit-3, so it has only its tests behind it") such a copy is only in the way when a taken step stands
  behind it, and then the submission is cut behind the copy's list (`cut_for`).
- **Run 20**: the profile plus `-More @{VICTORY_PLACED_ORDER='1'}`, standing still at the usual place.
  Compare with run `2026-11-27_02-44-04` (the profile with `VICTORY_TEXTURE_LOOK_MS=500`): the blame line's
  fill wait, "steps done on the card", the submit thread's work and wait, ms/frame and p95; and the
  picture (a wrong order would show as flicker or wrong constants).
- **Result (run 20, `2026-11-27_10-08-15`)**: standing still 10:11:15 to 10:13:15 against run 02-44-04 at the
  same time after its start (02:47:05 to 02:49:05; that run has no noted stand-still). The wait for the fill at
  `0x992738280` drops from 52.0 to **23.1 ms a frame** (115 and 138 lines), but does not go: the blame line
  still ends in `BEHIND_PLACED`, so `cut_for` cuts only part of the submissions (it cannot when the reader is in
  the copy's own list, when a submission has one list, or on the direct `execute` path; it logs nothing when it
  does not cut). Submit thread works 92 to 79 ms and waits on the card 54 to 32 ms; title waits at present 46 to
  30 ms. The frame: **95.5 ms** against 101.2, p95 111 against 113: within the 94 to 112 ms spread, because the
  card (96 to 97% busy) sets it. The user saw **more texture glitches in the opening cutscene** than without the
  switch (there were some before). **Not into the profile.** F6 is not the frame's limit while the card is
  this busy; it comes back once K3/K5/K6 free the card. If it does: first a line in `cut_for` saying why it
  did not cut, then Kelvaroq's way (constants read on the card in queue order) rather than reordering.

### Other points of the independent review (2026-11-27)

| Point | What | Here |
|---|---|---|
| RAM 1 | 3,296 MiB of "windows outside buffers" (799, nearly all held by lists or the heap pass); 3,140 MiB of title memory under them, 2,226 MiB ever copied | try `VICTORY_WINDOW_KB=1024` against the 4096 default, then `VICTORY_WINDOW_TAILS=1` (E1); one change a run |
| VRAM 2 | 175 MiB of host copies of placed textures whose title memory is unmapped and no slot shows | free them after their last fence (code; D1/E1) |
| T1 3 | stamps per slot: first draw that uses it, memory there, upload, first present | partly done (0d/0e); the first-draw stamp is not |
| V1 4 | follow one black surface's producing pass; a comparable pair: `out\runs\2026-11-26_22-12-08\frames\frame-2048.png` and `2026-11-26_22-41-09\frames\frame-2048.png`, the second with a bright rectangle over part of the window | V1 "Next" (captures) |
| Pools 5 | scratch 426 MiB, 212 spare | trim by pressure, later |
| Measuring | `compare-runs.ps1` filters CSV memory only by the time window: without one, its memory medians include menus while its frame times are world only; its p95 is of 5-s interval means; `watch-run.ps1` reads 400 lines for its state | fix the CSV filter (by world phase) next time the script is touched |
| Descriptors | 298,869 shapes of placed views kept | watch for growth, no action yet |

### S1: The slowdown after the upstream merge (closed)

- **Result (run 13)**: the same build and profile without `VICTORY_BLOCK_TWIN`, standing still 01:44:55 to
  01:47:00: **101.6 ms**, p95 126, "on the GPU" 35.8 ms; within the 94 to 112 ms spread. The merge costs
  nothing measurable; run 12 was the newly made pipelines or the spread. The rest below is kept for the
  record.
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

### P1: Asynchronous present (from Kelvaroq)

- **Why**: our title waits 30 to 33 ms a frame in present (runs 11e, 13: "threads of the title waited ...
  ms at presents"), while the submit thread works 80 to 87 ms. Kelvaroq's patches 0046 and 0048 let the title
  record the next frame while the submit thread prepares this one, at most two frames ahead: p50 115.5 to
  108.5 ms, p95 568 to 262 ms, 60% more heavy frames in the same time.
- **Where (theirs)**: `C:\Users\milan\Documents\kelvaroq\native\patches\0046-async-present-frame-waits.patch`
  (`fence.rs`, a new `frame_wait.rs`, `host.rs`, `queue.rs`) and `0048-async-present-default.patch`. **Here**:
  `crates/victory-gpu/src/queue.rs` (present, `VICTORY_ASYNC_SUBMIT`'s `queue::behind`), `fence.rs`.
- **Read (2026-11-27): this fork has it already.** With `VICTORY_ASYNC_SUBMIT=1` (in the profile) the
  present goes into our submit thread's line (`queue.rs` `present` → `queue/behind.rs` `present`), and the
  title then waits until at most `VICTORY_SUBMIT_FRAMES` presents are still unsent (`behind.rs`
  `frames_most`, **default 1**: the frame before must be sent). The 30 ms "at presents" is that wait.
  Kelvaroq's equivalent allows two frames ahead (`FRAMES_AHEAD=2`). No port needed.
- **Approach**: a run with `-More @{VICTORY_SUBMIT_FRAMES='2'}`, standing still at the usual place;
  compare with runs 13 and 15. Watch the title's wait at presents, ms/frame, p95, and private memory (a
  frame more of lists and copies in flight). `VICTORY_SUBMIT_DEPTH` (64 submissions) stays: the title waited
  0 ms for room in the line.
- **Done when**: the title's wait at present near zero, and ms/frame and p95 better beyond the spread.
- **Run 16 (2026-11-27 02:15, `out\runs\2026-11-27_02-15-03`, standing still 02:17:26 to 02:19:40)**: the
  title's wait at present **38 to 0 ms**, but ms/frame **99.9** (run 15: 96.9, run 13: 101.6), p95 106
  (103, 126), card 96% busy, the submit thread working 90 ms and waiting for the card 53 ms. As Kelvaroq
  found, the submit thread and the card are the frame's critical path; the title's wait was not adding to
  it. **No gain**, and a frame more latency: not into the profile. P1 closed. The frame is limited by the
  submit thread's preparing (about 35 to 45 ms) plus the card (35 to 50 ms): K5, F3, F4 and Kelvaroq's
  "translate once" idea are where frame time is.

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
- **Run 14b (2026-11-27 01:54): the hypothesis is wrong.** With the diagnostics below, not one view of a
  block-compressed texture was made through method `0x238` (no "made by the title" line), none was read from
  a record and none was bound as unordered access, while the warning came 13 times as before. **Read**: in
  `descriptor/host.rs` `make`, the branch `View::Placed(unordered, ..)` gives that warning for every placed
  texture view `placed_texture` finds no texture for, also shader resource views (method `0x230`); the text
  said "unordered" regardless. So the warnings were **shader resource views with address 0**: the SRV shape
  of the words fits. Most likely null views the title fills unused table slots with; harmless. The block
  twin has nothing to do here; keep `VICTORY_BLOCK_TWIN` off. The warning now says which kind it is
  ("placed texture view with no texture at its address (null: reads give zeros)" for shader views).
- **What is left of V1**: the phone and the window are still black, cause unknown. One `HERO LEAD` line in
  run 14b (`texture.rs` `placed_in_host_written`: a 35x1 view, format 29, inside a 128x128 texture, format 78,
  the host copied into) is a different mechanism; too small to be the phone, but worth knowing.
- **Next (prove which texture is black)**:
  1. Run 16: `-More @{VICTORY_CAPTURE_WORLD_ALSO=((1..200 | ForEach-Object { $_ * 15 }) -join ',')}` with
     `-CaptureWorld`: a picture every 15 frames from the first world frame on (200 pictures, about the first
     5 minutes at 10 fps), in `frames\`. The user watches the opening cutscene. Find the frames showing
     the window and the phone.
  2. Run 17: the same, with `VICTORY_DUMP_TARGETS=1` and `VICTORY_CAPTURE_WORLD_ALSO` set to those frames
     and their neighbours (the cutscene's frame numbers may shift a little between runs): `capture.rs`
     saves every texture those frames render to or write, and `frame-<n>-ops.txt` says which pass wrote
     which target. Find the target that should hold the phone's screen and see whether it is empty, or
     whether it is filled and the read of it is wrong.
  - **Step 1 done as run 21** (`2026-11-27_10-17-43`, first world frame 1581): the window close-up is world
    frames +15 to +33 (frames 1596 to 1614), the phone +87 to +93 (1668 to 1674). For step 2 the list
    `VICTORY_CAPTURE_WORLD_ALSO=18,27,87,90,93,114,117` (the last two: the face of coloured blocks).
  - **Step 2 as run 22** (`2026-11-27_10-22-29`, first world frame 1442): dumping about 250 targets a frame
    stalls the title (0.5 fps), so the cutscene's shots fall on other frame numbers than in run 21; the window
    close-up was dumped only as +6 (frame 1448, 39 targets), the phone close-up (1498 to 1506) not at all.
    **Frame 1448: the room behind the window is drawn.** The 1280x720 targets 00 (format 27, colour), 01 and 05
    (normals, format 28) and 46 (format 41, depth) show Lucia standing in her cell, facing the camera; the
    presented picture shows dark glass behind the mesh. So the interior is not missing from the scene: it is lost
    after the geometry pass, in lighting or where the glass is drawn over it. Only one operation of that frame was
    dropped (a refused compute pipeline, `369cbe906ea72764`). The waitress's broken face was dumped as frame 1532.
  - **Frame 1448's record is cut short**: `frame-1448-ops.txt` has 1,153 operations (frames 1444, 1460, 1469 and
    1532: 2,800 to 7,000), all of the geometry pass, and not one names a 1920x1080 target (the others: 17 to 23
    lines). The lighting and the passes behind it went to the next frame's record, which was not kept; the pass
    cannot be found in this run.
  - **Next (run 23)**: the same with `VICTORY_CAPTURE_WORLD_ALSO='7,8,9,10,12'`, so a whole frame of the window
    close-up is kept; in it, follow the colour target `1280x720 f27` to the pass that reads it (`Srv ... of
    <resource>` in the ops) and on to the 1920x1080 targets, and see in which of their dumps the room disappears.
    (Absolute numbers through `VICTORY_CAPTURE_FRAMES` do not work here: the menus make the world's first frame
    differ by run, 1581 and 1442.)
  - **Run 23** (`2026-11-27_10-27-53`, first world frame 1613): frames 1620 and 1621 are whole window close-ups
    (13,363 and 6,499 operations). **The room goes black in the lighting.** The geometry targets hold the cell
    and Lucia (colour `0x1149de308e0` 1280x720 f27, normals, depth); the first lit target, `0x113f99d6b90`
    1280x720 f10 (written by about 40 light-volume draws, operations 38 to 459, that read the colour target),
    is already black inside the room, and so are the 1920x1080 f10 targets after it and the picture. The frame
    dropped 1,937 stages of the ray-tracing structure builder (off) and six compute programs (three refused by
    the driver, three "lane mask" programs of 507 groups, operations 3506 to 3511, among the compute work after
    the lighting).
  - **Reading**: `ambient.rs` says it: with the builder off, the title's rays find nothing and its screen probes
    leave "nothing indoors (walls are black where no lamp or sun reaches)". The profile's stand-in
    (`VICTORY_AMBIENT=0.8`, which ran in this run) estimates the light from what the visible surfaces send out;
    behind a window that is the unlit room itself, so the estimate stays near black. V1's window is then the
    no-ray-tracing case, not a missing pass. (The phone's screen was not captured whole; not yet known.)
  - **Run 24** (`2026-11-27_10-31-55`, first world frame 1231): the profile with `VICTORY_AMBIENT='constant:0.3'`,
    pictures only. **The window close-up (1246 to 1279) looks the same**: dark behind the mesh, a lighter band
    over a horizontal edge. So the stand-in's estimate is not the cause. The reading above is too quick: target
    `0x113f99d6b90` is the lamps' direct light, which is black indoors in any case; the indirect light and the glass
    come later. The glass's band and edge look like a reflection (sky over ground), so the glass may show a
    reflection where it should let the room through: without rays its reflections come from somewhere else.
  - **The glass's candidates (run 23, frame 1620)**: the 1920x1080 targets get only full-screen work; the scene
    is lit and finished at 720p on `0x113f99d6b90`, and after the compute programs that write it as unordered
    access (operations 3559 to 4071: where the indirect light can be added) the transparent draws come: pixel
    programs `e070816c3b889df0` (12 indirect draws, 4919 to 5016; read the colour, normal and depth targets and
    two 1x1 textures), `c94c4c7b5775cc2b` (5038, 144 indices x 13, stencil; reads a 1024x1024 format-83 map, a
    512x512 format-54 map and the same two 1x1 textures) and `91ab4f26e3c6f348` (5067). The dumps hold the end
    of the frame only, so which of them draws the window cannot be seen in them.
  - **Next (run 25)**: `VICTORY_SKIP_PIPELINES='e070816c3b889df0,c94c4c7b5775cc2b,91ab4f26e3c6f348'` with pictures
    of the window close-up (`-CaptureWorld`, `VICTORY_CAPTURE_WORLD_ALSO='9,15,21,27'`): if the room shows
    through, the glass is among them (then halve the list). If it stays dark, the room's light is what is missing.
    Ray tracing on (`VICTORY_BVH_BUILDER=1`) as the reference only with the user's go-ahead (8 GB card, at its
    budget).
  - **Run 25** (`2026-11-27_10-38-48`, first world frame 3574): with those three skipped the window close-up
    (3583 to 3606) is unchanged, mesh and dirt included: the glass is none of them. The user found the shot in a
    video of the game: Lucia stands lit behind the mesh, the room around her darker but visible.
  - **Next (run 26)**: skip the other nine pixel programs that draw onto `0x113f99d6b90` (operations 3019 to
    3785): `c720c39d47924869,ef8d349e75ba18d5,1af4a50c7fb40c97,3ded230430ee2590,dc8af7c2fbf4bfa7,456f02b52910aabc,3ae25b11290cadde,758649b5598455c8,d7b97830ede61511`;
    if the glass goes, halve the list.
  - **Run 26** (`2026-11-27_10-42-39`, first world frame 2713): with those nine skipped **the glass is gone and the
    room shows, lit**: Lucia in her cell, posters, books, the lamp-lit wall (frame 2737), as in the video. So the
    room's light is right; the glass is drawn opaque over it, and it is one of these nine. (In run 25, skipping
    `e070816c3b889df0` made Lucia black everywhere: that program lights characters, not the glass.)
  - **The likeliest of the nine (run 23, frame 1620)**: `c720c39d47924869` (mesh `43c92378a1d4222d`, operations
    3019 and 3022, full-screen scissor) reads `0x1149dede4a0`, a 1280x720 format-26 texture with levels, which is
    **black** in every dump (frames 1615 to 1643). That texture is only ever written by a closed chain of three
    compute programs, `3d002bca51069e01` (writes it from the 640x360 `0x1149dee0420`), `f753697c1c03772b` (back to
    640x360) and `559fb027c6d5b1db` (writes it from depth `0x1149dedfc40`, a 1280x720 format-34 target and the
    640x360 `0x113f99d7290`), level by level (80x45 down to 5x3 groups): a blur or denoise chain that takes nothing
    of the lit scene in this frame. With the ray-tracing builder off, a chain that filters traced reflections would
    have nothing to filter: the glass would show a black reflection layer. (Not yet proved; the name of the
    programs is not in the log.)
  - **Run 27** (`2026-11-27_10-46-15`, first world frame 1240), `VICTORY_SKIP_PIPELINES=c720c39d47924869` alone:
    **the window is right** (frame 1264): Lucia lit in her cell behind the mesh, posters, books, the shadow on the
    wall, as in the video. The black over the room is that one program's layer; the mesh and the dirt are drawn
    by others.
  - **What is open**: (1) skipping works only in the diagnostics build (`VICTORY_SKIP_PIPELINES`, `pipeline.rs`
    `skipped_shader`) and by hash; what else the program draws (other glass, water) is not known, so watch the
    rest of the opening with it skipped; (2) the fix proper: give the program what it reads in place of the
    black chain (`0x1149dede4a0`), or drop it only while the ray-tracing builder is off (`pipeline.rs`
    `builder_runs`); (3) the phone: run 27 went on to it (frames 1312 to 1336) and its cracked screen is still dark
    with only a small light mark at the bottom, so it is not this program (or the screen is meant to be off: to be
    checked against the video). The rest of the opening up to the diner (frames 1280 to 1544) showed nothing
    missing, and the waitress's face was whole in this run.
  - **The phone, against a video of the game (the user, 2026-11-27)**: the screen shows an app ("rydeme", "DRIVER
    ACCOUNT SUSPENDED", pink and white on dark blue), the phone itself is **white**, and the table is covered in
    yellow and blue menus with food pictures. Ours: the phone dark all over, the screen dark blue with one light
    mark, and the table a pale flowered cloth. So more than the screen differs: the phone's and the table's
    materials too, which points at textures that are late or wrong (T1) as much as at a screen drawn into a
    texture. Next: dump the targets on the phone close-up (with dumps the shot falls around world frames +56 to
    +64, run 22) and look for a portrait-shaped target holding the app; and look in the picture of a later frame
    of the same shot whether the table's menus arrive.
  - **Run 30** (`2026-11-27_11-51-33`): the cause was G2's `2da4beb386509b77`, `CS_AlphTransmissionPrefilterMip`.
    trustno1-coder/VIctory-NVIDIA's history carries codec_d's finding (`docs/bug-journal.md`, commit `545f890`):
    the resource tracer (`resource.rs`, `Tracer::descriptor` and `live`) took the lanes that reach an access but
    not the EXEC guard of the instruction itself, so the immediate sampler the program builds in one arm of a
    branch was traced as unknown at the join; the program then never had a host pipeline and the transmission
    texture stayed zero, so glass that reads it (c720 and others) drew black. Ported with its test, translator
    version 3. With it the program gets its pipeline, **the window shows Lucia through frosted glass** (the user:
    as blurred and detailed as a PS5 video at the standing place), and the phone is white instead of black. No
    skip is needed any more. **Open**: (1) in the cutscene the window shows too much of the room around her,
    where the video shows mostly Lucia: likely the reflection layer missing without rays (try foxhound's reflection stand-in,
    its commit `2db59d4` and the five after it, with the alpha layer on, needs a port); (2) the phone's screen is still empty (dumps as
    above); (3) no ray-traced light on the glass (the builder is off).
  - **Run 31** (`2026-11-27_12-14-35`, first world frame 2364; target dumps at world frames +70 to +96; a first
    try, `12-11-13`, ended when the window was suspended): frame 2434 (+70) is the phone close-up, the phone
    white and the table covered in the menus of the video. **The app is drawn**: target `0x2ae9578bc10`,
    736x1280 format 29, holds the "ryde me / DRIVER ACCOUNT SUSPENDED" screen exactly as in the video. It is
    written by two draws (operations 25 and 2716, pixel `3bfe730f7e24ee1a`) that read three R8 planes, 736x1280
    and two 368x640 (`of 0x2acb50022b0`, `0x2acb5001bb0`, `0x2acb5001670`) with the constants 1.402 and -0.714:
    a YUV video (Bink) turned into colour. Yet the presented picture shows the screen black with its cracks, and
    **no operation of the frame reads the target by its handle**: the phone's material reads it some other way
    (a placed view or a texture picked by index at the target's title address), and that read finds title
    memory, not our host target. The user saw the app on the screen for a few frames before it went black, which
    fits a read that only sometimes meets the target's contents. (Frames 2436 to 2452 were cut short by the
    dumps' stalls.) **Next**: find the read: log, for render targets made at a title address, that address, and
    for views made at an address that a host target covers, which target they found (or that they found none).
  - **Built for run 32**, `VICTORY_TARGET_WATCH=<w>x<h>` (diagnostics builds, `resource.rs` `watched`): says where
    a target of that size is made ("watched target made"), every view placed in its memory and how it is read
    (a draw's table or a heap slot, and whether `alias_of` finds the target), every texture of that size placed
    in no target's memory, and every title texture made in the target's memory, before or after it ("a title
    texture in a watched target's memory").
  - **Run 32** (`2026-11-27_12-24-11`, `VICTORY_TARGET_WATCH=736x1280`, the user watched to the phone; the screen
    black): the target is made at `0x66f800000` (3,932,160 bytes, format 29, one level, flags `0xc00001`), and
    **no placed view lies in its memory**, through a draw's table or a heap slot: `alias_of` (which shows a
    target through a view placed at its address) is never reached. The title-texture line was added after this
    run. **Next (run 33)**: the same switch; if the title makes a texture of its own over the target's memory,
    that texture is filled from title memory, which nothing writes (the fix: give it the target's texels, as
    `alias_of` does for placed views); if nothing shows, the screen gets the picture by a copy, to be followed
    in the ops of a dump.
- **Built for run 14 (2026-11-27)**, all behind `VICTORY_BLOCK_TWIN=1` (kept: they cost nothing when off):
  - `blocktwin::seen` logs lines `block twin: a view of a block-compressed placed texture <place>` with
    all 16 description words and the address, counted apart with and without an address (the first 12 of
    each, then every power of two), at three places: **made by the title (0x238)** (with handle and caller,
    in `descriptor.rs` `create_placed_uav`), **read from a heap record** (`placed_of`, with the record
    number), and **bound as unordered access** (`draw.rs` `readable`).
  - `blocktwin::view_level`: the level from word 4 when word 2 is the mapping `0x1688`, else word 2
    (test `blocktwin::tests::the_level_of_views_in_either_shape`).
- **Next**:
  1. Run 14 with `-More @{VICTORY_BLOCK_TWIN='1'}`: the user watches the opening cutscene (window and
     phone), then stands still. Read the `block twin:` lines:
     - **bound** with an address: the twin should now act (look for `block twin: levels written`).
     - **bound** only at address 0: the address is not in words 10/11; compare the 16 words of "made"
       and "record" lines for where it is, and check whether the caller makes them as null views.
     - **never bound**: these views are not what the shaders write the phone through; then the
       earlier step "prove which texture is black" (`VICTORY_CAPTURE_WORLD`, `VICTORY_DUMP_TARGETS`) comes
       first, and the hypothesis of V1 must be revisited.
  2. Fix where the address is read; run 15: the user judges the window and the phone. If the game's
     processor reads these textures too, writing back is needed (`texback.rs`, `VICTORY_TEXTURE_BACK`).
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
- **Measured (runs 11e, 13, 14b, 2026-11-27)**: the line `textures shown, since the start (crate::texlate)`
  splits textures by how long from the title's write to being shown. Written into memory that is there:
  mean 190 to 260 ms, half under 100 to 166 ms. **Written into memory the layer had to wait for: 35,000 to
  51,000 textures, mean 16.7 to 18.2 s, half under 16 s, 90% over 32 s.** The queue held up to 19,700 to
  21,800 slots "waiting for their memory". This is the same in every run; it is what the user sees as
  textures arriving far too late, worst in the opening cutscene (run 14b, where the frame also took 200 to
  1550 ms with "0.0 on the GPU" for a minute while the title loaded; standing still afterwards 100 ms, as in
  run 13).
- **Approach**:
  0. **Worked out (2026-11-27, read)**: in `draw.rs` `heap_textures`, a slot whose memory is not mapped
     yet is looked at again after 1, 2, 4 ... frames, up to `most` frames. Without
     `VICTORY_TEXTURE_LOOK_MS`, `most = (4000 / took).clamp(16, 256)`, where `took` is the time since the
     last pass of *any* heap (several a frame), not a frame's time: with passes every 15 to 25 ms that is
     160 to 256 frames, **16 to 26 s at 10 fps**, and longer while loading at 1 to 5 fps. The code's own
     comment says so ("often 256 frames, 13-18 s"). `VICTORY_TEXTURE_LOOK_MS=<ms>` (upstream, off by
     default, never measured here) counts by the frame's time instead: `ms / frame_ms`, between 1 and 256
     frames.
     **Measured**: the line's "last look that found the memory away to the upload" (how late the memory's
     arrival was noticed, at most) is **7.7 s on average in run 13 and 8.6 s in run 14b**, of the 18 s
     those textures took. So about half of the lateness is the layer not looking. (The runtime tells the
     layer of memory it maps, `texture_slots_remapped`; the looks are for what it does not tell.)
     `scripts\compare-runs.ps1` now shows these three numbers ("texture shown, memory there", "texture
     shown after waiting", "memory noticed late by"), over the window.
  0b. **Run 15**: the profile plus `-More @{VICTORY_TEXTURE_LOOK_MS='500'}` (at 10 fps at most 5 frames
     between looks; while loading at 1 fps, every frame). The user watches the opening cutscene and stands
     still as usual. Compare with run 14b (the cutscene) and run 13 (standing still): "memory noticed late
     by" should drop from about 8 s to under 1 s, "texture shown after waiting" by the same, with
     ms/frame unchanged (the looks cost a page-table query each; up to 20,000 slots wait). If it works:
     into the NVIDIA profile, and K6 makes it the default.
  0c. **Run 15 (2026-11-27 02:08, `out\runs\2026-11-27_02-08-12`)**: over the whole run against run 14b,
     "memory noticed late by" 8.6 to **6.6 s** (-23%), "texture shown after waiting" 18.1 to **19.0 s**
     (unchanged), p95 556 to 169 ms, median 121 to 101 ms; textures let go about 12,000 a minute in both,
     and the card had no room for a while (4 passes a minute). Standing still (02:10:42 to 02:12:50 against
     run 13): **96.9 ms**, p95 103 (run 13: 101.6, p95 126), within the spread. So the looks were **not** the
     main cause: a texture still waits about 19 s, mostly for memory that is really not there yet, or for
     room on the card while the cutscene loads. Kept off the profile until a second run shows the p95 gain.
     Next for T1: log, for a sample of waiting slots, how long the memory was away and how long the slot
     then waited for room (`resource::room` false) before its upload; and try Kelvaroq's smaller staging
     budget for cards under 10 GB (`VICTORY_TEXTURE_STAGE_MB=64`).
  0d. **Built (2026-11-27)**: the wait of a slot that waited for its memory is split in two. The texture
     queue keeps when a look first found the memory there again (`descriptor/host.rs` `TextureQueue::found`,
     the field `here`; reset when it is away again; test
     `descriptor::host::tests::when_a_slots_memory_came_back_is_noted`), and `crate::texlate` adds two
     kinds to its line: "of those that waited: written to memory found there" and "found there to the
     upload". `scripts\compare-runs.ps1` shows them as "waited: memory away" and "waited: memory there to
     upload". **Run 17**: the profile alone, nothing else; the user watches the opening cutscene and stands
     still. Then:
     - memory away about the whole 19 s: the game's streaming (or descriptors written long before the
       texture is streamed in, which nobody draws yet). Look at the game's DirectStorage requests next
       (`dstorage.rs`: are reads waiting on our workers?).
     - "there to upload" large: our side (room on the card, the 192 MB budget, the queue): then
       `VICTORY_TEXTURE_STAGE_MB` and the room settings.
  0e. **Run 17 (2026-11-27 02:27, `out\runs\2026-11-27_02-27-20`)**: standing still 99.7 ms, p95 109. Of 6427
     slots that waited: memory away mean 9.9 s (half under 8 s), found there to the upload mean 7.5 s but
     **half under 16 ms and 10% over 32 s**. **Read**: the tail is a measuring fault. A slot uploaded in part
     (`TextureQueue::partly`) or whole and kept for looks (`recheck`) stays in the queue with its first
     write's time, and each later upload of it noted the time since then again. So the "after waiting" means
     of runs 11e to 17 (16 to 19 s) are too high by an unknown amount. **Fixed**: `TextureQueue::noted`
     clears a slot's times once its upload is counted; a new write starts a new wait (test extended).
     **Run 18**: the same as run 17, for true numbers.
  0f. **Run 18 (2026-11-27 02:36, `out\runs\2026-11-27_02-36-53`), the true numbers** (at 02:39, after the
     cutscene): slots that waited for their memory: 21,083, shown after **4.0 s** on average (half under 2 s,
     99% under 32 s), not 16 to 19 s. Split: **memory away 3.4 s** (half under 4 s, 99% under 16 s);
     **found there to the upload 14 ms** (99% under 16 ms); the last look that found it away to the upload
     1.4 s (half under 1 s). Memory there at once: 82,348, 220 ms. **So our upload is not slow**: once the
     memory is there the texture is shown in a frame. What is left is the game's streaming (3.4 s) and our
     noticing its arrival (about 1.4 s of it). Next for T1:
     - repeat run 15's `VICTORY_TEXTURE_LOOK_MS=500` with the fixed measure: the noticing part (1.4 s)
       should drop to well under 0.5 s;
     - **done by the user as run `2026-11-27_02-44-04`** (`VICTORY_TEXTURE_LOOK_MS=500`, against run 18,
       whole runs): memory noticed late 1346 → **213 ms**, memory away 3380 → **612 ms**, textures that
       waited shown after 4.0 → 3.3 s, world median 121 → 103 ms, p95 334 → **122 ms**. Into the NVIDIA
       profile (2026-11-27).
     - the game's streaming: whether reads wait on the layer's DirectStorage workers
       (`crates/victory-hle/src/modules/dstorage.rs`, 16 workers) or on the disk; the frame lines of
       `victory_hle::modules::dstorage` in the log first.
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
- **Result (run 29)**: 1300 MB of buffers and 650 MB of windows on the card: 91.7 against 97.3 ms (within the
  spread), the card still 96% busy, and 183 textures a minute let go for the room. On a 4070 SUPER the same
  change took gameplay from 3 to 21-25 fps (foxhound `2203538`), but that card had the 16 MB minimum; with
  ours at 1 MB since run 8 the bus is not what keeps this card busy. K3 is closed: no change to the 8 GB class.

### G2: The seven refused compute pipelines

- **Measured (every run)**: `host pipeline refused error=The parameter is incorrect. (0x80070057)` for
  `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`,
  `6f225b641c5b0708`, `926c46bab3b86bd6`.
- **Read**: `crates/victory-gpu/src/pipeline/host.rs` (where "host pipeline refused" is logged).
- **Approach**:
  1. `victory translate C:\Games\CTA6-CL\shaders.rpf --validate --pipelines --list` with
     `VICTORY_D3D12_DEBUG=1`: the D3D12 debug layer says why.
  2. Likely causes on NVIDIA: a `WaveSize(64)` attribute (`lower.rs` says NVIDIA refuses it), more than
     32 KB of groupshared (the console has 64 KB of LDS), or a root signature that does not fit. **Kelvaroq
     found the first** on an RTX 5080 (its `documentation.md`: seven compute pipelines refused because they
     need waves of 64; forcing 32 gives wrong results), so G2 is the same work as G1: its patch
     `0052-wave64.patch` (Kelvaroq's `WAVE64_PAIRED`, `emit/bitcode/paired.rs`) runs them paired on 32-lane
     cards, off by default there pending validation.
  3. For each cause a form NVIDIA does take; LDS over 32 KB is the hardest.
- **Run 30**: `2da4beb386509b77` (`CS_AlphTransmissionPrefilterMip`) has its pipeline after the translator fix
  in V1 ("Run 30"); six are left.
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
| S1 | The slowdown after the merge | none: run 13 101.6 ms, within the spread (run 12's 126 ms was the new pipelines or the spread) |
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

### Ideas from Kelvaroq (another NVIDIA fork, read 2026-11-27)

`https://github.com/stellarr-studio/kelvaroq`, cloned to `C:\Users\milan\Documents\kelvaroq` (not built or
run). It is 65 patches (`native/patches`) on `fxceless/victory-fork` revision `f85101b`, which shares history
with this fork (merge-base `a26859f`; this fork is about 615 commits further). Measured on an RTX 5080 at
3840x2160, heavy prologue frames: 255 to 108.5 ms. Its notes are in French in `documentation.md`. Its
patches do not apply here as they are; the ideas do. Compared with this fork:

| Kelvaroq | What it does | Here | Worth it? |
|---|---|---|---|
| 0046, 0048 Kelvaroq's `ASYNC_PRESENT`, Kelvaroq's `FRAMES_AHEAD=2` | the title records the next frame while the submit thread prepares this one, at most two frames ahead; its p50 115.5 to 108.5 ms, **p95 568 to 262 ms**, the title 0.1 ms in present | **missing**; our title waits 30 to 33 ms a frame at presents (runs 11e, 13) | **yes, first** (new WP P1) |
| 0052 Kelvaroq's `WAVE64_PAIRED` | 64-lane compute programs on 32-lane cards, paired (off by default there, "pending physical GPU validation") | missing; our G1 (3 shaders) | yes, with G1 |
| documentation, 0047 | **the seven refused compute pipelines need waves of 64**; forcing 32 would give wrong results | our G2 | answers G2's question: same work as G1 |
| 0041 Kelvaroq's `MESH_LAUNCH`, Kelvaroq's `CARD_HASH_WIDE` | an amplification stage reads and bounds each indirect mesh record on the card, instead of a pass of ours with two full waits per draw; its card busy 78 to 35%, p50 198 to 120 ms. The card's hash of a 64 KB block with 64 threads | partly: we bound only about 160 indirect commands a frame (runs 13, 14b), so most of the gain is already ours; the wide hash is not checked | check our card hash first (K5) |
| 0044, 0045 copies in the process, `GetWriteWatch` once per reservation | `rep movsb` with a fault handler instead of `ReadProcessMemory` | **already here** (`safecopy.rs`); our write-watch asks cost about 5 ms a frame | no |
| 0038 to 0040 direct constants, ReBAR copies, copy queues | table constants read on the card; read-only copies in CPU-visible VRAM | GPU upload heaps exist here (`host.rs`, `shadow.rs`); constants still copied (12,000 a frame, F4) | maybe, with F4 |
| 0054 Kelvaroq's `TEXTURE_EVICT_FRAMES`, Kelvaroq's `TEXTURE_LEVEL_BUDGET` | reclaims host copies no live slot names, for waiting uploads | not checked against ours | maybe, with T1 and L1 |
| 0056 DXR | builds and traces ray-tracing structures | the builder is off here (no ray tracing wanted) | no |
| 0063 Kelvaroq's `UMA` | gives the card the game's memory as on the console, instead of copying every frame | not here; theirs is still "in testing" and 86 KB of patch on an old base | watch, not now |
| launcher profile | for cards under 10 GB VRAM: `VICTORY_TEXTURE_STAGE_MB=64`, `VICTORY_CARD_BUFFERS_MB=256` | ours: stage 192 MB, card buffers from 1 MB (K3) | a run to compare (T1/K3) |

### What is needed from the user

- **Starting the game** for each run, with the command the session sets up, and saying when you stand
  still. Always the same place (the first place after the intro).
- **Keeping the game off** while a session runs `victory replay`, and permission before each replay.
- **Judging the picture** for V1, L1, M1 and T1.
- **Permission** before anything is committed; **pushing** to GitHub.
