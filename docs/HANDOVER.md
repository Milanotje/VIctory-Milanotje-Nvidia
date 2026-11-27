# Handover: where the NVIDIA work stands (2026-11-27, afternoon)

For a new session (or a new person) picking up this fork. Read this first, then
[PLAN-NVIDIA.md](PLAN-NVIDIA.md) sections 0 to 2 and the work package you are given. The plan was
rewritten from scratch on 2026-11-27; its earlier history is in git (`git show 2218b60:docs/PLAN-NVIDIA.md`).

## The setup

- This repository: `C:\Users\milan\Documents\VIctory-Milanotje-Nvidia`, branch `a-publier`
  (pushed to `origin`, `https://github.com/Milanotje/VIctory-Milanotje-Nvidia`). Upstream is the
  remote `upstream` (`Belobug/VIctory-Belobug-AMD`, branch `a-publier`); merged last at `aaf0f31`.
- The game: `C:\Games\CTA6-CL\game_scarlett_master.exe` (`victory.toml` points there, git-ignored).
- The PC: Ryzen 7 5800X, 32 GB RAM (pagefile 32-48 GB), RTX 3070 8 GB, driver 621.40, 1080p.
- Build: `cargo build --locked --profile diag -p victory --features diagnostics` (about 1 minute,
  `target\diag\victory.exe`; it fails while a run holds the exe). **Translator version 6** since this
  session: run `target\diag\victory.exe shaders` (3 minutes) before the next game run.
- Beside the repository, read only: three other forks, `C:\Users\milan\Documents\kelvaroq`,
  `...\trustno1` (trustno1-coder/VIctory-NVIDIA) and `...\sley` (Spaghetih/victory-sley-fork); four
  studies of this repository and its runs in Dutch, `C:\Users\milan\Documents\Codex\2026-11-27\kan\outputs\`;
  the user's notes per run, `out\PROBLEMEN.md` (git-ignored). The plan's section 5 says what each gave.

## How a run goes

1. **The user starts the game; a session never does, also not when asked** (an unsigned download).
   Give the exact command: `scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe
   -More @{NAME='value'}`. The NVIDIA profile in that script is applied automatically.
2. Follow it with the Monitor tool on `powershell -NoProfile -File scripts/watch-run.ps1`.
3. **Check `out\runs\<time>\settings.txt` that the switch is really there.**
4. The game's window must stay in front: when it loses focus the layer ends the title.
5. When the user says they stand still ("ik sta stil"), note the local time; after about two minutes
   compare with `scripts\compare-runs.ps1 <run a> <run b> -From1 hh:mm:ss -To1 ... -From2 ... -To2 ...`.
   Nothing changed spreads **94 to 112 ms**. **A speed claim needs three runs a side, alternating**;
   one run is enough for a picture check.
6. Write the result into the plan (section 4 and the work package).

Other rules: commit and push only when the user asks (`git push origin a-publier`); everything on GitHub
in English, the conversation in Dutch; `cargo test --workspace` and `cargo xtask policy` before a commit;
never commit game files; `victory replay` resets the video driver on this card, ask first.

Practical: in Windows PowerShell `git commit -F -` does not work, write the message to a file. In
double-quoted PowerShell strings a backtick escapes the next character; use the Edit tool for Markdown.
Two tests (`watch::port7_tests::no_write_is_lost_with_port_7`,
`timeline::report::tests::real_waits_are_recorded_with_who_ended_them`) fail now and then under load and
pass alone. A commit taken from another fork may not stand alone (sley's `3f858d0` carried a stray
conflict marker; `32aceeb` needed helpers no tree here has): build and test after each.

## Where it stands

- **Frame time standing still**: 94.5 ms (run 30), started at 249 ms. The submitting thread works about
  86 ms a frame and waits 51 ms of it for the card, whose queue is full ("96% busy").
- **Run 34, the host FidelityFX upscaler**: 84.5 ms (94.5) and the 21 MB buffer gone, but the picture is soft
  with artefacts around moving things: not kept until that is fixed (plan A1). It replaces the console
  upscaler, which ran as translated shaders on the card, with AMD's PC DLL (in
  `C:\Users\milan\Documents\fidelityfx\`, `VICTORY_FIDELITYFX_DIR`; FSR 3.1.6 on this card). The 21 MB title
  buffer that went up and back over the bus each frame (46% of all copy traffic) was that upscaler's.
- **The picture**: the window's frosted glass is back (run 30). The phone's screen stays black although its
  app is drawn into a 736x1280 target (runs 31 to 33; plan B1). Faces of coloured blocks: try
  `VICTORY_TEXTURE_NO_WAIT=0` (plan B2).
- **Runs 35 and 36**: FSR's jitter and vectors are right; sharpening (`VICTORY_FFX_SHARPNESS`) helps; leaving
  out the heat-haze pass helps a little; FSR 3.1 still smears hair and moving edges (the title gives no reactive
  mask) and its 450 MB make the cutscene load late.
- **DLSS (runs 37 to 42) is the upscaler now**: NVIDIA's four Streamline DLLs (signed, from
  `streamline-sdk-v2.14.16.zip`) are in `Documents\streamline`, and the launcher turns DLSS on when they are there
  (`-NoDlss` for a baseline). Three runs a side: **86.6 ms** median against 94.3, no textures let go, the hair
  much better. Streamline sees our presents through a swap chain proxy (no "presentCommon" error any more).
- **The trustno1 merge (run 43)**: the volumetric light widened (the squares on skin and hair gone, B7), raw views
  clamped, slot heaps kept apart, the violet probe filter; fullscreen and mouse capture as switches. Translator 5; translator 6 gives three of the four refused compute pipelines theirs (plan B4).
- **Left in the picture**: the window's glass laid over Lucia in front of it (plan B8), the phone's screen (B1).

## What to do next

1. **B8**: the glass over Lucia: target dumps of the window shot, the glass pass's depth state.
2. **Loading (plan C4)**: two runs with `-TextureStore`; the launcher makes the pipelines before each start.
3. **RAM (plan C1)**: `-More @{VICTORY_WINDOW_KB='1024'}`.
4. Then B1/B2 (the phone, the faces) and A3 (rank the card's passes).
