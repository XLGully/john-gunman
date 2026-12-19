# Level kit: build your own levels

Pieces that click together in Godot. Levels saved in `godot/world/kit/levels/` show up in the game's level picker (F2) by themselves.

**Numbers:** a level's number is the front of its file name (`09_splash_course` is level 09 everywhere). New level gives yours the next free one, from 16. To reorder, rename the file. Keep numbers out of the title. 12 to 15 are the older levels built in code.

## Make a level

1. Open the project in Godot. Click the **Level Kit** tab, next to Scene and Import, top left.
2. Type a name, press **New level**. You get a tunnel, a room, a player start, a fight and two enemy doors. Press **F** over the 3D view to look at it.
3. Click a piece in the panel. It joins on at the **orange arrow**. Click again to keep building from the new end.
   - **Next opening** moves the arrow to another doorway.
   - Click any piece in the 3D view to build from there instead.
4. Press **Play** (or F6).

Ctrl+Z undoes everything. **Check** lists anything missing.

## Good to know

- **Dragging snaps.** Drag a piece near another opening and let go. Untick **Snap** for free placement.
- **Unused doorways wall themselves up**, and open when something joins.
- **Gantry railings** appear on every open edge, open up where you join something, and grind as one long rail when they line up.
- **Chaining stunts (FLOW):** put the next rail or rope within 3.2 m of the one before, or close enough to reach within 2.5 seconds of letting go.
- **Size and look** are in the Inspector on the right: cells (1 cell = 4 m), height, look (Facility, Metro, Cave, Exterior, Collider, White).
- **Roofs** are hidden while you edit. Tick Roofs to see them.
- Keep the floor above **-20 m**: at -25 m players count as fallen.

## Fights

- A **Fight zone** starts the waves when you walk in. In the Inspector, `Henchmen` and `Captains` hold one number per wave.
- **Enemy doors** need the same fight number as the zone. Put their back to a wall; enemies walk out along the arrow.
- A **Blast door** opens when its fight is cleared. A **Shoot-down door** unlocks, then you shoot it until it blows.
- Set **Fight** in the panel before adding zones and doors for fight 2, 3 and so on.
- **Boss**: put it in the gap of a **Beam chamber**. He arrives after the last fight and the beam goes through him.

## Crates

- **Steroid crate**: small green pickup, one dose for each player. Tuck it off the main path.
- **Augment container**: the end-of-level pick. It places itself just inside the last **Section out**, so leave about 8 m of tunnel after the final door. To choose the spot yourself, add the piece: the doors face the arrow.

## Moving and wet pieces

- **Spinning deck / Swinging plank**: carry whoever stands on them. In the Inspector: speed, size, and arms (lasers or blades) that sweep round at neck height. Slide (C) under them.
- **Laser / blade gate** has a Hanging tick box for putting it over water or a plank.
- **Water**: fall in and you go back to the checkpoint. Add a **Checkpoint** with the fight's number on dry land.
- **Ledge door**: goons from this door stay on their gantry and shoot. Use it where they can't walk to you.
- **Long rope gap**: set its length in cells; long gaps want a high hook.

## Join whole levels

Put a **Section in** and **Section out** at the ends of a level (arrows pointing out). Then click it under "Saved levels, as sections" inside another level. `08_full_run` is levels 01 to 07 joined this way.

## Your own pieces

New scene, root node `KitPiece`, add your meshes and colliders (a Blender .glb works), add a Marker3D called `Snap1`, `Snap2`... at each opening with its -Z pointing out.

## For Claude

- Pieces: `world/kit/kit_*.gd`, listed in `kit_catalog.gd`. Snapping `kit_snap.gd`, loading `kit_level.gd`, live parts `world/kit/runtime/`. Numbers: `tuning_ext.json` `traps`, `breach_door`, `science_props`, `spawn_doors`.
- Rebuild piece scenes after editing the catalog: `godot --headless --path godot -s res://world/kit/tools/build_kit.gd`. Adding `-- --levels` **overwrites every example level**, hand edits included; `-- --levels=09,11` does only those.
- Panel pictures: `godot --path godot -s res://tests/kit_shots.gd -- --thumbs`.
- Crate models: `art/crates/build_crates.py` (Blender). Test: `-s res://tests/crates_test.gd`.
- Tests: `tools/kitbot.sh 01 02 ...` plays levels start to finish; `-s res://tests/kit_moves.gd` checks ropes, grinds, traps, doors and tanks.
- If the editor is force-closed, the Godot MCP plugin leaves `MCP...` lines under `[autoload]` in `project.godot`. Delete them before making a build.
