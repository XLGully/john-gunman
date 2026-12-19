# CLAUDE.md: project memory

Read this and @docs/shared-project.md every session. The newest applicable row in `docs/01-decisions-log.md` wins over older canon, per HANDOVER.md.

## Pitch

4-player co-op PvE horde shooter in Godot 4. A cliché black-ops anti-terror unit of 80s action heroes hip-fires belt-fed machine guns (M60 first) down CERN's LHC tunnels, mowing down hundreds of comical human henchmen, and uncovers a Bond-villain lair hiding a deep-state top-secret project. Kills chain into combos; combos charge a personal aura meter; a full meter is spent as one cinematic blowout ("Pure Aura"). Everyone plays it 100% sincere.

Title: **John Gunman** (#70).

## Pillars

1. Holding the trigger is the game. Hipfire only.
2. Lots of lead, no bullet sponges.
3. Aura is the reward for being cool.
4. Every fight is a movie fight scene (trigger waves, real lulls).
5. Straight-faced absurd.

## Hard rules (from the decisions log; never regress)

Each rule maps to a row in `docs/01-decisions-log.md`. If a request or idea contradicts one, say so and do not build it unless the director explicitly reopens it.

1. **Co-op only.** 4-player PvE. No PvP, no versus modes. (#1)
2. **Hipfire only.** No aiming down sights, no zoom, no aim-assist "ADS lite". (#2)
3. **Belts and timed reloads.** The M60 runs 80-round belts (300 with Extended Mag) with endless spares and a timed reload; a hit speeds the reload up, and a perfect one also adds +1 to the multiplier, never fire rate; aura never runs the belt down. Real scarcity lives only in power weapons. (#46, #50, #67, was #3)
4. **No heat.** Removed: overheat, redline damage, active vent. Do not add barrel temperature, weapon cooldown meters or any heat proxy. (#7)
5. **No banking.** Removed: cash-out of unbanked aura via one-liner, handshake or lapse. Kill score streams straight into the aura meter; the only loss is the combo multiplier resetting. No aura piles on the floor. (#8, #9)
6. **One multiplier.** Score per kill = base × "xN". Medals every 5-kill streak add +1; cigar/joint, handshake, don't-look add +1 only inside the on-screen timing window; chained stunts (FLOW) add more per link; a perfect reload adds +1 (#67). One-liners only play when aura starts and ends. Nothing ever cashes out. (#10, #31, #45, #48)
7. **Handshake stays.** Do not trim it. (#6)
8. **Aura is personal.** One meter per player, charged by that player's own combo. Removed: shared team meter. (#11)
9. **Aura is spent only as a full blowout.** Full meter only, player-chosen timing, no partial spend, no pausing, no tap mode. (#12)
10. **Kill extension is built in.** Every kill during aura adds `aura.per_kill_extend_s` (0.3 s) up to `aura.duration_cap_s` (25 s). Removed: the "Double Feature" upgrade; Director's Cut is the upgrade that adds on top. (#13)
11. **Running is discouraged.** Sprinting away costs aura and combo; advancing and running to revive are exempt. The combat roll is removed: SPACE grabs rails and ropes. (#14, #33)
12. **Henchmen are humans.** Only the leadership (top bad guys) are lizard people. Removed: lizard henchmen. (#15)
13. **Big Lez is aggressive.** Loud Australian conspiracy ranter with a permanent joint. Never laid back. (#16)
14. **Narrative depth is parked.** Core gameplay first. (#17)
15. **Two enemy tiers in MVP**: henchmen and captains, plus one finale boss: the General / mutant at the end of The Collider (director reopened it, #34). The Heavy stays parked. (#18, #34)
16. **No bullet sponges.** Volume comes from enemy numbers. (#19)
17. **Medium tunnels.** Not too open, not cramped; long sightlines plus snaking chokepoints. (#20)
18. **Trigger-based waves with lulls.** No continuous spawning. (#21)
19. **Setting is CERN**: LHC tunnels into a Bond-lair cave. Not a space station. (#22)
20. **M60 first.** Minigun and others come later. (#23)
21. **Maps are rich and interconnected**, with Death Star style corridors and a bridge over a large hole in a more open room. (#25)
22. **Vanilla 80s leads**, no gimmick roles; on-the-nose surnames. (#4, #5)
23. **Henchman/officer VO** is Imperial-officer contempt energy, and is parked. (#24)
24. **Art direction is not locked.** Explore real rendering styles, not palettes only. (#26)
25. **Originality.** All characters, names, lines and audio original. No real-actor likenesses, no existing film characters, no film quotes, no use of the actual Wilhelm recording, no impersonation of real people.

## Engine rules

- **Godot 4.3+**, Forward+ renderer, **typed GDScript** everywhere (`var x: float`, typed function signatures, `class_name` for reusable nodes).
- **Signals over polling.** Systems talk through the `Events` autoload signal bus; names are listed in `docs/03-systems-spec.md` §14. Add new signals there first.
- **Numbers only from data.** Every gameplay number comes from `res://data/tuning.json` via the `Tuning` autoload (dotted key paths such as `combo.timer_s`). No magic numbers in scripts. Upgrade effects come from `res://data/upgrades.json` and are applied as per-player modifiers held in `RunState`, never by mutating `Tuning`.
- **Autoloads**: `Tuning` (read-only tuning), `Events` (signal bus), `RunState` (run, section, per-player combo/aura/upgrades, medals), `Settings` (preferences for this PC and per local seat; never gameplay rules).
- New tunables: add the key to `tuning.json` (keep the schema Studio HQ exports) and to the tables in `docs/03-systems-spec.md`. Keys the spec marks *proposed* are not in the JSON yet; add them when you implement the feature.
- Camera (first vs third person) is undecided: keep the camera rig swappable.
- Host-authoritative co-op: combo, aura, waves and damage resolve on the host and replicate.
- **Build for 4-player online co-op** (#43; splitscreen possible later). No single-player assumptions in new code: player state (input, camera, HUD, upgrades, steroids, aura) lives on the `Player`, never in a global or static; find players through the `"players"` group; only `is_local` players read input or drive a camera/HUD; keep gameplay outcomes separate from cosmetics so the host can own them. Known gaps: `godot/NETWORKING_TODO.md`.
- Do not edit `studio-hq/`; it is owned elsewhere.

## Where docs live

- `docs/00-canon.md`: locked decisions. `docs/01-decisions-log.md`: corrections.
- `docs/02-gdd.md` design · `03-systems-spec.md` systems · `04-level-design.md` levels · `05-art-direction.md` art · `06-audio.md` audio · `07-ui-hud.md` HUD · `08-narrative-and-voice.md` writing · `09-roadmap.md` milestones · `10-open-questions.md` · `11-references.md` · `12-parked-ideas.md` (not canon) · `13-level-kit.md` building levels from kit pieces.

## How the director works

- Wants **big menus of options, then cuts hard.** Offer a broad menu when asked to explore; after he cuts, delete the losers from live docs.
- **Hates clutter and fluff.** Short answers, tight docs, no filler.
- **Corrections must stick.** When the director corrects anything, add a row to `docs/01-decisions-log.md` (next number, Area, Was, Now) in the same turn, and update any doc that still shows the old idea.
- Outcome-oriented: just do it, don't block on him, fix root causes, build reusable levers (data-driven tuning, generic systems).
- **"Swarm", "zerg" or "fan it out"** means the pstack swarm pattern:
  1. Frame a done-predicate (what "finished" means, checkable).
  2. Partition the work into independent slices.
  3. Fan out parallel workers, each with a standalone brief (no shared context assumed).
  4. Aggregate into one report against the done-predicate.
