# Handover: where the NVIDIA work stands (2026-11-27)

For a new session (or a new person) picking up this fork. Read this first, then
[PLAN-NVIDIA.md](PLAN-NVIDIA.md) sections 0, 1 and 3. The plan has every measurement and
work package in detail; this page is the short version and the practical knowledge that
is not in the code.

## The setup

- This repository: `C:\Users\milan\Documents\VIctory-Milanotje-Nvidia`, branch `a-publier`
  (pushed to `origin`, `https://github.com/Milanotje/VIctory-Milanotje-Nvidia`). Upstream is the
  remote `upstream` (`Belobug/VIctory-Belobug-AMD`, branch `a-publier`); merged last at `aaf0f31`.
- The game: `C:\Games\CTA6-CL\game_scarlett_master.exe` (`victory.toml` points there, git-ignored).
- The PC: Ryzen 7 5800X, 32 GB RAM (pagefile 32-48 GB), RTX 3070 8 GB, driver 621.40, 1080p.
- Build: `cargo build --locked --profile diag -p victory --features diagnostics` (about 1 minute,
  `target\diag\victory.exe`). Shader cache rebuilt for translator version 3 on 2026-11-27
  (`target\diag\victory.exe shaders`, 3 minutes).
- Other material, outside the repository: a second NVIDIA fork, Kelvaroq, cloned to
  `C:\Users\milan\Documents\kelvaroq` (65 patches on `fxceless/victory-fork`; its ideas are compared
  in the plan, "Ideas from Kelvaroq"); a third, trustno1-coder/VIctory-NVIDIA (foxhound base, its history
  merges many forks), cloned to `C:\Users\milan\Documents\trustno1` (runs 28 to 30 took from it); an independent review of the code and runs in Dutch,
  `C:\Users\milan\Downloads\VIctory-codeonderzoek.md` (its points are in the plan under F6 and
  "Other points of the independent review"); the user's local notes per run, in Dutch,
  `out\PROBLEMEN.md` (git-ignored).

## How a run goes

1. **The user starts the game; a session never does** (an unsigned download). Give the exact command:
   `scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -More @{NAME='value'}`.
   The NVIDIA profile in that script is applied automatically.
2. Follow it with the Monitor tool on `powershell -NoProfile -File scripts/watch-run.ps1` (attaches
   to a running run or waits for the next folder under `out\runs\`).
3. **Check `out\runs\<time>\settings.txt` that the switch is really there** (run 14 was started
   without it).
4. When the user says they stand still ("ik sta stil"), note the local time; after about two minutes
   compare: `scripts\compare-runs.ps1 <run a> <run b> -From1 hh:mm:ss -To1 ... -From2 ... -To2 ...`
   (local times). Runs with nothing changed spread **94 to 112 ms**: smaller differences are noise.
5. One change per run. Write the result into the plan's runs table and the package.

Other rules: commit only when the user asks (they now also ask to push: `git push origin a-publier`);
everything on GitHub in English, the conversation in Dutch; `cargo test --workspace` and
`cargo xtask policy` before a commit (the test `xtask switches::documented_switches_are_read` fails
when a document names a `VICTORY_...` switch the code does not read); never commit game files;
`victory replay` reset the video driver three times on this card, ask before trying it.

Practical: in Windows PowerShell `git commit -F -` does not work, write the message to a file. In
double-quoted PowerShell strings a backtick escapes the next character, so Markdown backticks in
`-replace`/`.Replace()` strings get lost; use the Edit tool for such text. The test
`watch::port7_tests::no_write_is_lost_with_port_7` failed once under load and passes alone.

## Where it stands

- **Frame time standing still**: 94-112 ms (about 10 fps), started at 249 ms. The card is 96% busy
  and the submitting thread works about 90 ms a frame; those two set the frame.
- **The NVIDIA profile** (`scripts\play-logged.ps1`): `VICTORY_SHARED_POOL=1`,
  `VICTORY_PIPELINE_SLOW_WORKERS=5`, `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`,
  `VICTORY_CARD_BUFFERS_MIN_MB=1`, `VICTORY_TEXTURE_MAX=512`, `VICTORY_TEXTURE_LOOK_MS=500`.
- **Measured and not worth it**: `VICTORY_LEVELS_ON_DEMAND=1` (card far over budget),
  `VICTORY_TEXTURE_ROOM_PERCENT=80` (black rooms), `VICTORY_SUBMIT_FRAMES=2` (no gain).
- **Late textures (T1)**: a texture whose memory the game has not streamed in yet is shown after about
  3.3 s; once the memory is there, the layer shows it within a frame. Earlier figures of 16-19 s were
  a counting fault, fixed in `d4e20ac`.
- **Black phone and window (V1)**: the window and the phone's body fixed in run 30: the translator dropped
  `CS_AlphTransmissionPrefilterMip` (`2da4beb386509b77`), so glass read a zero texture. Open: the phone's
  screen, and the window too clear in the cutscene (plan, V1 "Run 30"). The screen's app is drawn into a
  736x1280 target (run 31) that nothing reads by its handle or through a placed view (run 32).
- **Runs 28 to 30** (from the trustno1-coder fork): four small patches kept (submit thread 94 to 81 ms, frame
  within the spread); more card room for buffers and windows (K3) gains nothing on 8 GB and costs textures.

## What to do next, in order

1. **Run 20, F6: done** (`2026-11-27_10-08-15`). `VICTORY_PLACED_ORDER=1` halves the submit thread's
   wait for the fill at `0x992738280` (52 to 23 ms a frame), but the frame stays within the spread
   (95.5 ms; the card is 97% busy) and the cutscene's texture glitches get worse. Stays off; F6 waits
   until the card has room (plan, F6 "Result").
2. **V1, run 33 (ready, built)**: `scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe
   -More @{VICTORY_TARGET_WATCH='736x1280'}`, watch to the phone, then read the log's "a title texture in a
   watched target's memory" lines (plan, V1 "Run 32"). Later: the window's look in the cutscene against
   foxhound's reflection stand-in (its commit `2db59d4` and five after it, a port).
   Keep the game's window in front during a run: when it loses focus the layer ends the title ("window
   closed: suspending the title", runs 31a and 32).
3. **K6**: the profile's settings as defaults in code for cards up to 8 GB. **L1**: the texture cap
   only for the world, so loading screens are sharp.
4. **RAM (E1)**: `VICTORY_WINDOW_KB=1024` against the 4096 default (3.3 GB of windows).
5. Later: T1 streaming (DirectStorage workers), G1/G2 (waves of 64; Kelvaroq's patch 0052), M1 (mouth),
   K2 (replay), F2-F4, the measuring fixes the review found in `compare-runs.ps1`.
