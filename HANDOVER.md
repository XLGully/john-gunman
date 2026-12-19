# Handover: John Gunman

**Current build** - Run Open Studio HQ.cmd in this checkout. See docs/shared-project.md for launch targets, component IDs, audio settings and the Git history split. The older notes below predate the Studio controls.

Written 16 Dec 2026 from the project as it stands on disk. Read this first if you are new, human or Claude. It tells you what the game is, what is built, what is locked, what is still open, and how to run and ship it. It summarises the real sources; when they disagree, the order of precedence is at the end of section 1.

---

## 1. Start here

**Project folder (on the director's PC):** `C:\Users\Euan\Desktop\Aura Shooter\minigun-game\minigun-game\`
This is a git repository. Everything below is relative to it unless it says otherwise.

| You want | Open |
|---|---|
| The rules Claude must follow | `CLAUDE.md` (hard rules, engine rules, how the director works) |
| Locked design | `docs/00-canon.md` (partly out of date, see below) |
| Every correction the director made | `docs/01-decisions-log.md` (rows #1 to #44). **Newest row wins.** |
| How systems work, with numbers | `docs/03-systems-spec.md` |
| Building levels | `docs/13-level-kit.md` |
| Co-op plan and one-player gaps | `godot/NETWORKING_TODO.md` |
| Controls and the test commands | `godot/README.md` |
| Live goals, questions, proposals, names | `studio-hq/index.html` (Studio HQ) |
| Every gameplay number | `godot/data/tuning.json` and `godot/data/tuning_ext.json` |
| Upgrade cards | `godot/data/upgrades.json` |

**Precedence when sources disagree:** decisions log (newest row) → `CLAUDE.md` → `godot/data/*.json` for numbers → Studio HQ → everything else.
Several older docs still describe superseded ideas: `00-canon.md`, `02-gdd.md`, `04-level-design.md`, `05-art-direction.md`, `07-ui-hud.md` and parts of `godot/README.md` still mention yellow henchmen, a 10 s aura, a free combat roll, a base × style multiplier, 2 picks of 3 cards and so on. Trust the decisions log over them.

---

## 2. The pitch

**4-player co-op PvE horde shooter in Godot 4.** A cliché black-ops anti-terror unit of 80s action heroes hip-fires belt-fed machine guns down CERN's LHC tunnels, mows down hundreds of comical human henchmen, and uncovers a Bond-villain lair hiding a deep-state top-secret project. Kills chain into combos, combos charge a personal aura meter, and a full meter is spent as one cinematic blowout called **Pure Aura**. Everyone plays it 100% sincere.

- **Tagline:** "Big guns, big dudes, big fun."
- **Title:** John Gunman (#70).
- **Tone:** straight-faced absurd. The comedy comes from total sincerity. Wakaliwood ("Who Killed Captain Alex") commandos firing with pure conviction is the energy reference.

**Pillars**
1. Holding the trigger is the game. Hipfire only.
2. Lots of lead, no bullet sponges.
3. Aura is the reward for being cool.
4. Every fight is a movie fight scene (trigger waves, real lulls).
5. Straight-faced absurd.

**Energy references:** Battlefront 2005 (commander chaingun, Death Star corridors, Rhen Var caves, Bespin), BF3 Operation Metro, CS:GO Negev, BattleBit Wakistan bridge, Halo Reclaimer, Wakaliwood, Rambo M60 hipfire, TF2 Heavy, GoldenEye archives, Scarface overkill, Predator / Expendables / Bad Company camaraderie, Duke Nukem one-liners. Full list: `docs/11-references.md`.

---

## 3. Cast

All characters, names and lines are original. No real-actor likenesses, no film characters, no film quotes, no impersonations.

**The hero: John Gunman, "The Commando"** (decision #42; replaced the working name Col. Buck Steelman). Leader, cigar, flat literal one-liners, total calm. He is the only playable hero today, named at the top of the level select. Built like a triangle: yoked, huge jaw, red headband, olive fatigues.

**The rest of the squad** (designed, not playable yet; name mapping is a working assumption):

| Role | Working name | Notes |
|---|---|---|
| The Veteran | Jack Blastwell | Says the least, owns the explosive bow (later). His lines land hardest |
| The Operator | Rex Ironside | Sharp, cocky, the handshake guy |
| The Heavy | Brock "Big Lez" Hardcastle | **Aggressive** Australian conspiracy ranter with a permanent joint (#16). Loud, red-faced, vindicated about the lizard-people elite. "Big Lez" echoes an existing cartoon, so it is a placeholder nickname to replace before anything public |

The director's notebook also floats parody archetypes for heroes (a pro wrestler, jungle-commando, muscle-commando and gangster-boss types), originals only.

**Villains** (approved villain board pass 01, #34; Soviet look, colour by rank):
- **Henchmen:** ordinary humans (#15). Black uniforms, red shoulder boards, AK, hat variants side cap / steel helmet / ushanka plus greatcoat. Bad aim on purpose; die to one round.
- **Captains:** olive tunic, red-band peaked cap, gold boards, blue breeches, pistol. Rally nearby henchmen; drop steroids (and sometimes the grenade launcher).
- **The General:** medal-covered, teal-and-gold dress uniform. Finale boss of The Collider: hit by the collider beam, rips his jacket off and fights as a 1.4x giga-ripped grey-green **mutant**.
- **Lizard leadership:** only the top bad guys are lizard people. Revealed at the finale. Henchmen never show lizard features.
- **The villain on the PA:** placeholder name "the Administrator", a polite facilities manager delighted you are about to die. Sample lines in `docs/08-narrative-and-voice.md`.

**Story beats:** the squad is not cleared for its own mission; the briefing is mostly [REDACTED]. Door signage escalates `SECRET//NOFORN` → `TOP SECRET//SCI//ORCON` → `TS//SI-GAMMA//HCS//BIGOT LIST ONLY` → `SPECIAL ACCESS REQUIRED - UNACKNOWLEDGED SAP` → a fully redacted blast door. Thesis line: *"Sir, we're an anti-terrorist unit. We weren't trained in hand-to-hand combat with a dinosaur." / "Then improvise, soldier."* Narrative depth is parked (#17).

---

## 4. The player rig and the BOAR-60

**Player model.** Low-poly (about 1,900 triangles), flat shaded, vertex painted, 19-bone skeleton. Base mesh is "Body Sketch 02" by westerly (CC BY 4.0, credited in `CREDITS.md`), remeshed and rebuilt by `godot/art/commando/build_rig.py`. In game: `player/commando_model.gd` (model, poses, juice growth), `player/commando_rig.gd` (procedural arm/gun pose), `player/commando_dither.gdshader`.

- **Five steroid body stages** (Fresh Recruit, First Cycle, Bulking, Juiced, Absolute Unit). The whole body scales up to +25% (`juice.body_growth`).
- **Gun hold (#44, latest change):** the gun is held close at the hip, stock passing between ribs and arm. `tests/gun_clip.gd` measures 29 poses at all five sizes (idle, firing, sweeping, walk, sprint, slide, rails, ropes, aura). Remaining contact: forearm overlaps the gun by up to 3 cm just behind the hand when aiming steeply down; at the biggest sizes the upper arm touches the top of the gun by about 2 cm when aiming steeply up. The grenade launcher keeps the old hold and still overlaps the arm (placeholder model is too fat).
- **Camera:** third-person over-the-shoulder by default, V toggles first person. First vs third person is still officially open; keep the rig swappable. Camera collision (#40, `player/camera_arm.gd`): a ball sweep from the head keeps it inside the room; squeezed at a wall it moves in and up, and the hero hides if the camera is almost in his head. Tested at 60 wall spots in 11 levels.

**The gun: BOAR-60** (an original belt-fed LMG with an M60-style silhouette; the code and tuning still call it `m60`). Source: `/mnt/project-files/boar60-lmg/` in the project files (Blender 5.0 `.blend`, `build_lmg.py`, renders, `README.md`). 972-tri body, skinned 4-bone ammo belt with a `belt_sway` loop, separate casing and flash meshes, 512 px dithered atlas with nearest filtering, sockets for hand, muzzle, eject, belt feed, off-hand and sight. Origin is the pistol grip; barrel points -Z.

**Gun rules (locked):** hipfire only, no ADS ever (#2). Unlimited ammo, no reloads (#3). Winds up over a burst (#79), no heat, no overheat (#7). Fires on the first frame.

Current numbers (`tuning.json` → `m60`): 250 rpm base climbing to 475 over a burst, 5 damage (6 rounds for a 30 hp henchman, #79), 3.0° spread, 80 m range, recoil kick 0.02, one casing per round. Bullets pierce 2 extra enemies with 10% falloff (`tuning_ext m60.pierce_count`), because the director wanted to shoot through the man in front. Walking slows to 60% while firing. Ricochet whines play on about 1 in 5 wall hits (Bond-style, synthesised).

**Power weapon (MVP):** drum grenade launcher, 6-round drum, bounce grenades, picked up in levels or dropped by captains (25% chance). G swaps to it. Impact mode is not built.

**Planned weapons (not built):** Minigun (spin-up), M249, MG3, MG42, RPK, Browning; power weapons RPG, quad rocket launcher, akimbo AA-12/USAS-12, explosive bow, charge laser. Real gun names are placeholders.

---

## 5. Movement and traversal

Code: `player/player.gd`, `systems/traversal.gd`. Numbers: `tuning.json → traversal`, `movement`. Rail and rope placement for the four code-built levels: `data/stunts.json`.

| Move | Input | Effect |
|---|---|---|
| Walk | WASD | 5.5 m/s. Walking is the cool way to move |
| Sprint | Shift | 8 m/s. Sprinting **away** from enemies drains aura (40/s) and combo; advancing and running to revive are exempt (#14) |
| Rail grind | Space near a yellow rail | +2 multiplier on kills while grinding; Space again hops off. Speeds up downhill |
| Rope swing | Space at a rope end | +3 multiplier; W/S pumps; Space lets go. Grip lasts 3 s (`traversal.swing_hold_s`) |
| Knee slide | C or Ctrl | +1 multiplier. Both knees down; forwards or up to 60° off, never backwards; spinning round ends it (#41). Also how you get under laser and blade traps |

- The **combat roll is removed** (#33). Space grabs rails and ropes instead; the knee slide is the dodge.
- A short "linger" keeps a stunt bonus for 0.8 s after you leave the move.
- **Proposals, not decided (16 Dec):** chain obstacles (swing → rail → slide, or rail → rail) so combos feel like they scale up; a better momentum system so movement feels less floaty; don't let players slide up bannisters without enough momentum.

---

## 6. Combo, style actions and medals

Code: `systems/combo.gd`, `systems/style_actions.gd`, `systems/hype_announcer.gd`. Locked by #31, #32.

- **One multiplier, `xN`.** Every 5-kill streak is a medal and adds +1 (unbounded streak, multiplier capped at ×20). Stunt moves add their bonus while active.
- **Style actions add +1 only inside an on-screen timing window** (2.5 s prompt after a medal). Outside a window they do nothing for the score.
  - **One-liner** (tap E): the window opens only after a multi-kill, 6 kills in 2 s.
  - **Cigar smoke break** (hold E): 2.5 s light-up that holds the combo for 8 s, to bridge wave lulls. 15 s cooldown. Cosmetic light off the muzzle; there is no barrel temperature.
  - **Handshake** (3): with another player, or the blue friendly test dummy at spawn, within 2 m. Boosts both players. **The handshake stays** (#6).
  - **Don't look back** (automatic): an explosion within 12 m behind you that you don't turn toward for 1.5 s.
- **Score per kill** = base (henchman 10, captain 50) × `xN`. Explosive-prop kills ×2, **headshots ×2**.
- **Combo timer** 3 s, refreshed by kills and landed style actions. A lapse or going down resets to ×1. That reset is the only loss: **no banking** (#8).
- **Voiced medals** (only medals speak, #32): Wakaliwood "deadly commando" style callouts every 5 kills up to 50 and at ×5, ×10, ×15, ×20. Lines in `data/announcer.json` (SUPA ACTION!, COMMANDO STYLE!, DEADLY COMMANDO! ... MAXIMUM COMMANDO!). "SUPA ACTION!" is kept at the director's explicit request; every other line is original. Played through text-to-speech for now. Off by default; Settings or F3 turns it on.
- **Other medals:** Lost It All (downed on a 100+ streak) is built. Never Ran, Combined Arms, Last Man Standing are designed, not built.

---

## 7. Aura, steroids and augments

### Pure Aura

Code: `systems/aura.gd`, `systems/aura_fx.gd`. Locked by #11, #12, #13, #39.

- **Personal meter**, one per player, charged by that player's own combo score × `aura.charge_scale` (0.8). Capacity 1500, so about 40 kills of one unbroken chain.
- **Full meter only, player's timing (Q).** No partial spend, no pausing, no tap mode.
- **5 s base**, every kill adds 0.3 s (built in), cap 25 s. A 1.5 s slow-mo intro sits on top (time scale 0.25), then the world runs at 0.7 while the aura owner moves at normal speed.
- **While active:** ×2 damage, combo frozen, henchmen within 25 m panic (captains and rallied henchmen hold), shades slide on, gold tint, letterbox, particle bursts. Recoil is halved and settles in real time, screen shake ×0.4 (#36). Ends with a shockwave (9 m, 120 damage).
- **Synchronized aura:** two players activating within 1 s get ×1.25 duration and damage.
- **Proposal, not decided:** aura gives a shield on top of health.

### Steroids ("juice")

Code: `systems/juice.gd`. Captains drop steroid pickups (100% drop chance now). Each **dose is a full body stage**, held until the meter falls 0.2 below the line it was earned at (#35). Kills add a little; it drains slowly. Five stages, Fresh Recruit to Absolute Unit, and the body grows up to +25%. **What each stage does in gameplay is still undecided**; today it is mostly visual, plus the Extra Strength card's damage per stage.

### Augments (upgrade cards)

Data: `data/upgrades.json`; code: `upgrades/upgrade_pool.gd`, `autoload/run_state.gd`. Screen: `ui/augment_deck.gd` (one per local player), `ui/augment_card.gd`, pictograms in `ui/augment_icons.gd`; check it with `tests/card_shots.gd`.

**Pick rules (#35, #36):** after each section, **one pick from 3 offered cards**. Each offered card can be **rerolled once**. If you own a card that can still rank up, one of the three is always a rank-up of it. Cards stack; a card with 3 ranks can be taken three times, and picking an owned card levels it.

**The 17 three-rank cards:**

| Card | Per rank |
|---|---|
| Heavy Barrel | +20% fire rate, but move 6% slower |
| Ricochet Rounds | +30% chance hits on metal bounce to a nearby enemy |
| Hair Trigger | Fire rate climbs up to 25% more the longer you hold |
| Tight Grouping | Spread 25% tighter, recoil 15% stronger |
| Director's Cut | Kills extend aura +0.2 s more, cap +8 s |
| Main Character | Pure Aura hits 25% harder |
| Personal Space | Pure Aura pulses, knocking nearby enemies back (wider per rank) |
| Untouchable | A third less damage during Pure Aura; rank 3 immune |
| Headliner | Combo starts 1 multiplier higher |
| Slide Show | Knee-slide kills +1 more multiplier |
| Rail Baron | Rail-grind kills +1 more multiplier |
| High Flyer | Rope-swing kills +1 more multiplier |
| Iron Grip | Hold ropes 1.5 s longer; rank 3 never let go |
| Kneepads | Knee slides 0.4 s longer |
| Second Wind | Sprint 10% faster, running away costs 30% less aura |
| Thick Skin | 15% less damage taken |
| Extra Strength | Steroids wear off 30% slower; each body stage +5% damage |

The pool also holds 11 older one-rank cards: Momentum, Penetrator Rounds, Incendiary Belt, Explosive Tips, Knockback Rounds, Fast Charge, Deep Reserves, Showman, Overflow, Slow Burn, Not Today (29 cards in total; Studio HQ's card list is older than the JSON).
Not built from the notebook: endgame akimbo, laser combos that ramp up, aura catchphrase per hero.

**Co-op gap:** upgrades are applied as one run-wide modifier layer in `Tuning`, not per player. This is the biggest one-player assumption left (see section 13).

---

## 8. Enemies, the boss and deaths

Code: `enemies/henchman.gd` (henchmen and captains), `enemies/ragdoll.gd`, `enemies/general_boss.gd`, `enemies/villain_model.gd`, `enemies/spawn_door.gd`. Models from `godot/art/villains/build_villains.py` (base meshes credited in `CREDITS.md`).

- **Two tiers plus a finale boss** (#18, #34). No bullet sponges (#19): volume comes from numbers.
  - Henchman: 30 hp, 3 m/s, 15% accuracy, 4 damage. They keep advancing while firing so nobody plugs a chokepoint.
  - Captain: 300 hp (about a second of fire), 50% accuracy, 12 damage. Rallies henchmen within 8 m; they falter when he dies.
- **Spawning (#38):** enemies walk out of real doors that slide open, in every level. Where there is no wall, they drop from a ceiling hatch. Waves are trigger-based with real lulls (#21), never continuous.
- **The General (boss):** 5000 hp, at the end of The Collider (and the kit's Collider Chamber). Set piece: gloat, collider beam into his chest, jacket rip with medals flying, roar, then the mutant fight: walks at the nearest player, slams up close, charges players beyond 10 m. On-screen health bar. The run ends when he dies.
- **Headshots (#37):** 2.5× damage (1.5× on the boss), double kill score, a "dink" and a HEADSHOT pop.
- **80s movie-stunt deaths (#37)**, picked by situation: front flip over a nearby ledge, face-plant mid-charge still firing (harmless shots), somersault from explosions, pirouette, backflip, and the **riddled** death (leans back, drops to his knees, shoulders rocking with each hit, topples; about 1 in 10 bullet kills, at most two at once). Shake-and-dance under sustained fire. Ragdolls run on Jolt physics, capped at 28 active.
- **Yeets (#36):** rarely (henchmen 3%, captains 10%) one is fired across the map. **Only yeets and pit falls scream.**

---

## 9. Levels

### What is playable (F2 level picker)

| Level | Source | Notes |
|---|---|---|
| 01 CERN entrance | `world/kit/levels/01_cern_entrance.tscn` | Kit level |
| 02 Underground metro | `world/kit/levels/02_metro.tscn` | Kit level |
| 03 Laser lab | `world/kit/levels/03_laser_lab.tscn` | Kit level |
| 04 Gangways and ropes | `world/kit/levels/04_gangways.tscn` | Kit level |
| 05 Grind down | `world/kit/levels/05_grind_down.tscn` | Kit level |
| 06 The hollow mountain | `world/kit/levels/06_hollow_mountain.tscn` | Kit level |
| 07 Collider chamber (boss) | `world/kit/levels/07_collider_chamber.tscn` | Kit level |
| 08 Full run (all sections joined) | `world/kit/levels/08_full_run.tscn` | 01 to 07 joined |
| 09 Splash course | `world/kit/levels/09_splash_course.tscn` | Kit level |
| 10 Magnet shaft | `world/kit/levels/10_magnet_shaft.tscn` | Kit level |
| 11 Throne room | `world/kit/levels/11_throne_room.tscn` | Kit level |
| 12 CERN run | `world/level_builder.gd` | Service Tunnel → Beam Pipe with the bridge over the void → Redacted cavern edge |
| 13 The Ring | `world/levels/level_ring.gd` | Service Corridor 7, circular grind rail, The Core |
| 14 The Plaza | `world/levels/level_plaza.gd` | Open plaza, Operations, Cryo Store B, staff canteen, tall rope swings |
| 15 The Collider | `world/levels/level_collider.gd` | The Switchback down to The Detector, General boss |

A level has one number, the same in its file name, the level list and the docs. Kit levels get it from the file name; 12 to 15 are set in `main.gd` `LEVELS`. Titles never contain a number. New levels made in the Level Kit panel take the next free number.

Level rules (locked): medium tunnels with long sightlines and snaking chokepoints (#20), rich interconnected rooms with Death Star corridors and a bridge over a large hole (#25), setting is CERN into a Bond-lair cave (#22).

### The modular kit and the Level Kit editor

51 snap-together pieces (tunnels, rooms, stairs, gantries, railings, ropes, hex hallway, white ribbed corridor, huge cavern, dome, metro station, beam chamber, tanks, traps, doors). Looks: Facility, Metro, Cave, Exterior, Collider, White. 1 cell = 4 m.

How to build one (full guide in `docs/13-level-kit.md`):
1. Open the project in Godot, click the **Level Kit** tab (next to Scene and Import).
2. Type a name, press **New level**. Click pieces; each joins at the orange arrow. Dragging snaps. **Next opening** moves the arrow.
3. Add a **Fight zone** (one henchmen/captains number per wave), **Enemy doors** with the same fight number, a **Blast door** (opens when the fight is cleared) or a **Shoot-down door** (900 hp, blows up). Put a **Boss** in a **Beam chamber** gap.
4. Press Play. Saved levels in `world/kit/levels/` appear in F2 automatically. Join whole levels with Section in / Section out pieces.

Hazards: lasers and blades hit anyone not knee sliding; science tanks (liquid, gas, cryo, element) explode and chain; cryo freezes henchmen. Keep floors above -20 m (players count as fallen at -25 m).

For Claude: pieces are `world/kit/kit_*.gd` listed in `kit_catalog.gd`; snapping in `kit_snap.gd`; loading in `kit_level.gd`; runtime parts in `world/kit/runtime/`; editor plugin in `addons/level_kit/`. Rebuild piece scenes with `godot --headless --path godot -s res://world/kit/tools/build_kit.gd`. **Adding `-- --levels` overwrites the eight example levels, hand edits included.**

### Campaign plan (director, 15 Dec)

1. **Heli insertion, CERN entrance:** land on the plaza, fight through reception, shoot through the door inside the big dome into the collider tunnel.
2. **Underground metro:** platforms joined by a tunnel alongside the LHC pipe.
3. **Slide-under obstacle:** lasers or spinning blades you must knee slide under.
4. **Gangways and swinging:** vertical room, rope swings across a drop.
5. **Stairs and grind rail:** a long staircase handrail to grind down into a fight.
6. **Caves** leading to the boss area.
7. **Final boss:** the General caught in the collider beam, mutates, you take him down. Fin.

Each step has a matching kit example already. Other planned level styles: Bazaar streets, Vents (tank room with rails), Gantries into Death Star corridors, a Helicopter mission (in or against, undecided). The director's boss-approach sketch (beam pipe up a tall hall to a raised diamond platform with shootable panels) is in `docs/04-level-design.md` and `docs/level-refs/`.

---

## 10. Audio

- **The only scream** is the credited Pixabay clip "Man frightened yelling" (`godot/audio/screams/`), used for rare yeets and pit falls. The old synthesised scream is gone. Never use the real Wilhelm recording.
- Everything else is placeholder synthesis in `audio/procedural_sfx.gd`: M60 shot, booms, ricochet whines (random pitch, rate-limited), headshot dink.
- Medal callouts use text-to-speech (`tuning_ext → announcer`).
- **Not built:** music (the director wants epic, heavy guitar, lifting during aura), mix pass so guns don't overwhelm, surface impacts, reverb per room. Plan: `docs/06-audio.md`.

---

## 11. HUD

Code: `ui/hud.gd`. Locked shape (#31): one cluster bottom-left. Bottom to top: aura bar (glows and pulses when ready, "Q - PURE AURA"), the big `xN` with a thin combo timer line, medal pops, and the timing-window prompt ("TAP [E] SAY SOMETHING / HOLD [E] LIGHT A CIGAR"). No kill counter, no base/style split. F4 hides medal and multiplier text.

**HUD placement is UNDECIDED.** The director is reviewing other shooters. Proposals from 16 Dec, none decided:
- UI that pops like an ult bar
- a steroid counter
- medals flashing up at the side, Halo style
- a section showing your weapon and the augments taken
- health bar top left, with aura giving a shield on top
- the multiplier changing colour as it climbs, up to flames or lightning
- UI concept art to pick an art style

---

## 12. Art style and pipeline

- **Art direction is not locked** (#26). The director wants 80s retro and real rendering styles, not palettes only. Explored: the Rendering Lab (19 real-time styles with Godot recipes), the Design Lab (49 HUD palette/type directions), PS1 / N64 / toon / flat mockups, low-poly faceted muscle variants, steroid stage boards and villain boards. The in-game look today is low-poly, flat shaded, vertex painted, with a dither shader on the hero: effectively PS1-style.
- Most explorations live in the project files: `commando-*`, `villains-pass01`, `style-board`, `reference-board-lowpoly-muscle`, `boar60-lmg`.
- **Blender** (5.0) builds models from Python scripts, so every asset can be rebuilt: `godot/art/commando/build_rig.py`, `godot/art/villains/build_villains.py`, `boar60-lmg/src/build_lmg.py`. Third-party base meshes are kept untracked in `art-source/` and credited in `CREDITS.md`. `m60-the-pig.zip` in the project files was a reference only; nothing was traced from it.
- **Godot 4.5.1** (standard, not .NET), Forward+, typed GDScript. On the director's PC: `C:\Users\Euan\Desktop\GAMING\Godot_v4.5.1-stable_win64.exe\Godot_v4.5.1-stable_win64_console.exe`. Jolt physics.
- **Godot MCP Pro** (paid, v1.24.0; the director bought a licence). Lets Claude drive the Godot editor with about 203 tools.
  - It came as `godot-mcp-pro-v1.24.0.zip` from Google Drive and is unpacked at `C:\Users\Euan\Desktop\Aura Shooter\godot-mcp-pro\` (with the `.mcpb` bundle inside). **Keep that folder there**: `godot/.mcp.json` and `Aura Shooter\.mcp.json` run the server from `godot-mcp-pro/server/build/index.js`.
  - The editor plugin is `godot/addons/godot_mcp/`, enabled in `project.godot` next to the Level Kit plugin.
  - The original `project.godot` and export settings from before the install are in `Aura Shooter\godot-mcp-pro-backup-2026-12-16\`.
  - **The plugin is kept out of exports** (`addons/godot_mcp/*` in the Windows preset's exclude filter), so friends' builds never contain the paid files.
  - If the editor is force-closed, the plugin leaves `MCP...` lines under `[autoload]` in `project.godot`. Delete them before a build. Always close Godot before exporting.
  - To use it: open the project in Godot (an "MCP Pro" panel appears at the bottom), then start a fresh Claude session in the Aura Shooter folder and trust `godot-mcp-pro`.

---

## 13. Co-op: the standing rule

**4-player online co-op is the goal, with local splitscreen possible** (#43). Networking is **not started** and must not be built unless asked. Every piece of new code must:
- keep per-player state (input, camera, HUD, upgrades, steroid growth, aura) on the `Player`, never in a global or static;
- find players through the `"players"` group; only `is_local` players read input or drive a camera or HUD;
- keep gameplay server-authoritative and deterministic where practical, with cosmetics separate so the host can own outcomes.

Already per player: combo, aura meter, style actions, steroid stage, traversal, camera boom, weapons. Kill credit travels in `Events.enemy_killed(enemy, killer, ...)`. One spawn seam: `main.gd::spawn_player(peer_id, pos, is_local)`.

**Still assumes one player** (audit in `godot/NETWORKING_TODO.md`):
1. Upgrades: one run-wide modifier set in `Tuning` and `RunState` (biggest gap). Move to `Player.mods` with one offer per player.
2. Aura slow-mo uses `Engine.time_scale`, which slows everyone. Replace with a local camera, audio and VFX effect.
3. One HUD, camera and announcer voice (splitscreen needs one per local player).
4. Player input reads global actions and the one mouse (splitscreen needs per-device input).
5. Solo auto-revive instead of hold-to-revive.
6. Enemies, waves, drops and random numbers roll locally; they must roll on the host.
7. Level kit: everyone spawns and respawns on one spot; a rope holds one person; a fight starts when the first player walks in; enemy door choice is random.

Plan: ENet listen server (Steam later via GodotSteam), MultiplayerSpawner / Synchronizer, client sends fire state, server runs hitscan, cosmetics simulated locally from RPCs.

---

## 14. Running, testing and shipping

### Run it
- Godot Project Manager → Import → `godot/project.godot` → Import & Edit → F5. Main scene `res://main.tscn`; `main.gd` builds everything in code.
- Command line: `godot --path godot` (play), `godot --path godot -- --autopilot` (watch the bot play a run).

### Controls
WASD walk · Shift sprint · mouse look · LMB hold fire · Q Pure Aura (full meter only) · E tap one-liner / hold cigar · F melee (or 3) · H handshake · Space grab rail or rope, again to let go · C or Ctrl knee slide · G grenade launcher · V camera · F1 help · F2 level picker · F3 voice lines on/off · F4 hide medal text · F5 restart · F7 hot-reload `tuning.json` · F8 debug-clear a stuck wave · Esc pause menu · F6 dev tweaks.

### Test
| Test | Command (from the `godot` folder or with `--path godot`) |
|---|---|
| Logic tests | `godot --headless --path godot -s res://tests/smoke_test.gd` (prints PASS) |
| Bot plays a whole run | `godot --headless --path godot --fixed-fps 60 -- --autopilot` |
| Bot plays kit levels | `tools/kitbot.sh 01 02 ...` (bash; uses the Godot path above, override with `GODOT=`) |
| Ropes, grinds, traps, doors, tanks | `godot --headless --path godot -s res://tests/kit_moves.gd` |
| Gun clipping in every pose | `tests/gun_clip.gd` |
| Screenshots | `tests/*_shots.gd`, autopilot with `-- --shots` |

Nobody can verify game feel, sound or real key presses headless. The director's hands are the final test.

### Export the friends' build
- Preset **"Windows"** in `godot/export_presets.cfg` (x86_64). It includes `*.json` (or Tuning finds no data) and excludes `addons/godot_mcp/*`, `art/commando/commando_stage*`, screenshot tests, `villain_perf.gd` and `smoke_test.gd`. `export_path` is empty, so pass one.
- Steps: close the Godot editor, check `project.godot` has no stray `MCP...` autoload lines, then export, e.g.
  `Godot_v4.5.1-stable_win64_console.exe --headless --path godot --export-release "Windows" <out>\Minigun.exe` (needs the 4.5.1 export templates).
- Zip the output as **`Minigun-Prototype-Windows.zip` on the Desktop** (`C:\Users\Euan\Desktop\`). Every recent session refreshed this zip after changes; it currently includes the kit levels, enemy doors and the new gun hold.

### Tuning
Never hard-code gameplay numbers. `tuning.json` is the shared contract (Studio HQ can export it); `tuning_ext.json` holds keys the prototype needed, merged under the contract (a key in `tuning.json` wins). Upgrade modifiers: keys ending `_mult` multiply, `_add` adds. Systems talk through the `Events` signal bus; autoloads are `Tuning`, `Events`, `RunState`.

---

## 15. Locked decisions (summary)

From `CLAUDE.md` hard rules, the decisions log and Studio HQ's locked list. Do not build against these unless the director reopens one.

- Co-op PvE only, no PvP (#1). 4-player online co-op is the long-term goal (#43).
- Hipfire only (#2). Unlimited primary ammo (#3). M60/BOAR-60 first (#23). No heat (#7).
- One multiplier xN; +1 per 5-kill medal; style +1 only inside timing windows; cap ×20 (#31).
- No banking (#8). Aura is personal (#11). Full-meter blowout only, no pausing (#12). 5 s base, +0.3 s per kill, 25 s cap (#13, #39).
- The handshake stays (#6). Running is discouraged; combat roll removed (#14, #33).
- Henchmen are human; only leadership are lizards (#15). Big Lez is aggressive (#16).
- Two enemy tiers plus the General as finale boss; the Heavy stays parked (#18, #34). No bullet sponges (#19).
- Medium tunnels, interconnected rooms, a bridge over a big hole (#20, #25). Trigger waves with lulls (#21). CERN setting (#22).
- One card pick per section, one reroll per card, 3 ranks (#35, #36).
- Headshots and situational stunt deaths; only yeets and pit falls scream (#36, #37).
- Real sliding spawn doors in every level; levels from the kit (#38).
- Hero is John Gunman (#42). Gun held at the hip (#44).
- Originality: no likenesses, film characters, film quotes or the real Wilhelm scream ("SUPA ACTION!" is the one approved exception).
- Narrative depth and henchman VO are parked (#17, #24). Art direction is not locked (#26).

---

## 16. Open questions

From Studio HQ and `docs/10-open-questions.md`. Nothing is decided until it is logged.

| Topic | Question |
|---|---|
| Camera | First or third person? (Third is default in the build; keep it swappable) |
| Art | Which rendering direction |
| Progression | What carries over between runs: unlocks, stat growth or cosmetics? |
| Run structure | Roguelike or roguelite, with progression unlocking heroes? |
| Heroes | A signature gun per hero? |
| Weapons | Tiered unlocks: per run, per account or by tier? |
| Steroids | What should each body stage do? Or should drops buff more? |
| Combo | Cooldown on multiplier actions to force variety? Sequential obstacle chains? Multiplier look as it climbs? |
| Movement | A momentum system so it feels less floaty? |
| Medals | Which ladder: notebook 5/10/20/30/50/67/100, canon 10/20/50/100/250/500/1000, or the current "every 5"? |
| Aura | Shield on top of health? A catchphrase per hero on activation? Showman variant: lose all aura when downed? |
| Augments | Endgame akimbo? Laser combos that ramp? |
| Enemies | More types (pistol henchmen, an officer cast)? |
| Levels | Procedural levels with hand-built finales (logged only, do not build). Helicopter mission in or against? |
| Audio | Music direction: guitar, epic or heavy? |
| HUD | Where each element goes (director reviewing other shooters) |
| Prototype rules | Heal to full on wave clear, explosions don't hurt players, solo auto-revive, Not Today needs a full meter: confirm or change |

---

## 17. Known bugs and gaps

- **Gun clipping:** forearm overlaps the gun up to 3 cm when aiming steeply down; upper arm touches the gun top about 2 cm at the biggest steroid sizes when aiming steeply up. Grenade launcher still clips the arm (needs a real model).
- **Wave stalls:** rare cases where enemies and the bot can't reach each other (seen on 12 CERN run and 14 The Plaza). F8 clears a stuck wave. Six clean runs in a row after the last fix.
- **Aura slow-mo is global** (breaks co-op), see section 13.
- **Handshake slow-mo** not implemented; grenade launcher has no impact mode; incendiary has no fire VFX; Slow Burn only adds +1 s.
- **Cowering** uses a proxy rule (not firing for 4 s during a wave), no cover detection.
- **Crowds** overlap a little (soft separation, no RVO avoidance).
- **Catwalk henchmen** in the cavern can be beyond shooting range from the entrance; walk in.
- **Headless exit** sometimes reports leaked AudioStreamPlaybackWAV objects; an engine quirk, harmless.
- **Docs drift:** several docs predate the latest decisions (see section 1). `godot/README.md` still says 10 s aura and yellow/red enemies.
- **Uncommitted work:** several threads edited the same working copy over 16 Dec; much of it is uncommitted. Check `git status` before committing, and don't revert other people's changes.
- `studio-hq/` is owned elsewhere: do not edit it from game work.

---

## 18. What to do next

1. **Playtest the current build by hand** (feel, sound, the new deaths, gun hold, kit levels) and log it in Studio HQ's playtest log.
2. **Commit the pending work** once nobody is mid-edit, and bring `00-canon.md`, `02-gdd.md` and `godot/README.md` up to date with decisions #31 to #44.
3. **Close the biggest co-op gaps** before any networking: per-player upgrades (`Player.mods`), then a local-only aura slow-mo.
4. **Decide the HUD layout** and the steroid stage effects.
5. **Build one level start to finish** from the campaign plan (CERN entrance is the natural opener), with rails and ropes in every room.
6. **Audio pass:** one heavy-guitar combat loop that lifts in aura, and a mix pass so guns sit right.
7. **Second primary weapon** (Minigun with spin-up) to prove weapon swapping, with weapon stats split by id in `tuning.json`.
8. **Pick an art direction** so models, VFX and HUD can move past placeholder.

---

## How the director works

Wants big menus of options, then cuts hard. Hates clutter and fluff: short answers, tight docs. Corrections must stick: when the director corrects anything, add a row to `docs/01-decisions-log.md` in the same turn and update every doc that still shows the old idea. Outcome-oriented: just do it, fix root causes, build reusable levers (data-driven tuning, generic systems). "Swarm", "zerg" or "fan it out" means: frame a done-predicate, partition the work, run parallel workers with standalone briefs, and aggregate into one report.
