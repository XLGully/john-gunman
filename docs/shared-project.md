# Quiet Diplomacy | shared working notes

Use this repository root in both Codex and Claude Code. This checkout began as a snapshot of the Desktop project, including uncommitted source and art. The Desktop checkout is independent. Review changes before bringing work across. Only one editor should change a given file at a time.

## Creative decisions

Operation Quiet Diplomacy is the mission. John Gunman and Steve Military belong to B.I.C.E.P.S. Viktor Trenbolov leads men from his former Anabolian command. Keep the Swiss assistance exchange in [the briefing](quiet-diplomacy.md). The game remains a four-player co-op project. The briefing is a draft and does not replace multiplayer rules.

## HUD

Open [Arcade Lab](Arcade-Lab.html) in a browser. Compare the ten layouts, edit the medal table and export medals.json. The suggested names are drafts. The live prototype still uses its existing five body stages and unlimited primary ammo. The first five named thresholds use 5, 10, 20, 35 and 50. The two higher ones are proposals.

## Game feel and effects

Make actions feel punchy, especially during four-player hordes. Give impacts a crisp flash and a short burst of particles. Explosions should expand fast, then leave a little smoke that clears quickly. Keep enemies, teammate silhouettes, the reticle and medal feedback visible. Reserve the biggest effects for Pure Aura.

Keep the cost predictable when many effects overlap. Cap simultaneous emitters and lights, reduce distant effects first and compare frame times in the same busy scene before and after changes. Distinguish headless logic checks from actual rendering performance.

## Local development

In PowerShell at the repository root run `./tools/Studio.ps1 Check`. Other actions are Import, Test, Play, Editor, Blender and BlenderTest. Run Import before the first Test. Set GODOT_BIN and BLENDER_BIN if your local paths differ. Headless runs use .local for editor settings and logs. Open godot/project.godot in Godot. Original GLB source models live in art-source, which Git ignores.

To apply approved labels, run `python tools/medals.py path/to/medals.json` followed by `./tools/Studio.ps1 Test`. The import replaces only medals.named_streaks. Voice lines stay in godot/data/announcer.json.

Use git status before starting work. The desktop remote points to the original checkout with pushing disabled. The intended origin is XLGully/quiet-diplomacy. Verify remote availability before syncing. No local sign-in settings or accounts are shared by this folder.
## Studio HQ and version checks

Use this checkout for the working game. The desktop John Gunman shortcut and **Launch current** point at its godot directory. The older Desktop source tree, dated work folders and .local/reference-* are separate copies. Never choose a source by directory timestamp.

Run **Open Studio HQ.cmd** from this root on Windows with Python 3.11+, Git and Godot 4.5.1. Keep its local server window open. GODOT_BIN can override the engine location. The Build & audio page reads the actual working files. Launch current saves pending settings and shows the content ID in the game window title. Launch reference runs the pinned GitHub snapshot b2b49fa in its own directory. Both use the normal Godot user profile if the game name matches. Existing browser notes are tied to the browser origin. Keep the old file-based Studio available for those notes.

Before editing compare the Studio path with the shortcut and check git status. Local master started at 0263285 and contains substantial staged, unstaged and untracked work. The last fetched origin/main is a comparison point. A clean checkout of that branch would miss local game systems. Do not replace this tree with it. Use Refresh versions after outside edits. Local revisions start at v1.0 for the initial reference. The short content IDs identify matching versions across machines. History records observed changes, not restorable builds. Local history is in .local/studio-builds.json. The version check skips tests, editor plugins and import metadata.

Settings live in godot/data/studio.json. Replacement WAVs live under godot/audio/studio and are selected by content ID. Restore clears the assignment and keeps the audio on disk. F1, F3 and F4 also respect local player preferences. Use python studio-hq/test/verify_desk.py for the isolated API test and run smoke_test.gd, john_voice_hud.gd, studio_mix.gd and gun_ramp_test.gd under Godot headless with an explicit log file.
