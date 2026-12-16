# Game canon: the single source of truth

Status as of 2026-12-14. Everything below was decided in the design chat. Where an idea was proposed and later corrected by the director (the user), only the corrected version is canon; the correction itself is logged in `01-decisions-log.md`. If any other document disagrees with this file, this file wins.

Working title: **undecided**. Shortlist: AMMO-RICA (front-runner), RPM, DON'T LOOK BACK, SEVERANCE PACKAGE, HENCHPOCALYPSE, MOE DEMDOWN, BULLET HELL YEAH. Do not use "aura" in the title: "Aura Farmers" (a Steam zone-control game) and "Aura Farm" (a 4-player co-op tower-defense roguelike) already exist, and the aura-meme space is crowded.

Engine: **Godot 4**. Director is building it.

---

## 1. Pitch

A 4-player co-op PvE horde shooter. A cliché black-ops anti-terror unit of 80s action heroes hip-fires belt-fed machine guns down the tunnels of CERN, mowing down hundreds of comical henchmen, and uncovers a Bond-villain lair hiding a deep-state top-secret project. Straight-faced absurd: everyone plays it 100% sincere while doing ridiculous things.

Energy references: Battlefront (2005) clone commander chaingun and corridor maps (Death Star corridors, Rhen Var ice caves, Bespin platforms); BF3 Operation Metro 24/7 nade spam and LMG suppression; CS:GO Negev; BattleBit Wakistan bridge; Halo Reclaimer; Wakaliwood ("Who Killed Captain Alex") commandos firing at nothing with pure aura; Rambo M60 hipfire; TF2 Heavy; Bond-lair shootouts (GoldenEye archives: soldiers stacked on stairs and catwalks); Scarface; Bad Company / Predator / Expendables camaraderie; Duke Nukem one-liners.

PvP was considered too complicated: **co-op only**.

## 2. Pillars

1. **Holding the trigger is the game.** Hipfire only, huge volumes of lead, no aiming down sights, ever.
2. **Lots of lead, no bullet sponges.** Enemies die fast; the volume comes from enemy numbers, overkill and area suppression.
3. **Aura is the reward for being cool.** Combos and style actions charge a personal aura meter that you spend on a cinematic blowout.
4. **Every fight is a movie fight scene.** Trigger-based waves with lulls for one-liners and handshakes.
5. **Straight-faced absurd.** Comedy comes from total sincerity.

## 3. Weapons

**Primary (unlimited ammo, hipfire only, always available):** heavy machine guns.
- **M60 first** (MVP). Fires immediately, no spin-up, no heat. Heavy belt-fed rhythm, brass pouring out.
- Later: minigun (fire rate ramps up while the trigger is held and spins down slowly on release; the spin-up whine climbs with rate), M249, MG3 (absurd fire rate).
- **No overheat.** Heat, redline and venting were cut.

**Power weapons (scarce, separate slot, pick up, empty, drop):**
- Commando-style **quad rocket launcher**: tap one rocket or hold for a four-rocket salvo; dumb-fire; best at destruction.
- **Drum grenade launcher**: 6-round revolver cylinder, toggle bounce/impact grenades, the most generous ammo. **MVP power weapon.**
- **Akimbo auto-shotguns** (AA-12 / USAS-12 style): one trigger per gun, arms-out wide cone or crossed-guns tight spread, recoil walks you backwards ("recoil, not retreat"), ×1.5 aura multiplier on kills.
- **Explosive-tipped bow** (Rambo style): slow silent draw, arcs, very scarce (6-8 arrows), huge blast, best trick shots, highest aura per kill.
- **Charge laser** (Spartan-laser style): ~2.5 s charge, beam pierces a whole corridor; charges faster the higher your combo (the old heat link was removed with overheat).

Sources: weapon lockers, captain drops. During aura, power weapons have unlimited ammo.

**Melee:** gives extra aura but is deliberately rare and risky. The game stays about lead, not brawling.

## 4. Combo and aura (the core economy)

### Combo
- Every kill builds your combo and refreshes a **~3 second timer**. If the timer lapses, or you are downed, the combo resets to zero.
- The combo has a **multiplier** that climbs as the chain lives: ×1 → ×2 → ×3 → ×5 → ×10 and up.
- Every kill scores at the current multiplier, and that score **streams continuously into your personal aura meter**.
- **There is no banking.** Nothing to cash out, nothing to evaporate. The only loss is the multiplier resetting.

### Style actions (spike the multiplier)
Each gives a burst to the combo multiplier and refreshes the timer:
- **One-liner**: a quip in the short window after a big kill.
- **Cigar / joint drag**: lighting up (optionally off a hot barrel); exposed during the animation.
- **Handshake**: two adjacent players, forearm clasp, slow-mo, shockwave. The biggest spike, boosts **both** players, exposes both. The director specifically wanted this kept.
- **Don't look at the explosion**: walk away from an explosion without turning the camera; slow-mo stinger.

Anti-spam: repeating the same action gives less each time ("SEEN IT"); every style action costs exposure (an animation where you are not firing and can be hit).

### Aura
- **Personal**, not shared. Each player has their own meter, charged by their own combo.
- **Spent as one full-power cinematic blowout ("Pure Aura") when the meter is full, at the moment the player chooses.** Tactical in timing only. **No partial spend, no pausing.** It is a big movie moment.
- Activation: ~1.5 s slow-mo cut, sunglasses slide on, low hero camera angle, the guitar kicks in.
- Effects: combo timer frozen (the chain cannot drop), double damage, bigger explosions, henchmen panic and scatter, unlimited power-weapon ammo.
- **Duration: ~5 s base; every kill during aura adds ~0.3 s, built in (not an upgrade); cap ~25 s.**
- Ends with a shockwave and a hard musical sting.
- **Synchronized aura**: two or more players activating within about a second of each other get a longer, stronger version.
- Tactical uses: survive a surround, protect a big combo through a chokepoint, burst down the hardest moment.

### Other aura modifiers (kept)
- **Witnessed**: combo gains are multiplied when teammates have you on screen (×1.5, ×2 with all three watching). Keeps the squad fighting shoulder to shoulder.
- **Running is discouraged**: sprinting away from enemies costs aura and combo; walking is rewarded. Advancing toward enemies and running to revive are exempt. A combat roll costs nothing so walking players can still dodge.
- Cowering behind cover for too long drains a little.

## 5. Medals and feedback

Multikill ladder: 10 **Warm-Up**, 20 **Brrrrrt**, 50 **Workplace Incident**, 100 **Mass Layoff**, 250 **Hiring Freeze**, 500 **Hostile Takeover**, 1,000 **Pure Aura** (only possible during aura).

Style medals (short list): **Don't Look Back** (walked away from an explosion), **Firm Handshake** (handshake under heavy fire), **Never Ran** (section without sprinting), **Combined Arms** (three weapons in one combo), **Lost It All** (shame medal: downed on a 100+ combo; the villain gloats).

HUD rule: small medals stack quietly in a corner; only 100+ multikills get a centre-screen splash. Floating +AURA numbers in a chunky retro font.

## 6. Enemies

No bullet sponges. MVP has **two tiers**:
- **Henchmen (fodder)**: human private-military security in matching jumpsuits (yellow = basic). Bad aim on purpose, dangerous only in numbers. Die near-instantly. Arrive from funny places: vents, ceiling drops, rappel lines, ladders and fire poles, lockers, crates, maintenance hatches, conga lines out of tiny hatches, the one who was already standing in the corner.
- **Captains (elite)**: officers, red suits or berets, readable in a crowd. The threat is damage, not health (about a second of concentrated fire). They aim, they buff nearby henchmen (who stop panicking while the captain lives and falter when he dies), they resist panic during aura, and they drop power weapons or aura.

**Comical deaths are a system** with variety:
- Shake-and-dance: under sustained fire a henchman stands and judders far too long before crumpling (Scarface overkill; holding fire on a dead one costs only time).
- Ragdoll launch into walls, over railings, off gantries into the void.
- The trip-and-flip; the slow reproachful slump onto a console that sparks.
- Helmets pop off, weapons clatter, props break.
- Audio: an **original** Wilhelm-style scream library (the actual Wilhelm recording is not to be used), pitch-randomised and rate-limited, with long fading screams for falls; big deaths duck other audio briefly.

Parked for later: the tanky **Heavy** finale boss (durable through armour plates you strip and weak points, never a hidden health bar), charger, rafter sniper, breacher. Mega dinosaurs are parked entirely.

Henchman and officer voices (parked, needs workshopping): Imperial-officer contempt in the spirit of Battlefront's "rebel scum" barks. Venomous, hammy, absurdly personal hatred for "intruders" who are "not cleared to be here", against the heroes' deadpan. All lines must be original.

## 7. Setting and story

- **CERN.** The squad fights down the Large Hadron Collider beam-pipe tunnel and service tunnels, descending, and uncovers a **Bond-villain-lair cave** hiding a deep-state top-secret project.
- **Escalating classification signage** on doors doubles as a joke and wayfinding: `SECRET//NOFORN` → `TOP SECRET//SCI//ORCON` → `TS//SI-GAMMA//HCS//BIGOT LIST ONLY` → `SPECIAL ACCESS REQUIRED - UNACKNOWLEDGED SAP` → a blast door whose marking is fully redacted.
- The squad is **not cleared for its own mission**: the briefing is redacted. They find out in real time.
- **Villain**: smug, on the PA, taunting. **Only the top bad guys (the leadership) are lizard people**; the henchmen are ordinary humans who mostly do not know who they work for.
- Thesis line: *"Sir, we're an anti-terrorist unit. We weren't trained in hand-to-hand combat with a dinosaur." / "Then improvise, soldier."*
- Lore flavour: the LHC magnets are cryogenically cooled.

### The squad
A rag-tag black-ops unit with Expendables / Bad Company / Predator camaraderie. Vanilla 80s action-lead style: built like triangles, yoked, bare-chested, huge jawlines, sincere. Names are on-the-nose but vanilla (working: Brock Hardcastle, Rex Ironside, Jack Blastwell, John Gunman). **All characters must be original designs**, not the likeness of any real actor or film character.
- **The Commando** (Schwarzenegger-era archetype): leader, cigar, flat literal one-liners.
- **The Veteran** (jungle-vet archetype): says the least, owns the bow.
- **The Operator** (Predator-era archetype): sharp, cocky, the handshake guy.
- **The Heavy ("Big Lez" energy)**: an **aggressive** Australian conspiracy ranter with a permanent joint. Not laid back. Loud, red-faced, vindicated: he has been screaming about the lizard-people elite for years. Original voice in the ranting-conspiracy-theorist archetype; never an impersonation of a real person.

### One-liners
Deadpan 80s, said with total sincerity; Big Lez is the only one who shouts. Original lines only, never film quotes. Examples: "Access denied." "Reduced headcount." "That's classified now." "Clocking out." "Overtime starts now." (aura) Big Lez: "I TOLD YA. TOLD. YA." Rotate a deep bench; the rarest voice (the Veteran) lands hardest.

## 8. Level design

- **Linear corridor shooter.** Medium corridors: not cramped, not too open (open areas make it too easy). Long sightlines plus a few snaking chokepoints. Death Star corridors, Metro, Rhen Var caves, Bespin platforms.
- **Must include a bridge over a large hole in a more open room.**
- Spaces lend themselves to lots of bullets. Destructible, temporary cover. Every chokepoint has an explosive. Enemies come from ahead, flanks and above. Smoke builds up through a heavy wave.
- **Trigger-based waves** that play like a movie fight scene: approach, telegraphed trigger, escalating fight, a real lull (one-liners, handshakes, regroup), advance to the next trigger. Clear-plus-advance triggering by default; position triggers for scripted ambushes. Director-style intensity pacing.

### MVP run (3 short sections, upgrade pick between each)
1. **Service tunnel** (teaches the loop): medium corridor, a couple of exploding props, 2-3 waves.
2. **Beam pipe / bridge over the void**: blue magnet housing, chokepoint, gantries, rappel drops, the bridge set piece, knockback into the void.
3. **Redacted blast door → cavern edge finale**: biggest wave, henchmen stacked on catwalks, then the reveal on the PA.

Detailed grey-box (current draft): entry → tight corridor → two-tier release room with a maintenance flank loop overhead → blast-door corridor → vertical corridor down → bridge-over-void room (main bridge, lower catwalk, destructible supports, rappel drops, far gantry) → curved pipe → finale cavern (multi-tier, breach pods, reveal zone). Open question: does the bridge room become the finale?

## 9. Roguelite layer

Between sections, pick one of three cards drawn from a combined pool of 16. Cards stack.

Weapon (M60): Heavy Barrel (+20% fire rate) · Momentum (fire rate scales with combo, up to +50% at ×10) · Penetrator Rounds (pierce 3) · Ricochet Rounds (~30% of metal hits bounce to a nearby enemy) · Incendiary Belt (3 s burn, ignites props) · Explosive Tips (every 8th round is a small blast) · Knockback Rounds (bigger ragdoll launches) · Hair Trigger (fire rate climbs while held).

Aura: Fast Charge (+25% charge) · Deep Reserves (+40% capacity) · Showman (+50% style spikes) · Director's Cut (+0.2 s per kill and +8 s cap on top of the built-in extension) · Overflow (meter to 150%, stronger blowout) · Slow Burn (+1 s combo timer, slower decay) · Witness Protection (Witnessed ×2 / ×2.5) · Not Today (once per section, auto-spend aura to refuse a down).

Target: 2-4 aura activations per 3-section run.

## 10. MVP scope

In: M60 · henchmen (gun-shooting, ragdoll, Wilhelm-style screams) and captains · combo and style actions (one-liner, cigar/joint, handshake, don't-look) · personal aura with built-in kill extension · exploding props · trigger waves with lulls · 3-section run · weapon and aura upgrade picks · drum grenade launcher · 4-player co-op · sound pass · CERN signage and PA flavour.

Out (later): other weapons and power weapons, power-ups (Mogging Tuesday, Overdrive, Bulwark), Heavy boss, mega dinosaurs, full medal list, full voice bank, melee, character gimmicks.

Build order: (1) M60 feels great against dummies in a grey-box tunnel; stop and fix if not. (2) Henchmen deaths and audio. (3) Combo, style actions, aura. (4) Exploding props. (5) Three sections, waves, lulls, upgrade picks. (6) Upgrade pools. (7) Sound and signage.

## 11. Parked ideas (not canon, available later)

Mogging Tuesday power-up (golden calendar page; mog field freezes and demoralises henchmen; triple spawn on real Tuesdays; "Industrial Action" medal). Overdrive and Bulwark buffs. Other power weapons. Heavy boss. Mega dinosaurs. Henchman VO bank. Aura reputation across runs. Big Lez backstory: command only brought him because they needed the one man who believed in lizard people.

## 12. Art, HUD, audio

- **Art direction: not locked.** The director wants **80s retro** and real rendering styles (cartoon, cel-shaded and so on), not just UI palettes. Explorations: a Design Lab (49 HUD palette/type directions) and a live Rendering Lab (19 real-time rendering styles, each with a Godot recipe). Concept renders were made for cel-shaded 3D, 80s Saturday-morning cartoon cel, airbrushed action poster and 16-bit pixel art.
- HUD: combo multiplier + kills + timer, personal aura meter (charging → READY), one-liner pop, medal toasts, upgrade cards, captain marker, downed state. Recommended hybrid: a diegetic glow on the character that grows with charge (teammates can read it, which feeds Witnessed) plus a compact corner readout.
- Audio: classic action-movie palette. Ricochet whines (randomised, rate-limited), brass tinkling, surface-specific impacts, big bassy explosions, corridor slapback reverb, ducking for key lines, original Wilhelm-style screams. Music: brassy spy / surf / 80s guitar that ramps with wave intensity; Pure Aura switches to a heavy guitar version.

## 13. Open questions

1. **Camera**: first-person or third-person? Not decided. The prototype should keep it swappable.
2. Final title.
3. Art direction (see section 12).
4. Bridge room as finale, or a mid-run beat?
5. Henchman and officer VO bank.
6. Finale boss design (Heavy / lizard leadership / mega dinosaur).

## 14. How the director likes to work

- Wants big menus of options, then cuts hard. Hates clutter and fluff; corrects quickly and expects the correction to stick.
- When he says "swarm", "zerg" or "fan it out", use the pstack swarm pattern: frame a done-predicate, partition, fan out parallel workers with standalone briefs, aggregate into one report.
- Outcome-oriented: just do it, don't block on him, fix root causes, build reusable levers.
