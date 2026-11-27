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

User reference during the 22-17-44 run: in the playable room, a close side view shows the marked area from the temple across the hairline to just above the ear. The blue dotted boxes are annotations. Use this viewpoint for the next skin/hair comparison. Run 43 cleared the squares in its tested shot; the cause of the marked appearance here is open, including whether it is related to B7 or B8.

User clarification: when glass is behind the character, the part of the hair seen against the glass looks grainy. A distinct edge is visible where the background changes. For B8, compare adjacent parts of the same hairline on either side of the glass edge in the playable room. The screenshot establishes the symptom; the responsible render pass is still unknown.

B8 close-up: directly above the ear, the grain forms adjacent patches with straight horizontal and vertical boundaries. A narrow, smoother vertical strip separates two patches. Use those internal edges as landmarks when comparing intermediate images; the close-up alone does not identify the pass.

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

## What to do next

1. **B8**: the glass over Lucia: target dumps of the window shot, the glass pass's depth state.
2. **Loading (plan C4)**: two runs with `-TextureStore`; the launcher makes the pipelines before each start.
3. **RAM (plan C1)**: `-More @{VICTORY_WINDOW_KB='1024'}`.
4. Then B1/B2 (the phone, the faces) and A3 (rank the card's passes).
