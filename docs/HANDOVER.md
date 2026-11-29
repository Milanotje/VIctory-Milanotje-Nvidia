# Handover: where the NVIDIA work stands (2026-11-29, evening, after run 73)

For a new session (or a new person) picking up this fork. Read this first, then
[PLAN-NVIDIA.md](PLAN-NVIDIA.md) sections 0 to 2 and the work package you are given. The user's goals, in
order: RAM down to 16 GB, room left on the card, the picture as close to the console's as possible, then the
frame rate. The plan was rewritten on 2026-11-28; its earlier history is in git
(`git show 2283c5a:docs/PLAN-NVIDIA.md`, before that `2218b60`).

## The setup

- This repository: `C:\Users\milan\Documents\VIctory-Milanotje-Nvidia`, branch `a-publier`
  (`origin` is `https://github.com/Milanotje/VIctory-Milanotje-Nvidia`). Upstream is the remote `upstream`
  (`Belobug/VIctory-Belobug-AMD`, branch `a-publier`); merged last at `aaf0f31`.
- The game: `C:\Games\CTA6-CL\game_scarlett_master.exe` (`victory.toml` points there, git-ignored).
- The PC: Ryzen 7 5800X, 32 GB RAM (page file 32-48 GB), RTX 3070 8 GB, driver 621.40, 1080p.
- Build: `cargo build --locked --profile diag -p victory --features diagnostics` (about 1 minute,
  `target\diag\victory.exe`; it fails while a run holds the exe). Translator version 7; the shader cache holds
  it (`victory shaders`, about two minutes, only after a version bump).
- Fetched as read-only remotes: `trustno1` (trustno1-coder/VIctory-NVIDIA), `mahan` (MahanYTT/VIctory-NVIDIA-Next,
  on readmet3xt-lab's foxhound) and `sley`; never pushed to.
- Beside the repository, read only: three other forks, `C:\Users\milan\Documents\kelvaroq`,
  `...\trustno1` (trustno1-coder/VIctory-NVIDIA) and `...\sley` (Spaghetih/victory-sley-fork); earlier
  studies of this repository and its runs, `C:\Users\milan\Documents\Codex\2026-11-27\kan\outputs\`; the
  user's notes per run, `out\PROBLEMEN.md` (git-ignored). The plan's section 5 says what each fork gave.

## Where it stands

Committed and pushed up to `2120d941` (`a-publier`, after run 74), the research of 2026-11-29 (afternoon) included. Runs 46
to 71 are in the plan's section 4. The frame is 75-80 ms standing still without rays (run 71: 75.0 ms), 101 ms
with them; the card is 99 % busy and sets it.

- **A4 solved** (run 57): the fills of constants behind a copy at its place are read on the card at their place
  (`host/place.rs` `place_constants`) and submissions are cut behind the copy's list (`VICTORY_PLACED_ORDER=1`);
  the submitting thread no longer waits for flights.
- **A3**: the decal heap's defragmentation left out (`VICTORY_SKIP_PIPELINES=02384a60fda6f2d0`, runs 60b-64:
  85.1 to 79.4 ms). Ranked again in run 65: the trees' culling on top (4.5 ms), then the probes; the timing
  run's 21.5 ms of the title's lists outside their commands is mostly the timing's own.
- `VICTORY_CARD_AWAKE` is no longer set by the launchers (run 66, as trustno1-coder did).
- **RAM** (run 67, the research of plan C6): preludes pooled (`VICTORY_PRELUDE_POOL`), allocators taken anew
  every 30 s (`VICTORY_ALLOCATOR_TRIM`), the window grid 1 MiB with tails, the shared pool's rest 1 s,
  `VICTORY_D3D12_DRED=faults`: private 24.0 to 21.6 GB, the working set 22.9 to 20.6 GB, the frame no slower.

All of these are in the NVIDIA profile (`play-logged.ps1`). Next (plan C6 and 2.1): whose are the five private
1 GiB blocks (4.1 GB; they come with the title's loading), the 86 blocks of 32 MB that appeared in run 67,
windows without their double copies (759 MB); for the card T12 (`VICTORY_UP_QUEUE`, the preludes' uploads on a
copy queue); foxhound's early depth test and write-combined switches as ports.

**2026-11-29 (day), the research of RAM and ray tracing** (plan C6 and B10; built, tested, not run): the title's
ray tracing with trustno1-coder's three fixes of the structures' sizes and pages (`dxr.rs`,
`VICTORY_BVH_SIZE_ANSWER` on with the builder, `VICTORY_BVH_SIZE_COPY=1` by the launcher's `-RayTracing`,
`memory.rs` `replaced`) and the node test as the GPU vendor's own emulation has it (translator 7); and
`VICTORY_BIG_ALLOCS=1`, which names who reserves the big private blocks. Next: runs 68 (T26, RAM: whose are the
blocks) and 69 (T27, ray tracing), plan section 2.1.

**Runs 68 to 71 done** (plan section 4; committed and pushed at `26ecf0c`): the five 1 GiB blocks are the NVIDIA
driver's (four of command memory, reserved from our `Host::new_list` and `Host::submit`, 3.2 GB; one its compiler's).
Ray tracing runs at 101 ms a frame standing still (run 48: 136; without rays 75-82), the structures' sizes right
standing still, but in the loading copies land on each other (59-80 MB written over) and the card is full (textures
wait 5-6 s for room); private 24.5 GB with rays. T28 (`VICTORY_MEMORY_CARD_MB=768`) and T12 (`VICTORY_UP_QUEUE`)
gave nothing and stay off.

**2026-11-29 (afternoon), the research after them** (plan C6 and B10; built, tested, not run; uncommitted): the
host lists are the biggest share of the PC's memory (1,911 alive; write-combined 8.4 GB and the driver's 3.2 GB
go with them): `VICTORY_LIST_LAZY=1` (no new host list for a submitted list until its reset) and
`VICTORY_LIST_LAG=<flights>` (lists that ran no longer wait the objects' 64-flight bury lag); for ray tracing the
line `compacted sizes at the builder's call` (which queries were answered), `VICTORY_BVH_SIZE_COPY=2` (the
title's copies out of the size slots taken at its call: in the loading the ring of 387 slots comes round within
a frame, so a copy done after its list had run read the next structure's size) and
`VICTORY_AMBIENT_RT=<least>,<most>` (the stand-in keeps the traced light in a band while rays run).

**Run 72 (T29) done** (plan section 4): with rays, standing still, private 24.4 to 22.2 GB (host lists 1,911 to
about 980, the driver's command memory 3.2 to 2.4 GB), flat; the frame 101.8 to 92.9 ms in one run with 7 % fewer
draws (to confirm). Every compacted-size query answered; the loading's overlaps 74 to 42 MB, not gone. The picture
looked good, but textures load slowly: 646 MB kept for render targets that never came (1,900 less their 1,254)
put the card over the line where idle textures are let go, 234 a minute, 158 made again. Built after it (run in 73,
off by default after 74): that room is given up once the targets have settled (`VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS`,
readmet3xt-lab `21b040da`). Next: run 73 (T30, plan section 2.1), which also confirms the frame.

**Run 73 (T30) done** (`2026-11-29_18-36-43`, plan section 4; committed with run 74 at `2120d941`): the targets' room
was 0 standing still and textures made again fell from 158 to 9 a minute. The frame 100.1 ms with 6 % more draws:
run 72's 92.9 ms was the place or chance, the list switches make the frame neither faster nor slower. Private
23.0 GB (72: 22.2, runs 69/70 without the list switches: 24.4-24.5); host lists ~950 alive and the driver's command
memory 2.4 GB again, so `VICTORY_LIST_LAZY=1` and `VICTORY_LIST_LAG=8` hold. The 0.8 GB over run 72 is the PC's
memory shared with the card (7.8 against 7.1 GB: more write-combined and kernel-mapped 64 MB blocks), likely the
textures the room no longer pushes off (a guess). The first cutscene stalled for up to 4.1 s a frame (72: 1.05),
the title itself not submitting while the PC had about 2 GB free. One run: run 74 (T31) is the same with
`VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=0`. After run 73 (the user's choice) `VICTORY_LIST_LAZY=1` and
`VICTORY_LIST_LAG=8` are in the NVIDIA profile (`play-logged.ps1`); run 74 was started before that, with them in
its `-Extra`.

**Run 74 (T31) done** (`2026-11-29_18-53-48`, plan section 4): run 73 with the room kept for the run
(`VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=0`). Private 22.6 GB (73: 23.0, 72: 22.2), the memory shared with the
card 7.4 GB (73: 7.8), the cutscene's longest frame 0.8 s (73: 4.1), the frame 94.6 ms (73: 100.1); but textures
made again 108 a minute (73: 9). Giving the room up costs some 0.4-0.8 GB of RAM and likely the cutscene's stalls
(one run against two), and textures that waited did not show sooner: off by default since (the user's choice;
`-Extra 'VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=20000'` turns it on). Textures with rays still load slowly (the
card full); a smaller fixed room (`VICTORY_CARD_ROOM_FOR_TARGETS_MB` below 1,900) is not measured yet.

## Run 46 (T1) done (kept for the history)

Run 46 (`2026-11-28_20-12-21`): the headroom worked (card 6.7 GB against 7.1, textures let go 470 a minute
against 1,157), RAM no gain (24.7 GB) and a new leak standing still (+90 MB a minute, host lists +40 a minute):
our waiting lists that `give_back_list` let go were never freed (plan section 4, run 46). Fixed in
`list/thin.rs`. Run 47 (`2026-11-28_20-33-05`) confirmed it: standing still +9 to 13 MB a minute, host lists
flat at ~1,930, the 2 GiB block gone; private 23.6 GB against 24.5 in run 45, the card 6.65 GB against 7.14,
textures let go 261 a minute against 1,157 (plan section 4). Next: T23 (`-RayTracing`).

## How a run goes (the steps of run 46, still the pattern)

**The user starts it**; pass the launcher's choices on the command line, since `-NoGui` takes the ones the GUI
last saved (run 58):

```powershell
scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -Console series-s -RayTracing:$false -Resolution auto -RenderScale auto -DlssPreset default -FpsCap title
```

(`-PrintCommand` shows what it runs: `play-logged.ps1` with the Series S profile and
`VICTORY_VRAM_HEADROOM_MB=512`; DLSS is on because the Streamline files are in `Documents\streamline`.)

1. Before the start, arm the Monitor tool on `powershell -NoProfile -File scripts/watch-run.ps1 -LiveSeconds 30`.
2. When the run's folder appears, check `out\runs\<time>\settings.txt`: `VICTORY_VRAM_HEADROOM_MB=512`,
   `VICTORY_ASK_DIR`, `VICTORY_CAPTURE_TRIGGER=1`, the NVIDIA profile, `VICTORY_DLSS`.
3. The user goes to the first place after the intro and stands still for ten minutes; note the local time when
   they say so. Ask `scripts\ask.ps1 memory` after two and after nine minutes, `scripts\ask.ps1 profile 20` once in
   between (E5).
4. Read against run 45 (`2026-11-28_01-41-23`, standing still from about 01:50 to 01:59 local): private and
   working set and their growth, the write-combined bytes of the memory map, `host lists alive` (2,046 in run 45),
   `host lists idle now ... let go`, `lists of ours waiting ... let go`, `shared` on `host pipelines all made`,
   `new host lists ... left open per frame`, the card in use and `video memory` (the headroom), textures let go and
   late; the frame with `scripts\compare-runs.ps1` against runs 38 to 42 (DLSS).
5. A picture check (plan rule 7) and the six shots of plan section 2.4, with `scripts\ask.ps1 capture` at each.
6. If something breaks, take back the three riskiest one at a time: `-Extra 'VICTORY_LIST_IDLE_MS=0'`,
   `'VICTORY_FRESH_OPEN=0'`, `'VICTORY_PIPELINE_SHARE=0'`.
7. Write the result into the plan (section 4 and the work packages).

For speed: a run with `VICTORY_CARD_AWAKE=turns` or `VICTORY_AB=10,<switch>` compares in one run
(`scripts\turns-summary.ps1`, `scripts\ab-summary.ps1`); otherwise three runs a side, alternating.

## The rules that matter most

1. **The user starts the game; a session never does, also not when asked** (an unsigned download). Give the
   exact command. Allowed without a run: `victory config`, `inspect`, `shaders`, `translate`, `warm`, and `run`
   without `--execute`. `victory replay` resets the video driver on this card: only with the user's permission.
   Closing the game when the user asks: end the `victory` process after 90 s.
2. The game's window must stay in front: when it loses focus the layer ends the title.
3. Never build or test while the user measures. A speed claim needs three runs a side, alternating, or an A/B
   run confirmed by a second one; unchanged runs spread from 94 to 112 ms. One run is enough for a picture check
   or a memory figure.
4. Commit and push only when the user asks (`git push origin a-publier`); `cargo test --workspace`,
   `cargo test -p xtask` and `cargo xtask policy` before a commit; never commit game files. Everything on GitHub
   in English, the conversation in Dutch.

The plan's section 0 has all of them and how a run goes.

## Practical

- In Windows PowerShell `git commit -F -` does not work: write the message to a file. In double-quoted
  PowerShell strings a backtick escapes the next character; use the Edit tool for Markdown.
- Three tests fail now and then under load and pass alone (plan rule 4).
- A commit taken from another fork may not stand alone (sley's `3f858d0` carried a stray conflict marker;
  `32aceeb` needed helpers no tree here has): build and test after each.
- A document that names a `VICTORY_...` switch the code does not read fails
  `switches::documented_switches_are_read` (xtask).
- The B8 captures of 2026-11-27 (the glass over Lucia) are summed up in the plan's B8.
