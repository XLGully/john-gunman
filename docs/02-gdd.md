# Game design document

Status: MVP design, derived from `00-canon.md` (which wins any conflict). Numbers quoted here are defaults from `godot/data/tuning.json`; the formulas live in `03-systems-spec.md`.

## 1. Pitch

A 4-player co-op PvE horde shooter. A cliché black-ops anti-terror unit of 80s action heroes hip-fires belt-fed machine guns down the tunnels of CERN, mowing down hundreds of comical henchmen, and uncovers a Bond-villain lair hiding a deep-state top-secret project. Nobody briefed them properly: their own briefing is redacted. Straight-faced absurd: everyone plays it 100% sincere while doing ridiculous things.

Co-op only. Working title undecided (AMMO-RICA front-runner).

## 2. Pillars

| Pillar | What it means in practice | What it rules out |
|---|---|---|
| Holding the trigger is the game | Hipfire only, unlimited M60 ammo, huge volumes of lead | ADS, reload management, heat |
| Lots of lead, no bullet sponges | Henchmen die to one M60 round; captains take about a second | Health-bar enemies, armour grind |
| Aura is the reward for being cool | Combos and style actions charge a personal meter spent as a blowout | Shared meters, cash-outs, partial spends |
| Every fight is a movie fight scene | Trigger waves, escalation, real lulls for quips and handshakes | Continuous spawning |
| Straight-faced absurd | Sincere heroes, bureaucratic villains, comical deaths | Winking, meme references, parody voices |

## 3. Player fantasy

You are the hero of an 80s action film who has been dropped into the wrong movie. You walk (never run) down a corridor with an M60 at the hip, brass pouring out, while men in yellow jumpsuits fall out of ceiling air vents and judder in the hail of fire. You light a cigar off the muzzle mid-fight. You shake your buddy's hand in slow motion as a gas tank goes up behind you, and you do not look at it. When your meter fills, the sunglasses slide on, the guitar kicks in and the room is yours for ten seconds that keep getting longer.

## 4. Core loop

### 10-second loop

Hold the trigger → kills chain (each refreshes the ~3 s combo timer, `combo.timer_s` = 3.0) → multiplier climbs ×1 → ×2 → ×3 → ×5 → ×10 → each kill streams score into your aura meter → slot a style action in the gap (one-liner after a big kill, cigar drag, handshake, walk away from an explosion) to spike the multiplier and refresh the timer → stay walking and stay in teammates' view (Witnessed) for more charge.

Tension: style actions pay most but expose you (`style.animation_s` = 1.2 s not firing); sprinting away or cowering drains aura.

### Wave loop (about 60-120 s)

Approach → telegraphed trigger (klaxon, PA taunt, lights) → escalating fight from ahead, flanks and above → captains arrive and rally → explosive props at the chokepoint pay off → last enemy drops → **real lull** (`waves.lull_s` = 6.0 s minimum): one-liners, handshakes, revives, regroup → advance to the next trigger.

Lulls are longer than the combo timer, so keeping a chain alive across one means spending a style action in the quiet. That is the intended move.

### Run loop (about 15-20 min, MVP)

Three short sections (Service tunnel → Beam pipe and bridge → Redacted blast door and cavern edge) → after each of the first two sections each player picks one of three upgrade cards (from a pool of 16, cards stack) → classification signage escalates door by door → finale wave → villain reveal on the PA. Target: 2-4 aura activations per player per run (`aura.target_activations_per_run` = 3).

## 5. Weapons

### Primary: heavy machine guns (unlimited ammo, hipfire only, always available)

**M60 (MVP).** Fires immediately: no spin-up, no heat. Heavy belt-fed rhythm, brass pouring out.

| Stat | Key | Default |
|---|---|---|
| Fire rate | `m60.fire_rate_rpm` | 600 |
| Damage per round | `m60.damage` | 34 |
| Hipfire spread | `m60.hipfire_spread_deg` | 2.5 |
| Range | `m60.range_m` | 80 |
| Recoil kick | `m60.recoil_kick` | 0.02 |
| Casing every N rounds | `m60.casing_eject_every` | 1 |

34 damage one-shots a henchman (30 hp); a captain (300 hp) takes 9 rounds, about 0.9 s at 600 rpm.

**Later primaries:** minigun (fire rate ramps while held, spins down slowly on release, whine climbs with rate), M249, MG3 (absurd fire rate). Removed: overheat, redline and venting.

### Power weapons (scarce, separate slot: pick up, empty, drop)

Sources: weapon lockers and captain drops. During aura, power weapons have unlimited ammo.

| Weapon | Behaviour | Role | Scope |
|---|---|---|---|
| Drum grenade launcher | 6-round revolver drum, toggle bounce/impact, most generous ammo | Crowd and chokepoint clearing | **MVP** |
| Quad rocket launcher (Commando style) | Tap one rocket or hold for a four-rocket salvo, dumb-fire | Destruction | Later |
| Akimbo auto-shotguns (AA-12/USAS-12 style) | One trigger per gun; arms-out wide cone or crossed tight spread; recoil walks you backwards ("recoil, not retreat"); ×1.5 aura on kills | Close-range showboating | Later |
| Explosive-tipped bow | Slow silent draw, arcs, 6-8 arrows, huge blast | Trick shots, highest aura per kill | Later |
| Charge laser (Spartan-laser style) | ~2.5 s charge, beam pierces a whole corridor, charges faster the higher your combo | Corridor wipes | Later |

### Melee

Gives extra aura but is deliberately rare and risky. Out of MVP. The game stays about lead, not brawling.

## 6. Combo and style actions

- Every kill builds the combo and refreshes the timer. Timer lapses or you go down: combo resets to zero. That reset is the only loss in the economy (no banking).
- Base multiplier climbs with chain length: thresholds 0 / 10 / 25 / 50 / 100 kills give ×1 / ×2 / ×3 / ×5 / ×10.
- Style actions add to a separate style multiplier (starts at 1.0, decays back toward 1.0, capped at ×4.0). Total multiplier = base × style.

| Style action | Spike | Notes |
|---|---|---|
| One-liner | +0.4 | Only inside the 3 s quip window after a big kill |
| Cigar / joint drag | +0.3 | Lighting up (cosmetically off the muzzle); exposed during the animation |
| Handshake | +0.8 to **both** | Two adjacent players, forearm clasp, slow-mo, shockwave; exposes both. The biggest spike |
| Don't look at the explosion | +0.5 | Walk away from an explosion without turning the camera; slow-mo stinger |

Anti-spam: repeating the same action within 20 s gives half as much each time ("SEEN IT"). Every style action costs exposure.

## 7. Aura

- **Personal**: each player has their own meter, charged by their own combo (score × total multiplier × Witnessed × charge scale). Capacity 1500.
- **Spent as one full-power blowout ("Pure Aura")** when the meter is full, at the moment the player chooses. Tactical in timing only. Full meter only, no pausing.
- **Activation**: 1.5 s slow-mo cut, sunglasses slide on, low hero camera, guitar kicks in.
- **Effects**: combo timer frozen, double damage, explosions ×1.5, henchmen panic and scatter, unlimited power-weapon ammo.
- **Duration**: 5 s base; every kill adds 0.3 s (built in, not an upgrade); cap 25 s.
- **End**: shockwave and a hard musical sting.
- **Synchronized aura**: two or more players activating within 1 s of each other get ×1.25 duration and ×1.25 damage.
- Tactical uses: survive a surround, protect a big combo through a chokepoint, burst down the hardest moment.

Pacing at defaults: a solo, unwitnessed, no-style chain fills the meter in 87 kills; witnessed by one teammate, 67; by all three, 57.

## 8. Witnessed, running, cowering

| Modifier | Rule | Default |
|---|---|---|
| Witnessed | Aura gains multiplied while teammates have you on screen | ×1.5 (one or two watching), ×2.0 (all three) |
| Running | Sprinting away from enemies drains aura and accelerates the combo timer; advancing and running to revive exempt | 40 aura/s |
| Combat roll | Free; lets walking players dodge | 3 m, 1.2 s cooldown |
| Cowering | Sitting out of the fight behind cover beyond a grace period drains a little | 4 s grace, then 5 aura/s |

Walk speed 4.2 m/s, sprint 6.5 m/s. The squad is pushed to fight shoulder to shoulder and walk into the fire.

## 9. Medals

Multikill ladder (chain length in one combo):

| Kills | Medal | Presentation |
|---|---|---|
| 10 | Warm-Up | Corner toast |
| 20 | Brrrrrt | Corner toast |
| 50 | Workplace Incident | Corner toast |
| 100 | Mass Layoff | Centre splash |
| 250 | Hiring Freeze | Centre splash |
| 500 | Hostile Takeover | Centre splash |
| 1,000 | Pure Aura | Centre splash; only possible during aura |

Style medals (MVP short list): **Don't Look Back** (walked away from an explosion), **Firm Handshake** (handshake under heavy fire), **Never Ran** (section without sprinting away), **Combined Arms** (three weapons in one combo), **Lost It All** (shame medal: downed on a 100+ combo; the villain gloats on the PA).

HUD rule: small medals stack quietly in a corner; only 100+ multikills splash centre screen.

## 10. Enemies and the comical-death system

No bullet sponges. Two MVP tiers.

| Tier | Look | Behaviour | Numbers |
|---|---|---|---|
| Henchman (fodder) | Human private-military security, matching yellow jumpsuits | Bad aim on purpose; dangerous only in numbers; arrives from funny places | 30 hp, 3.0 m/s, 15% accuracy, 4 dmg every 0.9 s |
| Captain (elite) | Officer, red suit or beret, readable in a crowd | Aims; rallies henchmen within 8 m (they stop panicking; they falter when he dies); resists aura panic; 50% chance to drop a power weapon, else aura | 300 hp, 2.6 m/s, 50% accuracy, 12 dmg every 0.6 s |

The henchmen are ordinary humans who mostly do not know who they work for. Only the leadership are lizard people.

Entry points: air vents and ceiling drops, rappel lines, ladders and fire poles, lockers, crates, maintenance hatches (conga lines out of tiny hatches), side doors, and the one who was already standing in the corner.

Comical deaths are a system:

- **Shake-and-dance**: under sustained fire a henchman judders far too long before crumpling (Scarface overkill). Holding fire on a dead one costs only time.
- **Ragdoll launch** into walls, over railings, off gantries into the void.
- **Trip-and-flip** while running; **slow reproachful slump** onto a console that sparks.
- Helmets pop off, weapons clatter, props break.
- Audio: an original Wilhelm-style scream library (never the real recording), pitch-randomised and rate-limited, with long fading screams for falls; big deaths duck other audio briefly.

Parked (not MVP): the Heavy finale boss, charger, rafter sniper, breacher, mega dinosaurs. See `12-parked-ideas.md`.

## 11. Explosive props

Every chokepoint has one. Red barrels, gas cylinders, cryo coolant tanks, transformer boxes. Two M60 rounds set one off (40 hp); 200 damage in a 4 m radius; neighbours chain after 0.15 s; prop kills score ×2. The don't-look action needs them.

## 12. Roguelite layer

Between sections each player picks one of three cards drawn from a combined pool of 16. Cards stack.

| Weapon (M60) | Aura |
|---|---|
| Heavy Barrel: +20% fire rate | Fast Charge: +25% charge |
| Momentum: fire rate scales with combo, up to +50% at ×10 | Deep Reserves: +40% capacity, blowout hits harder |
| Penetrator Rounds: pierce 3 | Showman: +50% style spikes |
| Ricochet Rounds: ~30% of metal hits bounce to a nearby enemy | Director's Cut: +0.2 s per kill and +8 s cap on top of the built-in extension |
| Incendiary Belt: 3 s burn, ignites props | Overflow: meter to 150%, stronger blowout |
| Explosive Tips: every 8th round is a small blast | Slow Burn: +1 s combo timer, slower decay |
| Knockback Rounds: bigger ragdoll launches | Witness Protection: Witnessed ×2 / ×2.5 |
| Hair Trigger: fire rate climbs while held | Not Today: once per section, auto-spend aura to refuse a down |

## 13. Co-op

- 4 players, host-authoritative, drop-in at section boundaries (assumption, see `10-open-questions.md`).
- Co-op is load-bearing in the design: handshake needs two players, Witnessed rewards staying in view, synchronized aura rewards coordination, revives create running-to-help moments (exempt from the running penalty).
- Downed: combo resets; aura meter is kept; teammates revive in 3 s; bleed-out 30 s.
- Each player's aura glow is visible to the squad so everyone can see who is close to READY and plan a sync.

## 14. MVP scope vs later

| In MVP | Later | Parked (not canon) |
|---|---|---|
| M60 | Minigun, M249, MG3 | Mogging Tuesday, Overdrive, Bulwark power-ups |
| Henchmen (gun-shooting, ragdolls, Wilhelm-style screams) and captains | Quad rockets, akimbo shotguns, bow, charge laser | Heavy boss, charger, rafter sniper, breacher |
| Combo + one-liner, cigar/joint, handshake, don't-look | Full medal list | Mega dinosaurs |
| Personal aura with built-in kill extension | Full voice library | Henchman/officer VO library |
| Exploding props | Melee | Aura reputation across runs |
| Trigger waves with lulls; 3-section run | Character gimmicks (only if reopened) | Big Lez backstory |
| Weapon and aura upgrade picks | | |
| Drum grenade launcher | | |
| 4-player co-op | | |
| Sound pass; CERN signage and PA flavour | | |
