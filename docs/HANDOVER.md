# Handover: where the NVIDIA work stands (2026-11-28, day)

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
  `target\diag\victory.exe`; it fails while a run holds the exe). Translator version 6; the shader cache holds
  it (`victory shaders`, about two minutes, only after a version bump).
- Beside the repository, read only: three other forks, `C:\Users\milan\Documents\kelvaroq`,
  `...\trustno1` (trustno1-coder/VIctory-NVIDIA) and `...\sley` (Spaghetih/victory-sley-fork); earlier
  studies of this repository and its runs, `C:\Users\milan\Documents\Codex\2026-11-27\kan\outputs\`; the
  user's notes per run, `out\PROBLEMEN.md` (git-ignored). The plan's section 5 says what each fork gave.

## Uncommitted in the working tree

The user has not asked for a commit yet. On top of `2283c5a`, built and tested (tests and the asset policy
pass), none of it run in the game except the leak fix:

- the RAM leak of long sessions fixed (`descriptor.rs` `without_filler`, plan C5; confirmed in run 45);
- memory: room on the card (`VICTORY_VRAM_HEADROOM_MB`), empty texture blocks bounded by the budget, idle host
  lists and our waiting lists let go after 10 s, lists' `Indirects`/`states`/`notes` give back room, the heap
  pass deduped; lists fitted to recordings (`VICTORY_LIST_FIT`, off), lists given back early
  (`VICTORY_THIN_BACK_EARLY`, off), shorter rests for shared pieces (`VICTORY_SHARED_REST_MS`);
- the submitting thread: new host lists left open (`VICTORY_FRESH_OPEN`), a submission's batch kept per thread;
- pipelines: one host pipeline shared by the title's pipelines with the same key (`VICTORY_PIPELINE_SHARE`);
- diagnostics: asks while the title runs (`VICTORY_ASK_DIR`, `scripts/ask.ps1`), the heap profile by site
  (`VICTORY_ALLOC_SITES`), the growth line, the memory map, a refused wave64 program's instruction;
- scripts: the launcher (`scripts/launcher.ps1`, `.cmd`), `watch-run.ps1 -LiveSeconds` and `-Replay`,
  `ab-summary.ps1`, `ask.ps1`, `play-logged.ps1` (the `ask` folder and the capture trigger in every run);
- these documents, the README and the plan.

The plan's section 1 ("Built, not run yet") lists each with its file and the switch that undoes it.

## Run 46 (T1) done; next: run 47 confirms the leak fix

Run 46 (`2026-11-28_20-12-21`): the headroom worked (card 6.7 GB against 7.1, textures let go 470 a minute
against 1,157), RAM no gain (24.7 GB) and a new leak standing still (+90 MB a minute, host lists +40 a minute):
our waiting lists that `give_back_list` let go were never freed (plan section 4, run 46). Fixed in
`list/thin.rs`. Run 47 (`2026-11-28_20-33-05`) confirmed it: standing still +9 to 13 MB a minute, host lists
flat at ~1,930, the 2 GiB block gone; private 23.6 GB against 24.5 in run 45, the card 6.65 GB against 7.14,
textures let go 261 a minute against 1,157 (plan section 4). Next: T23 (`-RayTracing`).

## Ready for run 46 (T1) (done; kept for the steps)

Everything built that is on by default, in one run, against run 45. **The user starts it**:

```powershell
scripts\launcher.ps1 -NoGui -Exe C:\Games\CTA6-CL\game_scarlett_master.exe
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

After it: run 47 T23 (`-RayTracing`, the title's own light), run 48 T2, run 49 T3, run 50 T8 (plan section 2.1).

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
