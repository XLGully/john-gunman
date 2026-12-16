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
