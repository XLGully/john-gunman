# Open questions

Section 1 is the canon open list (`00-canon.md` §13). Section 2 lists gaps the docs had to fill with assumptions; each needs a yes or a cut from the director. When one is decided, update canon and add a row to `01-decisions-log.md` if it overturns anything.

## 1. Canon open questions

### 1.1 Camera: first-person or third-person?

| Option | For | Against |
|---|---|---|
| First-person | Closest to the Battlefront/Metro references; strongest gun feel; cheapest animation | Heroes' physiques, sunglasses and handshakes are mostly unseen; Witnessed and glow readability rely on others |
| Third-person over-the-shoulder | Sells the triangle silhouettes, cigar, don't-look walk-away and aura glow; easier to read the squad | Hipfire aiming with an offset camera needs care; more animation cost |
| Hybrid (FP gunplay, TP cut-ins for style actions and aura intro) | Best of both for movie moments | Two rigs to maintain; transitions can jar |

**Recommendation:** prototype both on the swappable rig in M0 and decide after the M2 aura test; lean third-person, since the fantasy is watching your hero be cool.
**Unblocks:** animation scope, art budget for hero models, HUD layout details, don't-look detection (camera vs body facing).

### 1.2 Final title

Shortlist: AMMO-RICA (front-runner), RPM, DON'T LOOK BACK, SEVERANCE PACKAGE, HENCHPOCALYPSE, MOE DEMDOWN, BULLET HELL YEAH. No "aura" in the title.
**Recommendation:** AMMO-RICA after a trademark and store search; SEVERANCE PACKAGE as backup (fits the workplace-pun medals).
**Unblocks:** logo, store page, menu art, folder naming.

### 1.3 Art direction

Options and shortlist in `05-art-direction.md`.
**Recommendation:** cel-shaded 3D with an 80s grade, after a 40-enemy readability test of the three shortlisted presets.
**Unblocks:** all final art, HUD font and palette, VFX style, hiring/outsourcing.

### 1.4 Bridge room: finale or mid-run beat?

| Option | For | Against |
|---|---|---|
| Mid-run (current plan, section 2) | Set piece in the middle keeps the run's shape; finale cavern gets the stacked-catwalk payoff | The most memorable room is not the climax |
| Finale | Biggest spectacle at the end; void knockback as a final flourish | Open room risks being too easy for a finale; loses the multi-tier cavern |
| Both: bridge returns at the cavern edge | Callback, spectacle at both points | More level work |

**Recommendation:** keep it mid-run for MVP; revisit after M4 playtests.
**Unblocks:** section 2 and 3 final layout, finale wave design.

### 1.5 Henchman and officer VO library

Direction is Imperial-officer contempt (draft in `08-narrative-and-voice.md`).
**Options:** (a) full barked VO with 3-4 voice actors; (b) captains only voiced, fodder grunts; (c) text bubbles only.
**Recommendation:** (b) for MVP: captains carry the contempt, fodder get grunts and screams; workshop the line set with the director.
**Unblocks:** casting, audio budget, rate-limit rules for barks.

### 1.6 Finale boss design

| Option | Notes |
|---|---|
| The Heavy | Durable through armour plates you strip and weak points, never a hidden health bar; parked post-MVP |
| Lizard leadership | The villain revealed; fits the story |
| Mega dinosaur | Parked entirely; pays off the thesis line |

**Recommendation:** MVP ends on the PA reveal with no boss; post-MVP, a lizard-leadership figure in a Heavy-style plated rig.
**Unblocks:** finale arena layout, post-MVP enemy roadmap.

## 2. Gaps filled with assumptions

| # | Gap | Assumption used in the docs | Alternative |
|---|---|---|---|
| A1 | "Big kill" that opens the one-liner window | Captain kill, prop kill, or 3+ kills in 0.5 s | Any multikill medal |
| A2 | Cigar vs joint | Same action, same `style.cigar` value and repeat counter | Separate keys |
| A3 | Slow-mo in co-op | Global `Engine.time_scale` 0.25 for the 1.5 s intro (squad-wide movie moment) | Presentational slow-mo on the activator only |
| A4 | Charging during aura | None while ACTIVATING/ACTIVE/ENDING | Charge continues (risks chaining) |
| A5 | Overflow "stronger blowout" | Damage scales with fill ratio (up to ×1.5) | Longer duration |
| A6 | Deep Reserves "hits harder" | End shockwave scales with capacity mult | Damage mult bump |
| A7 | Not Today vs full-spend-only | Fires only if the meter is full; consumes the whole meter | Consumes whatever is in the meter (would be a partial spend) |
| A8 | Slow Burn "slower decay" | Proposed `style.decay_mult` 0.5 | Slower combo decay of a different kind |
| A9 | Upgrade picks | Per player; mult cards multiply, add cards add, three unique cards | One squad pick |
| A10 | Witnessed in 2-3 player squads | "All watching" needs 3 watchers; smaller squads cap at ×1.5 | All living teammates counts as "all" |
| A11 | Aura panic vs captains | Henchmen in a living captain's rally radius ignore aura panic | Rally halves panic |
| A12 | Captain "aura" drop | 150 aura pickup, ignored while the collector's aura is active | Combo timer refresh instead |
| A13 | Running penalty on combo | Combo timer ticks at 2× while sprinting away | Lose a multiplier step |
| A14 | Death and respawn | Dead after 30 s bleed-out; respawn at the next lull | Respawn at section start only |
| A15 | Player-count scaling | Fodder × max(0.5, players / 4) | Fixed waves |
| A16 | Prop damage | Linear falloff to 50% at edge; players take 25% | No player damage |
| A17 | Fall safety | Players cannot fall into the void | Players can fall (instant down) |
| A18 | Squad name mapping | John Gunman = Commando (locked), Blastwell = Veteran, Ironside = Operator, Hardcastle = Big Lez | Director assigns |
| A19 | Villain name | "The Administrator" placeholder | Director names him |
| A20 | "Big Lez" nickname | Kept as canon working nickname; flagged because it echoes an existing animated character | Pick an original nickname before anything public |
| A21 | Networking timing | Host/join scaffold starts in M0 | Add co-op at M2 |
| A22 | Never Ran medal | Zero sprint-away time (advancing/revive sprints allowed) | No sprinting at all |
| A23 | Combined Arms in MVP | M60, grenade launcher and explosive props count as three weapons | Wait for more weapons |
| A24 | Blast door B2 hold | 45 s console hold wave | Instant open |
| A25 | Drop-in | Drop-in at section boundaries | Lobby only |

## Prototype rules to confirm (chosen by Engineering for the first playable)

These are placeholder rules in the Godot grey-box, not canon. Confirm or change each one.

1. The player heals to full when a wave is cleared.
2. Explosions don't hurt players.
3. A solo player who goes down gets back up after 3 s.
4. "Not Today" fires only when the aura meter is full.
5. Extra numbers the prototype needed (handshake range, don't-look radius and time, roll duration, wave sizes, medal ladder) live in `godot/data/tuning_ext.json`. A key added to `tuning.json` wins over the same key there. Proposal: fold them into `tuning.json`.
6. Aura slow-mo currently slows the whole game (`Engine.time_scale`), which cannot work in 4-player co-op. `godot/NETWORKING_TODO.md` has the replacement plan.
