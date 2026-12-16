# Roadmap: MVP milestones M0-M6

Follows the canon build order exactly: (1) M60 feel → (2) henchmen deaths and audio → (3) combo, style actions, aura → (4) exploding props → (5) three sections, waves, lulls, upgrade picks → (6) upgrade pools → (7) sound and signage. One milestone per step. **If M0 does not feel great, stop and fix it before anything else.**

Co-op is MVP scope and several M2 systems (handshake, Witnessed, sync aura) need more than one player, so host/join scaffolding starts in M0 and grows each milestone (assumption: the build order lists features, not networking, so networking rides along).

Departments: **GD** Game Design · **ENG** Engineering · **ART** Art & Rendering · **AUD** Audio · **LD** Level Design · **WRI** Writing & Voice · **PQA** Production & QA.

---

## M0: M60 feels great against dummies in a grey-box tunnel

**Goal:** holding the trigger is already fun with nothing else in the game.

| Dept | Tasks |
|---|---|
| GD | Define the feel checklist (first-shot latency, rhythm, kick, brass, impact); first tuning pass of `m60.*` and `movement.*` |
| ENG | Autoloads `Tuning` (loads `res://data/tuning.json`, dotted keys), `Events`, `RunState`; player controller (walk 4.2, sprint 6.5, roll 3 m / 1.2 s); swappable first/third-person camera rig; M60 hitscan (600 rpm, 2.5° spread, 80 m, recoil 0.02, casing every round); target dummies (30 hp, ragdoll on death); host/join for 2 local instances |
| ART | Grey-box materials; placeholder M60 and hero capsule; muzzle flash, tracer, impact sparks, brass mesh |
| AUD | Placeholder M60 loop + transient, brass tinkle, 3 impact surfaces, corridor slapback on one bus |
| LD | 40 m grey-box service tunnel (4 m wide, a dogleg, one raised walkway) |
| WRI | None |
| PQA | Repo/run instructions verified from README; 60 fps target on the director's machine with 40 dummies; feel review session |

**Acceptance:** first shot on the press frame; 600 rpm audible rhythm; dummies die in one hit and ragdoll; no gameplay number in code (grep the scripts); camera toggle works; two instances connect. Director signs off "feels great".

**Risks:** hitscan feel muddy at 600 rpm (fix with per-shot transients and screen kick); camera indecision (keep the rig swappable, decide later).

## M1: Henchmen deaths and audio

**Goal:** killing henchmen is the funniest thing in the game.

| Dept | Tasks |
|---|---|
| GD | Death-style priority rules and weights; henchman fire pressure tuning (`henchman.*`) |
| ENG | Henchman AI (SPAWN_ENTRY, ADVANCE, ENGAGE, DYING, RAGDOLL, CORPSE); shake-and-dance (0.35 s after last hit, hard cap); ragdoll launch (impulse 9.0); trip-and-flip, slump, over-railing; corpse lifetime 6 s and corpse cap; spawn entries (air vent drop, rappel, ladder, hatch, door); captain AI with rally/falter; enemy replication |
| ART | Henchman (yellow) and captain (red) grey-box models with ragdoll skeletons; helmet pop; weapon clatter; console prop |
| AUD | First 30 takes of the original Wilhelm-style scream library, pitch randomisation, rate limit; fall screams; helmet/rifle foley |
| LD | Spawn point prefabs for each entry type |
| WRI | None (henchman VO parked) |
| PQA | Perf with 40 alive + 60 corpses; scream rate-limit test |

**Acceptance:** 40 henchmen alive at 60 fps; at least 5 distinct death styles seen in a 2-minute test; holding fire on a dancing corpse keeps it dancing; no scream repeats back to back; captain dies in about 0.9 s of fire and nearby henchmen falter.

**Risks:** ragdoll perf at volume (pool ragdolls, sleep early, corpse cap); ragdoll replication jitter (simulate ragdolls locally per client, replicate only the initial impulse).

## M2: Combo, style actions, aura

**Goal:** the core economy works and the blowout feels like a movie moment.

| Dept | Tasks |
|---|---|
| GD | Validate pacing: kills to fill (87 / 67 / 57); target 2-4 activations per run; tune style values |
| ENG | Combo state machine (timer 3.0, thresholds/multipliers, reset on lapse/downed); style mult (spikes, falloff 0.5 over 20 s, decay 0.05/s, cap 4.0); one-liner window, cigar/joint, handshake pairing, don't-look detector; aura CHARGING/READY/ACTIVATING/ACTIVE/ENDING; built-in kill extension 0.3 s to 25 s; sync groups (1.0 s, ×1.25/×1.25); Witnessed raycasts; running and cowering drains; downed/revive; medals ladder |
| ART | Aura glow shader (grows with charge); sunglasses slide; low hero camera; end shockwave VFX; style-action placeholder animations |
| AUD | Aura guitar switch and end sting; style-action signature sounds; UI ticks |
| LD | Lull-heavy test room for style actions |
| WRI | First 30 one-liners recorded as temp VO or text-to-speech placeholders |
| PQA | 4-player session; verify no aura gain while active; verify full-meter-only activation |

**Acceptance:** a 100-kill chain fills one meter; activation only at READY, no partial spend; every kill during aura adds 0.3 s up to 25 s; two players activating within 1 s get a synced aura; downed resets combo but keeps the meter; style repeats show SEEN IT and halve.

**Risks:** global slow-mo feels bad for the other three players (fallback: slow-mo only on the activator's camera presentation); Witnessed raycasts cost (4 Hz tick, cache).

## M3: Exploding props

**Goal:** every chokepoint has a payoff.

| Dept | Tasks |
|---|---|
| GD | Prop placement rules; prop kill bonus ×2.0 check |
| ENG | Prop state machine (40 hp, 4 m, 200 dmg, chain 0.15 s), falloff, instigator credit, aura explosion scale ×1.5, player damage mult; destructible cover; drum grenade launcher (6 × 4 drums, 3.5 m, 150 dmg, bounce fuse 1.2 s, impact toggle); weapon lockers and captain drops |
| ART | Barrel, gas cylinder, cryo tank, transformer; explosion VFX; smoke build-up |
| AUD | Bassy explosion set, chain stagger, debris tails |
| LD | Prop clusters in the grey-box tunnel |
| WRI | Prop-chain one-liners |
| PQA | Chain of 10 props performance; credit attribution test |

**Acceptance:** chains propagate with visible 0.15 s steps; prop kills score double; don't-look triggers off a prop explosion; grenade launcher picks up, empties and drops; unlimited ammo during aura.

**Risks:** physics explosions plus ragdolls spike frame time (cap simultaneous ragdoll activations per frame).

## M4: Three sections, waves, lulls, upgrade picks

**Goal:** a full 15-20 minute run, start to reveal.

| Dept | Tasks |
|---|---|
| GD | Wave tables (`04-level-design.md`) tuned for 4 players; player-count scaling |
| ENG | Wave director (DORMANT/TELEGRAPH/ACTIVE/MOP_UP/LULL, CA and POS triggers, max alive 40, spawn every 0.35 s, lull 6 s minimum); section flow and loading; upgrade pick screen (3 of 16, per player); run fail/complete |
| ART | Grey-box to blockout dressing for all 11 rooms; blue magnet housing; bridge and void; cavern tiers |
| AUD | Music intensity layers 1-5 and lull layer (temp tracks) |
| LD | Build sections 1-3 per maps; bridge room set piece; Death Star corridors; signage plates |
| WRI | Redacted briefing; villain PA lines for telegraphs, lulls and the reveal |
| PQA | Full-run playtests; measure activations per player per run |

**Acceptance:** a 4-player squad completes all three sections; every wave uses at least two directions; lulls are real (no spawns); each player picks a card after sections 1 and 2; activations per player land in 2-4.

**Risks:** pacing too long or short (tune wave sizes first, not enemy health); bridge room too open (add cover on the bridge, keep the far gantry pressure).

## M5: Upgrade pools

**Goal:** all 16 cards work and stack per the rules.

| Dept | Tasks |
|---|---|
| GD | Stacking sanity table; card value pass |
| ENG | Modifier system in `RunState`; all 8 weapon and 8 aura cards from `upgrades.json`; unique-card exclusion; Not Today logic |
| ART | Card art templates; Explosive Tips and Incendiary VFX; ricochet tracer |
| AUD | Card pick sounds; ricochet variant whine; burn loop |
| LD | Metal-surface tagging for Ricochet Rounds |
| WRI | Card names and one-line text final pass (keep canon names) |
| PQA | Each card tested solo and stacked twice; no card breaks the full-meter-only rule |

**Acceptance:** every card's effect measurable in a debug overlay; stacking matches `03-systems-spec.md` §11; Director's Cut raises the cap to 33 s; Overflow overfills to 150%.

**Risks:** stacked fire-rate cards explode perf (cap rpm in tuning if needed).

## M6: Sound and signage

**Goal:** it sounds and reads like the movie.

| Dept | Tasks |
|---|---|
| GD | Medal list final for MVP; HUD clutter cut |
| ENG | Ducking system; reverb zones; HUD hybrid final (glow + corner readout); medal toasts and 100+ splash |
| ART | Signage plates for all five ladder rungs; art-direction preset chosen by the director applied |
| AUD | Full sound pass: scream library complete, ricochets, brass, surfaces, explosions, music cues with aura guitar; mix rules |
| LD | Signage placement and sightlines; smoke tuning per intensity |
| WRI | One-liner library recorded or final placeholder; villain PA set |
| PQA | Mix review; MVP sign-off playtest with the director |

**Acceptance:** every element in `07-ui-hud.md` implemented; ducking audible for one-liners and PA; every signage rung visible on the critical path; director signs off MVP.

**Risks:** art direction not chosen by M6 (run M6 with the shortlist preset the director leans toward, swap later).

---

## First week (starting Tuesday 2026-12-15)

| Day | Focus | Done when |
|---|---|---|
| 1 | Open the project (README), paste the first prompt. Autoloads `Tuning`, `Events`, `RunState`; verify `tuning.json` loads and a debug overlay prints a few keys | Project runs; overlay shows `m60.fire_rate_rpm = 600` |
| 2 | Player controller (walk, sprint, roll) + swappable camera rig; 40 m grey-box tunnel | Walk the tunnel in both camera modes |
| 3 | M60: hitscan, spread, recoil kick, muzzle flash, tracers, brass ejection, placeholder sound with per-shot transient | Hold the trigger and it sounds and looks heavy |
| 4 | Dummies with ragdolls; impact sparks per surface; first feel tuning pass in `tuning.json` only | 20 dummies mown down in one burst |
| 5 | **Feel review.** Play for 30 minutes; list fixes; fix the top three | Director says "feels great", or the top fixes are logged |
| 6 | Host/join with two local instances; replicate player movement and firing | Two players fire in the same tunnel |
| 7 | Buffer and M1 kickoff: first henchman spawning from an air vent and a hatch, shooting badly | One henchman wave in the grey-box |
