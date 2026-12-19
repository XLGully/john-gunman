# Minigun co-op horde shooter: grey-box core-loop prototype (Godot 4)

An 80s action hero hip-fires an M60 down a CERN service tunnel, over a bridge above
the void and into a Bond-lair cavern. Kills build a combo, style actions spike it, the
score streams into a personal aura meter, and a full meter buys one Pure Aura blowout.
Everything is grey-box and built in code. Canon is `../docs/00-canon.md`.

## Open and play

1. Install **Godot 4.3 or newer** (standard build, not .NET). Verified on 4.3-stable and 4.5-stable.
2. Godot Project Manager -> **Import** -> select `godot/project.godot` -> **Import & Edit**.
3. Press **Play** (F5). The main scene is `res://main.tscn`.

The first import takes a few seconds. Opening in 4.4+ adds `*.uid` files; that is expected.

Command line:

```
godot --path godot                                    # play
godot --path godot -- --autopilot                     # watch the bot play the whole run
godot --headless --path godot -s res://tests/smoke_test.gd    # logic tests, prints PASS
```

## Controls

| Key | Action |
|---|---|
| WASD | walk (walking is the cool way to move) |
| Shift | sprint (sprinting **away** from enemies drains aura; advancing is free) |
| Mouse | look |
| LMB (hold) | fire. Hipfire only: there is no aim-down-sights. M60 ammo is unlimited |
| Q | Pure Aura. Works **only** when the meter is full |
| E (tap) | one-liner (only after a big multi-kill: 6 kills in 2 s) |
| E (hold) | cigar smoke break: 2.5 s light-up, holds the combo 8 s (bridges wave lulls), 15 s cooldown |
| F (or 3) | melee: a left hook, harder the more steroids you are on |
| H | handshake (another player or the blue **friendly test dummy** at spawn within 2 m) |
| (auto) | don't look at the explosion: an explosion within 12 m behind you that you don't turn toward for 1.5 s |
| G | swap to the drum grenade launcher (pick it up in section 2, or from a captain) |
| V | third-person over-the-shoulder (default) <-> first-person |
| Esc | pause menu: resume, restart, levels, settings, dev tweaks, main menu |
| F1 | hide/show the controls overlay |
| F5 | restart the run |
| F7 | hot-reload `data/tuning.json` (picked upgrades are re-applied) |
| Space (near a yellow rail) | grind it (+2 mult on kills while grinding); Space again hops off |
| Space (at a rope end) | grab and swing (+3 mult); W/S pumps; Space lets go |
| C / Ctrl | knee slide (+1 mult) |
| F2 | level list |
| F6 | dev tweaks: every tuning number live, plus god mode, fill aura, skip wave |
| F3 | voice lines on / off (off by default) |
| F4 | hide / show medal and multiplier text |
| F8 | debug: clear the current wave without credit (escape hatch if an enemy gets stuck) |

## The loop as built

- **3 sections**: (1) service tunnel: 8 m wide, a 36 m sightline, then an S-bend chokepoint.
  (2) beam-pipe room: 30 m wide, a 22 m pit crossed by a 3 m bridge, a blue magnet
  housing, side gantries, rappel drops, and the grenade-launcher pickup. (3) corridor, then
  a 40 m cavern with two tiers of catwalks and a redacted blast door that opens for the
  finale reveal. There are explosive barrels at every chokepoint.
- **Waves**: walk into the trigger and wave 1 starts. After each cleared wave there is a lull
  (`waves.lull_s`), then the next wave. Clearing a section shows 3 upgrade cards drawn from
  `upgrades.json`; click one and the next door opens. Wave sizes are in `tuning_ext.json -> sections`.
- **Combo**: base multiplier x1/x2/x3/x5/x10 at 0/10/25/50/100 kills. Style multiplier is
  1 + spikes, with repeat falloff ("SEEN IT"), decay, and a cap. Total = base x style. Every
  kill or style action refreshes the timer. A lapse or going down resets everything. No banking.
- **Aura**: score x `aura.charge_scale` fills a personal meter. A full meter plus Q gives a slow-mo
  intro (real-time), then 10 s of x2 damage, a frozen combo timer and panicking henchmen
  (captains and rallied henchmen hold). Every kill adds 0.3 s, up to 25 s. It ends with a
  shockwave. Synced activations (within 1 s) are longer and stronger.
- **Henchmen** (yellow) / **captains** (red, beret, CAPTAIN tag): navmesh pathing, bad aim on
  purpose, and they die fast. Inside engage range they keep **advancing while firing** down
  to `henchman.min_range_m`, so nobody plugs a chokepoint. Henchmen don't hard-collide with
  each other; soft separation steering spreads the crowd, and a henchman that stops
  making progress sidesteps. Captains rally nearby henchmen; when a captain dies those
  henchmen falter, and he may drop the grenade launcher. Death: under sustained fire a
  shake-and-dance (overkill extends it), then a tumbling ragdoll launched away from the
  shooter, with a procedural yelp. Falling into the pit gives a long scream.
- **Medals**: Warm-Up 10, Brrrrrt 20, Workplace Incident 50, Mass Layoff 100 (100+ gets the
  centre splash), Don't Look Back, Lost It All.

## Data (never hard-code gameplay numbers)

| File | Owner | Notes |
|---|---|---|
| `data/tuning.json` | shared contract (Studio HQ) | read-only for code. F7 reloads it live |
| `data/upgrades.json` | shared contract | the 29 cards; effects become Tuning modifiers |
| `data/tuning_ext.json` | Engineering | keys the prototype needed that the contract does not have yet (handshake range, don't-look radius/time, wave sizes, medal ladder, ...). Merged **under** the contract, so if Studio HQ adds a key to `tuning.json`, that value wins. **Proposal: adopt these into tuning.json.** |

Dev tweaks (F6) sit on top of the files in memory and under upgrades. They are kept in `user://dev_tweaks.json`; the data files are never written. COPY CHANGES gives them as JSON.

How modifiers stack (`Tuning.apply_modifier`): a key that exists in tuning overrides it; `*_mult` multiplies; `*_add` adds; anything else is set
(e.g. `m60.pierce`).

## File map

```
project.godot            input map, autoloads, physics layer names
main.tscn / main.gd      one tiny scene; main.gd builds environment, level, player, dummy, director, HUD
autoload/tuning.gd       Tuning: dotted lookups (get_float("aura.capacity")), modifier layer, hot reload
autoload/events.gd       Events: signal bus (every player signal carries the player)
autoload/run_state.gd    RunState: section index, picked upgrades, upgrade offers
autoload/settings.gd     Settings: preferences for this PC and per local seat, saved in user://
ui/menu/                 main menu, pause, levels, settings, HUD layout, dev tweaks
tests/menu_test.gd       clicks through every menu page (needs a renderer)
upgrades/upgrade_pool.gd card pool: load, draw (no repeats), apply effects as modifiers
player/player.gd         CharacterBody3D hero: movement, camera rig (3rd/1st person), aim ray,
                         aura penalties, downed/revive, kill scoring
weapons/m60.gd           hitscan, spread cone, tracers, muzzle flash, casings, recoil, upgrade hooks
weapons/grenade_launcher.gd, grenade.gd   6-round drum, reloads, bounce grenades
weapons/tracer.gd, casing.gd              cheap visual helpers
systems/combo.gd         combo, multiplier ladder, style multiplier, medals
systems/aura.gd          personal aura meter and blowout state machine
systems/melee.gd         the left hook: reach, steroid damage, sounds (audio/melee)
systems/style_actions.gd one-liner / cigar / handshake / don't-look detection, exposure
systems/wave_director.gd triggers, waves, lulls, section flow, upgrade pick, finale
systems/game_const.gd    physics layers and hit flags
enemies/henchman.gd      henchman + captain AI, death (dance/ragdoll), scream hook
enemies/corpse.gd        rigid-body ragdoll stand-in
world/level_builder.gd   the three grey-box sections, signage, navmesh bake, doors, reveal
world/explosive_prop.gd  barrels with chain reactions
world/explosion.gd       area damage, ragdoll launch, VFX
world/pickup.gd          grenade launcher pickup
ui/hud.gd                HUD built from Control nodes
audio/procedural_sfx.gd  synthesised placeholder sounds (no recorded or copyrighted audio)
tests/smoke_test.gd      headless logic test (prints PASS)
tests/autopilot.gd       headless bot that plays the entire run and checks every system
NETWORKING_TODO.md       co-op plan
```

Death sound hook: `enemies/henchman.gd` -> `DEATH_SCREAM_LIBRARY_DIR`. Point it at a folder
of **original** Wilhelm-style screams (.ogg/.wav) and they are picked at random with
pitch variation. While it is empty, a procedural yelp plays. Never use the real Wilhelm
recording.

## What is verified and how

All commands were run against this folder with the official, checksum-verified Linux
x86_64 builds of Godot **4.3-stable** (primary) and **4.5-stable**:

1. `godot --headless --path godot --import`: clean.
2. `godot --headless --path godot --quit-after 600`: runs the main scene for 600 frames
   with **zero script errors or warnings**. On 4.3 only, the headless *dummy renderer*
   prints `Parameter "m" is null ... mesh_get_surface_count`. This is an engine artefact:
   it reproduces with one `MeshInstance3D` + `BoxMesh` in an empty project, and it does
   not appear on 4.5 or with a real renderer.
3. **Strict compile**: in a throwaway copy of the project, every GDScript warning that is
   enabled by default is promoted to an error, and all 26 scripts are compiled.
   0 failures on 4.3 and on 4.5. A planted unused variable was caught, which proves the check works.
4. `godot --headless --path godot -s res://tests/smoke_test.gd`: **PASS (62 checks)**:
   tuning load and ext merge, the input map, the multiplier ladder at every kill to 105,
   score = base x mult, medals at 10/20/50/100, timer refresh and lapse, style falloff,
   decay, memory and cap, the one-liner quip window, aura fill and clamp, refusal when
   not full, intro timed in real seconds, base duration, per-kill extension, the 25 s cap,
   end and reset, a combo-to-aura stream simulation (87 straight henchman kills fill the
   meter; 5 kills/s hits the cap exactly; 1 kill/s lasts ~10/(1-0.3) s), and 10 upgrade
   cards applied through RunState/UpgradePool, then cleared.
5. `godot --headless --path godot --fixed-fps 60 -- --autopilot`: the bot plays the whole
   run (about 14k frames, 230-260 s game time, about 15 s wall-clock). It walks the navmesh
   with normal collision and aims through the crosshair ray. It checks: 3 sections, 9 waves,
   2 upgrade picks, >200 kills, aura activated and ended with a shockwave, aura never
   above the (upgrade-adjusted) cap, handshake with the dummy, don't-look, cigar, barrel
   explosions, grenade launcher picked up and fired, downed + solo revive, medals, camera
   toggled both ways, and **no stalled waves**. **AUTOPILOT: PASS** on 7 consecutive
   runs (5x 4.3, plus the final runs on 4.3 and 4.5), each with random upgrade picks.
   This check caught a real bug, now fixed: henchmen stopped to shoot inside the
   S-bend and dead-locked the queue behind them.
6. Rendered runs (Xvfb + Mesa llvmpipe, `--rendering-method gl_compatibility`; the autopilot
   with `-- --autopilot --shots` saves milestone PNGs to `user://autopilot_shots/`).
   Screenshots of the spawn, first person, all 3 sections, upgrade cards, grenade launcher,
   Pure Aura and the finale reveal were reviewed by eye. That review led to fixes to the
   third-person framing, the gun mount, the muzzle flash size and HUD overlap.

**Not verified** (needs a human at a keyboard): game feel, mouse sensitivity, and real key
presses through `_unhandled_input`. The autopilot calls the same player methods
directly; the smoke test only checks that every action is bound. Also not verified:
audible audio (CI has no sound card) and Forward+ rendering on a GPU (only
Compatibility/llvmpipe was rendered).

## Known gaps / prototype rules

- **Ragdolls** are one tumbling rigid capsule per corpse, not jointed skeletons.
- **Audio** is placeholder synthesis: M60 shot, boom, yelps, and the fall scream. There is no music, guitar sting, ricochet whine or enemy gunfire sound.
- **Aura presentation**: the slow-mo intro, sunglasses on the model, a gold screen tint and the end shockwave are in. There is no low hero camera angle or music switch. `Engine.time_scale` is global, so co-op needs the local-only replacement described in NETWORKING_TODO.md.
- **Handshake**: gives the spike, exposure for both players and a pulse VFX. The handshake slow-mo is not implemented.
- **Slow Burn**: only the +1 s timer is applied. "Decays slower" has no key in `upgrades.json`.
- **Grenade launcher**: bounce mode only (no impact toggle yet). Captains drop only the launcher, not aura.
- **Incendiary**: burn damage over time on enemies and barrels, but no fire VFX.
- **Cowering** uses a proxy rule: not firing for `movement.cower_grace_s` while a wave is active. There is no cover detection.
- **Prototype rules** (flag these if you disagree): you heal to full on every wave clear (the lull is a regroup); explosions don't hurt players (`explosions.player_damage_scale` = 0); solo players get up after `player.revive_time_s` when downed; Not Today needs a **full** meter (it keeps the "full-meter only" rule).
- **Catwalk henchmen** in the cavern and section-2 gantries have no ramps by design. They shoot from above and can fall off. The far and upper cavern catwalks are about 40 m from the entrance, beyond `henchman.shoot_range_m` (35), so **walk into the cavern** to engage them.
- **Crowds** overlap a little (no hard henchman-vs-henchman collision; see above). Real crowd avoidance (NavigationAgent RVO) is a later polish item.
- The finale reveal text is small from the cavern floor. It is grey-box signage.
- **Exports**: when you add an export preset, add `data/*.json` to *Resources -> Filters to export non-resource files*, or Tuning will not find its data.
- **Headless exit**: in headless mode, `--autopilot` sometimes ends with "ObjectDB instances leaked at exit" (AudioStreamPlaybackWAV). Godot 4.3/4.5 report this whenever a sound is still playing when the engine quits under the dummy audio driver. It reproduces in an empty project and does not affect play.
- **Co-op networking**: not implemented. See NETWORKING_TODO.md.
