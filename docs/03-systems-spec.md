# Systems spec

Named streaks (#53) use the existing `medals.named_streaks` dictionary in tuning_ext.json. Each key is a positive kill count written as a string. An off-cycle name triggers one HUD label without opening a style window or increasing the multiplier. Existing five-kill events keep their timing.

Engineer-ready definitions for every MVP system. Canon (`00-canon.md`) wins; defaults are copied from `godot/data/tuning.json` (version 1) and `upgrades.json`.

Notation:
- Key paths are dotted paths into `tuning.json`, read through the `Tuning` autoload.
- **Default** is the shipped value. **Range** is a sensible tuning range for playtests, not a hard clamp.
- Keys marked *proposed* are not in `tuning.json` yet. Add them (same schema) when the feature is implemented; until then treat the value as a placeholder.
- Upgrade modifiers live per player in `RunState` and are applied on read: `effective = Tuning(base) × product(mult modifiers) + sum(add modifiers)`. Never write upgrades back into `Tuning`.
- All gameplay state (combo, aura, health, waves, damage) is resolved on the host and replicated. Clients predict only their own firing visuals.
- Signals in `code` are on the `Events` autoload; full list in §14.

## 1. M60

| Key | Default | Range | Use |
|---|---|---|---|
| `m60.fire_rate_rpm` | 250 | 150-900 | Base shots per minute, before the wind-up (#79) |
| `m60.ramp_slow_rounds` | 10 | 0-30 | Rounds at the base rate at the start of every burst |
| `m60.ramp_rounds` | 50 | 10-100 | Rounds it then takes to climb to the top rate |
| `m60.ramp_top_mult` | 1.9 | 1-3 | Top rate, times the base |
| `m60.damage` | 5 | 3-34 | Per hitscan round (#79): 6 rounds for a 30 hp henchman, 3 to the head |
| `m60.hipfire_spread_deg` | 2.5 | 1.0-5.0 | Cone half-angle, uniform disc sample |
| `m60.range_m` | 80 | 50-120 | Hitscan max distance |
| `m60.recoil_kick` | 0.02 | 0.0-0.06 | Camera pitch kick per shot (radians), recovers between shots |
| `m60.casing_eject_every` | 1 | 1-4 | Brass casing every N rounds (perf lever) |

States: `IDLE → FIRING` on trigger press (first shot same frame) → `IDLE` on release, which resets the wind-up. Sprint is blocked while shooting (#80). No heat (removed: overheat, redline, vent).

**Belt and reload** (`m60.*`): `belt_rounds` 80 (+ `m60.belt_add`). Empty belt or R starts a `reload_s` 2.6 swap that also holds the combo timer. A marker crosses a bar; R again inside `reload_zone_w` (centre random between `reload_zone_min` and `_max`) multiplies the time left by `reload_good_mult` 0.5, inside `reload_perfect_w` it finishes at once and, if at least `reload_bonus_min_spent` 0.5 of the belt was used, adds `reload_perfect_mult_bonus` 1 to the multiplier (#67); a miss adds `reload_jam_s`. One try per reload. Aura finishes a reload and does not use rounds. Emits `reload_beat`.

Effective fire rate:
```
rpm_eff = m60.fire_rate_rpm
        × lerp(1, ramp_top_mult, clamp((burst_rounds - ramp_slow_rounds) / ramp_rounds, 0, 1))
        × fire_rate_mult                       # Heavy Barrel: ×1.2 per stack
        × (1 + combo_fire_rate_bonus_at_max × clamp((base_mult - 1) / 9, 0, 1))   # Momentum: +0.5 at ×10
        × lerp(1, hold_ramp_max_mult, clamp(hold_time / hold_ramp_s, 0, 1))      # Hair Trigger: up to ×1.4
damage_eff = m60.damage × (aura_active ? aura.damage_mult × sync_damage : 1)
```
*Proposed:* `m60.hold_ramp_s` = 2.0 (range 1-4), time for Hair Trigger to reach full ramp.

Upgrade hooks: `m60.pierce` (Penetrator: passes through 3 additional enemies), `m60.ricochet_chance` (0.3, only on surfaces tagged `metal`; bounce to nearest enemy within *proposed* `m60.ricochet_range_m` = 8), `m60.burn_s` (3.0 s burn; *proposed* `m60.burn_dps` = 15; ignites props), `m60.explosive_every` (8: every 8th round explodes; *proposed* `m60.explosive_tip_radius_m` = 1.5, `m60.explosive_tip_damage` = 40).

Backlog, not built (#74): replace the muzzle flash, bullet visuals and sounds of every gun.

## 1b. Melee

`systems/melee.gd`, one per player, on F or 3 (#66). Keys under `melee.*` in `tuning_ext.json`.

| Key | Default | Use |
|---|---|---|
| `damage` | 60 | Per enemy hit |
| `steroid_damage_at_critical` | 3.0 | Extra share of damage at Critical Mass, rising with mass. On top of `juice.damage_at_critical` and aura |
| `range_m`, `arc_deg`, `max_targets` | 2.8, 110, 3 | Who it reaches |
| `windup_s`, `swing_s`, `cooldown_s` | 0.12, 0.45, 0.7 | Lands, arm back, next swing |
| `knockback_mps`, `launch_mult` | 9, 1.4 | Survivors shoved, bodies thrown |
| `volume_db` | 0 | Sound. Files `hit.*` and `swing.*` in `godot/audio/melee/` replace the placeholders |

No shooting during the swing; a belt swap carries on. `combo.score_melee_bonus` 2.0 multiplies the kill's score. Kill cause is `melee`.

## 2. Combo

One multiplier `xN` (#31). No base/style split.

### Tunables

| Key | Default | Range | Use |
|---|---|---|---|
| `combo.timer_s` | 3.0 | 2.0-5.0 | Chain timer; refreshed by kills and landed style actions |
| `combo.medal_every_kills` | 5 | 3-10 | A medal at every multiple of this streak (unbounded) |
| `combo.medal_mult_step` | 1 | 0.5-2 | Multiplier added per medal |
| `combo.max_mult` | 20 | 10-50 | Multiplier cap |
| `combo.score_henchman` | 10 | 5-20 | Score per henchman kill |
| `combo.score_captain` | 50 | 25-100 | Score per captain kill |
| `combo.score_prop_kill_bonus` | 2.0 | 1.0-3.0 | Score multiplier when the kill came from an explosive prop |

Slow Burn adds `combo.timer_add` = +1.0 s and `style.window_add` = +1.0 s.

### Formulas

```
on kill: streak += 1; timer = timer_s + timer_add (skipped while FROZEN, aura active)
         if streak % medal_every_kills == 0: medal + open the medal window
mult  = min(1 + floor(streak / medal_every_kills) × medal_mult_step + style_bonus, max_mult)
score = base (henchman 10 / captain 50, × prop bonus) × mult   → aura add_charge(score)
on timer lapse or downed: streak = 0, style_bonus = 0 (x1)
```
The kill that earns a medal already scores at the new multiplier (kill 5 scores ×2). Henchman score = 10 × (1 + floor(streak/5)) plus style bonuses.

## 3. Style actions

### Tunables

| Key | Default | Range | Use |
|---|---|---|---|
| `style.mult_bonus` | 1 | 1-3 | Added to the multiplier per action landed in a window |
| `style.window_s` | 2.5 | 1.5-4.0 | Timing-window length (prompt + shrinking bar) |
| `style.animation_s` | 1.2 | 0.8-2.0 | Exposure animation length (not firing) |

Upgrade modifiers: `style.mult_bonus_add` (Showman +1), `style.window_add` (Slow Burn +1 s).

### Timing windows

```
medal window: opens on every medal; any action (1 one-liner, 2 cigar, H handshake, auto don't-look)
              landing inside it adds mult_bonus and closes the window (one per window)
outside a window: the action plays (line, cigar glow, handshake) but adds nothing
a landed action refreshes the combo timer
```
No repeat falloff, no decay. Emits `style_action(p, action, gain, in_window)` and `style_window_opened(p, kind, seconds)`.

### Per-action rules

| Action | Trigger condition | Exposure | *Proposed* keys |
|---|---|---|---|
| Cigar / joint | Hold interact 0.3 s when not firing; plays light-up | 1.2 s, cannot fire | none |
| Handshake | Two players within range both press handshake within a pairing window | Both locked 1.2 s; slow-mo on both; shockwave on completion | `style.handshake_range_m` = 2.0, `style.handshake_pair_window_s` = 1.0, `style.handshake_shockwave_radius_m` = 4.0, `style.handshake_shockwave_damage` = 50 |
| Don't look | An explosion within range goes off behind the player (outside the view cone) and the player keeps walking away without turning the camera toward it for the hold time | None beyond commitment; slow-mo stinger | `style.dont_look_range_m` = 8.0, `style.dont_look_hold_s` = 1.5, `style.dont_look_view_cone_deg` = 120 |

The cigar is lit cosmetically off the muzzle. There is no barrel temperature.

## 4. Aura charge

### Tunables

| Key | Default | Range | Use |
|---|---|---|---|
| `aura.capacity` | 1500 | 800-3000 | Meter size; READY at 100% |
| `aura.charge_scale` | 0.8 | 0.25-1.0 | Global charge rate. 1500 / 0.8 = 1875 score: ~40 kills of one unbroken 10 × (1 + floor(streak/5)) chain |
| `aura.target_activations_per_run` | 4 | 4-5 | Balancing target per player per run (telemetry and QA, not runtime; smoke test simulates it) |
| `aura.sustain_time_scale` | 0.7 | 0.5-1.0 | Lighter slow-mo held for the whole aura after the intro (tuning_ext) |
| `aura.compensate_owner_time` | true | bool | Aura owner moves at 1/time_scale so the hero keeps normal feel (tuning_ext) |

Upgrade modifiers: `aura.charge_scale_mult` (Fast Charge ×1.25), `aura.capacity_mult` (Deep Reserves ×1.4), `aura.overfill` (Overflow: max fill 1.5).

### Formula

```
capacity_eff = aura.capacity × capacity_mult
max_fill     = capacity_eff × overfill            # overfill = 1.0 without Overflow
on kill (state CHARGING or READY):
    gain = score × total_mult × aura.charge_scale × charge_scale_mult
    meter = min(meter + gain, max_fill)
    if meter >= capacity_eff and state == CHARGING: state = READY; emit aura_ready
```
No charge while ACTIVATING, ACTIVE or ENDING (the meter is spent; prevents back-to-back chaining). No banking: gain goes straight into the meter. The HUD may animate the fill continuously ("streams") but the value is authoritative per kill.

Kills to fill at defaults (no style, from an empty combo): about 40.

### Running and cowering drains

| Key | Default | Range | Use |
|---|---|---|---|
| `movement.walk_speed` | 4.2 | 3.5-5.0 | m/s |
| `movement.sprint_speed` | 6.5 | 5.5-8.0 | m/s |
| `movement.sprint_away_aura_drain_per_s` | 40 | 20-80 | Aura drained per second while sprinting away |
| `movement.cower_grace_s` | 4.0 | 2-8 | Time out of the fight before cower drain |
| `movement.cower_aura_drain_per_s` | 5 | 2-15 | Aura drained per second while cowering |
| `movement.roll_distance_m` | 3.0 | 2-4 | Combat roll, costs nothing |
| `movement.roll_cooldown_s` | 1.2 | 0.6-2.0 | |

```
combat = any enemy alive within proposed movement.threat_range_m = 30
SPRINT_AWAY when: combat and sprinting and
    dot(move_dir, dir_to_nearest_enemy) < proposed movement.away_dot = -0.3
    and NOT moving toward a downed teammate (dot(move_dir, dir_to_downed) > 0.5)
  → meter -= sprint_away_aura_drain_per_s × delta   (may drop READY back to CHARGING)
  → combo timer ticks at proposed movement.sprint_away_timer_rate = 2.0× speed
Advancing (dot >= -0.3) and revive runs: no penalty. Rolling: no penalty.
COWERING when: combat and the player has not fired and no enemy has line of sight to them for > cower_grace_s
  → meter -= cower_aura_drain_per_s × delta
Neither drain applies during aura ACTIVATING/ACTIVE/ENDING or outside combat (lulls).
```
Signals: `running_penalty_changed(p, active)`, `cowering_changed(p, active)`.

## 5. Aura activation

### Tunables

| Key | Default | Range | Use |
|---|---|---|---|
| `aura.base_duration_s` | 5.0 | 3-15 | Starting duration |
| `aura.per_kill_extend_s` | 0.3 | 0.1-0.6 | Built-in extension per kill (not an upgrade) |
| `aura.duration_cap_s` | 25.0 | 15-40 | Max total active time |
| `aura.slowmo_intro_s` | 1.5 | 0.8-2.5 | Intro length, real seconds |
| `aura.slowmo_time_scale` | 0.25 | 0.1-0.5 | Time scale during intro |
| `aura.damage_mult` | 2.0 | 1.5-3.0 | Outgoing damage while active |
| `aura.explosion_scale` | 1.5 | 1.2-2.0 | Radius scale of explosions this player causes |
| `aura.sync_window_s` | 1.0 | 0.5-2.0 | Window for synchronized activation |
| `aura.sync_duration_mult` | 1.25 | 1.1-1.5 | Duration and cap scale for a synced group |
| `aura.sync_damage_mult` | 1.25 | 1.1-1.5 | Extra damage scale for a synced group |

Upgrade modifiers: Director's Cut `aura.per_kill_extend_add` +0.2, `aura.duration_cap_add` +8.0.

### State machine (per player)

```
CHARGING ──meter >= capacity_eff──► READY ──press aura──► ACTIVATING ──intro done──► ACTIVE ──remaining = 0──► ENDING ──► CHARGING (meter = 0)
   ▲                                  │                                                  │
   └──── sprint-away drain below cap ─┘                                    downed ───────┘ (skip to ENDING)
```
- Press is accepted only in READY (full meter). No partial spend, no pause, no cancel.
- **ACTIVATING**: lasts `slowmo_intro_s` real seconds. Host sets `Engine.time_scale = slowmo_time_scale` for everyone (it is a squad-wide movie moment); sunglasses slide on, low hero camera on the activator, guitar enters. Activator is invulnerable during the intro (assumption). Emit `aura_activated(p, sync_group_id)`.
- **ACTIVE**:
```
strength   = meter_at_activation / capacity_eff          # 1.0, up to 1.5 with Overflow
sync       = in a sync group of 2+ ? 1 : 0
duration   = base_duration_s × (sync ? sync_duration_mult : 1)
cap        = (duration_cap_s + duration_cap_add) × (sync ? sync_duration_mult : 1)
extend     = per_kill_extend_s + per_kill_extend_add
remaining  = duration
on kill by p: remaining = min(remaining + extend, cap - elapsed); emit aura_extended(p, remaining)
each frame: remaining -= delta; elapsed += delta
```
  Effects while ACTIVE: combo FROZEN; outgoing damage × `damage_mult` × strength × (sync ? `sync_damage_mult` : 1); explosions caused by p × `explosion_scale` radius; henchmen panic (§6); power weapons have unlimited ammo.
- **ENDING**: shockwave at the player (*proposed* `aura.end_shockwave_radius_m` = 8.0, `aura.end_shockwave_damage` = 200, both × `capacity_mult` so Deep Reserves "hits harder") and a hard musical sting. Combo leaves FROZEN with a full timer. Emit `aura_ended(p, kills_during, total_time)`.
- **Downed while ACTIVE**: aura ends immediately (shockwave still fires), then the down resolves.

At defaults a full 25 s cap needs (25 - 10) / 0.3 = 50 kills during aura; Director's Cut makes it (33 - 10) / 0.5 = 46 kills.

### Sync rule

When player A enters ACTIVATING, the host opens a sync group for `sync_window_s` (1.0 s, real time). Any other READY player who presses inside the window joins: they share A's intro (no second slow-mo), and every member's duration and cap use `sync_duration_mult` and damage uses `sync_damage_mult`. A player activating after the window closes starts their own aura (and own group). Emit `aura_sync_formed(group_id, players)` when the second member joins.

## 6. Henchman AI

| Key | Default | Range | Use |
|---|---|---|---|
| `henchman.health` | 30 | 20-34 | Must stay ≤ `m60.damage` |
| `henchman.speed` | 3.0 | 2.0-4.0 | m/s |
| `henchman.accuracy` | 0.15 | 0.05-0.3 | Hit probability per shot at mid range |
| `henchman.damage` | 4 | 2-8 | Per hit on a player |
| `henchman.fire_interval_s` | 0.9 | 0.6-1.5 | Seconds between shots |
| `henchman.shake_dance_s` | 0.35 | 0.2-0.6 | Shake time after the last hit |
| `henchman.ragdoll_impulse` | 9.0 | 5-15 | Ragdoll launch impulse |
| `henchman.corpse_lifetime_s` | 6.0 | 3-15 | Corpse persistence (perf lever) |

Knockback Rounds: `henchman.ragdoll_impulse_mult` ×1.8.

```
SPAWN_ENTRY ──entry anim done──► ADVANCE ──LOS + in range──► ENGAGE
     (air vent drop, rappel, ladder, hatch, door, locker, crate, corner)
ADVANCE/ENGAGE ──aura panic──► PANIC ──panic ends──► ADVANCE
ADVANCE/ENGAGE ──rally captain dies──► FALTER ──► ADVANCE
any live state ──health <= 0──► DYING ──► RAGDOLL ──settled──► CORPSE ──lifetime──► despawn
```
- **ADVANCE**: navmesh toward the nearest player, prefers cover nodes when within 15 m.
- **ENGAGE**: stop, shoot every `fire_interval_s`; each shot hits with probability `accuracy` (lower when the target is rolling). Bad aim is deliberate: misses kick up sparks near players to sell danger.
- **PANIC**: entered when an aura-active player within *proposed* `henchman.panic_radius_m` = 20 has line of sight. Scatter away, fire wildly upward (no damage), arms flailing. Lasts *proposed* `henchman.panic_s` = 3.0, refreshed while the condition holds. Henchmen inside a living captain's rally radius ignore aura panic.
- **FALTER**: when their rally captain dies: stop firing for *proposed* `henchman.falter_s` = 2.0, look around, then resume (now panic-eligible).
- **DYING (death style select)**, in priority order:
  1. Killed by explosion → ragdoll launch with blast impulse.
  2. Near a railing or ledge (within 1.5 m) and hit from the far side → over the railing (long fading scream if into the void).
  3. Within 1.0 m of a console prop → slow reproachful slump; console sparks.
  4. Was moving at > 2.5 m/s → trip-and-flip (*proposed* chance 0.3).
  5. Otherwise → **shake-and-dance**.
- **Shake-and-dance**: plays for `shake_dance_s` after the last hit; each further hit restarts the clock (sustained fire keeps them juddering; *proposed* hard cap `henchman.shake_dance_max_s` = 2.5). The body still catches rounds (no pierce unless Penetrator). No extra score. Then → RAGDOLL.
- **RAGDOLL**: impulse = `ragdoll_impulse` × `ragdoll_impulse_mult` along the last hit direction (+ small upward component). Helmet pop (*proposed* chance 0.4), weapon clatter. Scream from the library (§audio).
- **Movie deaths** (`ragdoll.*` in `tuning_ext.json`, picked in `Henchman._pick_death_style`): LEDGE_FLIP within `ledge_reach_m` of a `ledge_drop_m` drop; RUN_FALL when charging the shooter; BLAST somersault; SPIN; BACKFLIP; RIDDLED (`riddled_chance`, bullet kills on the ground, at most `riddled_max_active` at once, no collision while it plays); YEET (`yeet_chance`, screams). Dying gunfire is harmless.
- **Bullets** (`enemies/enemy_fire.gd`, `enemy_fire.*` in `tuning_ext.json`): rounds fly at `speed_mps`, are swept every physics tick and hurt whichever player they reach. Aimed shots lead a moving target. Sound: `gun_voices` shared voices, one shot per `gun_gap_s`, ceiling `gun_max_db` (keep at least 6 dB under the M60).
- **Headshots**: damage x `headshot.damage_mult` (boss `headshot.boss_damage_mult`), kill score x `combo.score_headshot_bonus`. The hit zone is a sphere of `headshot.radius_m` on the animated head bone.
- **CORPSE**: physics sleeps; despawn after `corpse_lifetime_s`, oldest first if over *proposed* `henchman.max_corpses` = 60.

Emits: `enemy_spawned(enemy, spawn_type)`, `enemy_state_changed(enemy, state)`, `enemy_died(enemy, killer, cause, death_style)`.

## 7. Captain AI

| Key | Default | Range | Use |
|---|---|---|---|
| `captain.health` | 300 | 200-400 | About 0.9 s of M60 fire |
| `captain.speed` | 2.6 | 2.0-3.5 | m/s |
| `captain.accuracy` | 0.5 | 0.3-0.7 | |
| `captain.damage` | 12 | 8-20 | |
| `captain.fire_interval_s` | 0.6 | 0.4-1.0 | |
| `captain.rally_radius_m` | 8.0 | 5-12 | Rally aura on henchmen |
| `captain.drop_power_weapon_chance` | 0.5 | 0.2-0.8 | Else drops an aura pickup |

```
SPAWN_ENTRY → COMMAND (point, shout, hold position near cover) ⇄ ENGAGE (aimed fire)
any → DYING → RAGDOLL → CORPSE (drop spawns on DYING)
```
- Never panics; during aura keeps firing (resists panic).
- **Rally**: henchmen within `rally_radius_m` are tagged `rallied` (ignore aura panic). On captain death all rallied henchmen enter FALTER. Killing the captain is the priority play during an aura.
- **Drop**: roll `drop_power_weapon_chance` → drum grenade launcher pickup; else aura pickup of *proposed* `captain.aura_drop_amount` = 150 (added to the collector's meter under the §4 rules; ignored while that player's aura is active).
- Readability: olive tunic and red-band peaked cap with a pistol (black-uniform henchmen around him), HUD captain marker (see `07-ui-hud.md`).
- Emits `captain_spawned`, `captain_died(captain, killer)`, `pickup_spawned(type, pos)`.

### 7b. Finale boss: the General (decisions log #34)

The Collider's last wave cleared → WaveDirector phase `BOSS` spawns `GeneralBoss` at the level's `boss_spawn`. Set piece (invulnerable): intro gloat, collider beam from `boss_beam_origin` into his chest (glow), jacket rip (medals and buttons fly), roar, then the fight; the run completes when he dies (`defeated` → finale reveal). Fight: walks at the nearest player, slams inside `slam_range_m` (wind-up, radius damage), charges players beyond `charge_min_m`. Hits flash him, never knock him back; on-screen health bar. Keys in `tuning_ext.json` (proposed for the contract):

| Key | Value | Notes |
|---|---|---|
| `boss.health` | 5000 | ~15 s of solo M60 fire |
| `boss.speed` | 3.2 | m/s walk |
| `boss.intro_s` / `beam_s` / `rip_s` / `roar_s` | 3.0 / 2.5 / 1.0 / 1.8 | set piece beats |
| `boss.slam_range_m` / `slam_radius_m` / `slam_damage` | 3.2 / 4.5 / 45 | |
| `boss.windup_s` / `recover_s` / `slam_cooldown_s` | 0.8 / 0.9 / 1.2 | |
| `boss.charge_min_m` / `charge_every_s` / `charge_s` / `charge_speed` / `charge_damage` | 10 / 5 / 1.2 / 10 / 35 | |
| `boss.medal_lifetime_s` / `corpse_lifetime_s` / `death_launch_mps` | 8 / 12 / 8 | presentation |

## 8. Wave director

| Key | Default | Range | Use |
|---|---|---|---|
| `waves.lull_s` | 6.0 | 4-15 | Minimum quiet time after a wave clears |
| `waves.max_alive` | 40 | 25-60 | Simultaneous live enemies cap (perf and readability) |
| `waves.spawn_interval_s` | 0.35 | 0.2-0.6 | Global time between spawns while the queue has entries |

Waves are authored resources per area (`WaveDef`: trigger, spawn groups with spawn point ids, composition, intensity 1-5). Area flow:

```
DORMANT ──advance trigger──► TELEGRAPH ──telegraph done──► ACTIVE ──queue empty──► MOP_UP ──alive = 0──► LULL ──lull_s elapsed + next trigger armed──► (next wave DORMANT)
```
- **Triggers**: `clear_plus_advance` (default: previous wave cleared, lull elapsed, any player enters the advance volume) and `position` (scripted ambush: fires when a player enters a volume, can interrupt a lull).
- **TELEGRAPH**: klaxon, PA taunt, lights change, *proposed* `waves.telegraph_s` = 2.0. Emit `wave_telegraphed(wave_id)`.
- **ACTIVE**: every `spawn_interval_s` pop the next queue entry if `alive < max_alive`; round-robin across the group's spawn points; each spawn plays its entry. Groups can be delayed (`delay_s`) for escalation beats.
- **Player-count scaling** (assumption): fodder count × max(0.5, players / 4); captains not scaled below 1.
- **LULL**: no spawns. Music drops to the lull layer. PA one-liner from the villain. Emit `lull_started(area_id)`, `lull_ended(area_id)`.
- Section complete when its last area's final wave clears → `section_completed(section_id)` → upgrade pick (§11) → next section loads.

Intensity 1-5 is authored per wave and drives the music layer and smoke build-up (`wave_intensity_changed(level)`).

## 9. Explosive props

| Key | Default | Range | Use |
|---|---|---|---|
| `props.health` | 40 | 20-80 | Two M60 rounds |
| `props.explosive_radius_m` | 4.0 | 3-6 | Blast radius |
| `props.explosive_damage` | 200 | 120-300 | Damage at centre |
| `props.chain_delay_s` | 0.15 | 0.05-0.3 | Delay before a neighbour in radius detonates |

```
INTACT ──damage──► DAMAGED (sparks/hiss at < 50%) ──health <= 0──► DETONATING ──► DEBRIS
```
- Damage falloff (assumption): linear from 100% at centre to 50% at the edge.
- Radius × `aura.explosion_scale` if the instigator is aura-active.
- Chain: each prop within radius takes lethal damage after `chain_delay_s`; the instigator of the first prop is credited for every kill in the chain (score × `score_prop_kill_bonus`).
- Incendiary Belt hits ignite props (lethal after the burn).
- Players take *proposed* `props.player_damage_mult` = 0.25 of explosion damage (no PvP, but standing on a barrel should still hurt).
- Emits `prop_exploded(prop, instigator, chain_depth)`; the don't-look checker listens.

### Level kit hazards, doors and science props (`tuning_ext.json`)

| Key | Value | Meaning |
|---|---|---|
| `traps.damage` / `knockback_mps` / `retrigger_s` | 35 / 12 / 0.6 | Lasers and blades hit anyone not knee sliding, and throw them back |
| `breach_door.health` / `blast_radius_m` / `blast_damage` | 900 / 5 / 200 | Shoot-down door: locked until its fight is cleared; the blast goes off behind it |
| `science_props.{liquid,gas,cryo,element}` | see file | Shootable tanks with their own health, radius and damage; chain like barrels. Cryo also freezes henchmen (`freeze_radius_m`, `freeze_s`) |
| `spinner.arm_hit_m` / `arm_knockback_mps` | 0.55 / 8 | Sweeping arms on spinning decks (damage from `traps.damage`) |
| `henchman.ledge_spread_m` | 6 | How far along his ledge a ledge-door goon picks his spot |
| `spawn_doors.*` | see file | Enemy doors: open time, walk-out speed and distance, how far fit() looks for a wall on older levels |

## 10. Drum grenade launcher (MVP power weapon)

| Key | Default | Range | Use |
|---|---|---|---|
| `grenade_launcher.drum` | 6 | 4-8 | Rounds per drum |
| `grenade_launcher.reloads` | 4 | 2-6 | Spare drums (30 grenades total) |
| `grenade_launcher.blast_radius_m` | 3.5 | 2.5-5 | Blast radius |
| `grenade_launcher.damage` | 150 | 100-250 | Centre damage |
| `grenade_launcher.bounce_fuse_s` | 1.2 | 0.8-2.0 | Fuse in bounce mode |

```
HOLSTERED ⇄ READY ──fire──► FIRING (cycle) ──drum empty──► RELOADING ──► READY
READY ──toggle──► mode = bounce | impact
drum empty and reloads = 0 ──► EMPTY ──► auto-drop, swap back to M60
```
- *Proposed*: `grenade_launcher.fire_interval_s` = 0.45, `grenade_launcher.reload_s` = 2.0, `grenade_launcher.projectile_speed` = 25.
- Bounce: physics grenade, detonates after `bounce_fuse_s`. Impact: detonates on first contact.
- During the holder's aura: ammo not consumed; radius × `explosion_scale`; damage × aura damage.
- Separate slot; pick up from weapon lockers or captain drops; one power weapon held at a time (picking up another drops the current one).
- Emits `power_weapon_picked(p, id)`, `power_weapon_dropped(p, id)`, `grenade_fired(p, mode)`.

## 11. Upgrade draw

Data: `upgrades.json`, `pick_count` = 3, 29 cards (pools `weapon`, `aura`, `stunt`, `body`, `combo`).

- When: after sections 1 and 2 (`section_completed`). Each player gets their own offer and pick (assumption: aura and combo are personal, so upgrades are too). Timer *proposed* `upgrades.pick_time_s` = 20; on timeout, auto-pick the first card.
- Draw: 3 distinct cards uniformly at random from the combined pool, excluding the player's owned **unique** cards.
- Stacking rules:

| Card | Effect key | Stacking |
|---|---|---|
| Heavy Barrel | `m60.fire_rate_mult` 1.2 | Multiplicative |
| Momentum | `m60.combo_fire_rate_bonus_at_max` 0.5 | Additive |
| Penetrator Rounds | `m60.pierce` 3 | Additive |
| Ricochet Rounds | `m60.ricochet_chance` 0.3 | Additive, cap 0.9 |
| Incendiary Belt | `m60.burn_s` 3.0 | Additive |
| Explosive Tips | `m60.explosive_every` 8 | Unique |
| Knockback Rounds | `henchman.ragdoll_impulse_mult` 1.8 | Multiplicative |
| Hair Trigger | `m60.hold_ramp_max_mult` 1.4 | Multiplicative |
| Fast Charge | `aura.charge_scale_mult` 1.25 | Multiplicative |
| Deep Reserves | `aura.capacity_mult` 1.4 | Multiplicative |
| Showman | `style.mult_bonus_add` 1 | Additive |
| Director's Cut | `aura.per_kill_extend_add` 0.2, `aura.duration_cap_add` 8.0 | Additive |
| Overflow | `aura.overfill` 1.5 | Unique |
| Slow Burn | `combo.timer_add` 1.0, `style.window_add` 1.0 | Additive |
| Not Today | `aura.refuse_down_per_section` 1 | Additive (charges per section) |

- **Not Today**: when the player would be downed, has a charge left this section, and is READY (full meter), the whole meter is consumed (consistent with full-spend-only), health is set to *proposed* 50%, and a shockwave clears enemies within *proposed* `aura.not_today_radius_m` = 6. If the meter is not full, the down happens normally. Emit `not_today_triggered(p)`.
- Emits `upgrade_offered(p, card_ids)`, `upgrade_picked(p, card_id)`.

### Ranked augments (decisions log #35)

Each can be taken 3 times; effects apply once per rank.

| Card | Text | Effect per rank |
|---|---|---|
| Heavy Barrel | +20% fire rate, but you move 6% slower. Per rank. | `m60.fire_rate_mult` 1.2, `movement.speed_mult` 0.94 |
| Ricochet Rounds | +30% chance per rank that hits on metal bounce to a nearby enemy. | `m60.ricochet_chance_add` 0.3 |
| Hair Trigger | Fire rate climbs up to 25% more per rank the longer you hold. Resets on release. | `m60.hold_ramp_max_mult` 1.25 |
| Director's Cut | Per rank: kills extend aura by an extra 0.2 s and the cap rises 8 s. | `aura.per_kill_extend_add` 0.2, `aura.duration_cap_add` 8.0 |
| Iron Grip | Hang on to ropes 1.5 s longer. Rank 3: never let go. | `traversal.swing_hold_add` 1.5, `traversal.swing_hold_infinite` 1 |
| Kneepads | Knee slides last 0.4 s longer (up to rank 3). | `traversal.slide_s_add` 0.4 |
| Tight Grouping | Hip-fire spread 25% tighter, recoil 15% stronger. Per rank. | `m60.spread_mult` 0.75, `m60.recoil_mult` 1.15 |
| Extended Mag | 70 more rounds on every belt, per rank. Rank 3: 300-round belts. | `m60.belt_add` 70 (+10 at rank 3) |
| Headliner | Your combo starts 1 multiplier higher. Per rank. | `combo.base_mult_add` 1 |
| Slide Show | Knee slide kills score +1 more multiplier. Per rank. | `traversal.slide_mult_bonus_add` 1 |
| Rail Baron | Rail grind kills score +1 more multiplier. Per rank. | `traversal.grind_mult_bonus_add` 1 |
| High Flyer | Rope swing kills score +1 more multiplier. Per rank. | `traversal.swing_mult_bonus_add` 1 |
| Second Wind | Stamina: sprint 10% faster, and running away costs 30% less aura. Per rank. | `movement.sprint_mult` 1.1, `movement.sprint_away_drain_mult` 0.7 |
| Thick Skin | Take 15% less damage. Per rank. | `player.damage_taken_mult` 0.85 |
| Extra Strength | Mass builds 30% faster, and every body stage adds 5% damage. Per rank. | `juice.gain_mult` 1.3, `juice.damage_per_stage_add` 0.05 |
| Main Character | Pure Aura hits 25% harder. Per rank. | `aura.damage_bonus_mult` 1.25 |
| Personal Space | Pure Aura pulses, knocking nearby enemies back. Wider and stronger per rank. | `aura.pulse_rank_add` 1 |
| Untouchable | Take a third less damage during Pure Aura. Rank 3: immune. | `aura.resist_add` 0.33, `aura.immune` 1 |

**Steroid mass** (`systems/juice.gd`): 1 to 100, 100 = Critical Mass. `juice.per_kill` 0.25, `per_captain` 1.5, `per_medal` 0.3, `per_flow_link` 0.5, `per_crate` 8 (green crate, once per player), `down_loss` 10, `damage_at_critical` 0.25 (scales with mass), `body_growth` 0.25. Body builds change at 25, 50, 75, 100.

**Flow** (`systems/traversal.gd`): a stunt started within `traversal.flow_window_s` 2.5 of the last adds a link. Link n adds min((n-1) × `flow_mult_step`, `flow_mult_max` 3) to the multiplier, refills the combo timer, charges `flow_aura` × (n-1) and adds mass. Each rail or rope counts once per chain; slide into slide does not count. Reach grows × `flow_reach_mult` 1.6 during a chain. The combo timer waits on rails and ropes.

**Falls** (`systems/landing.gd`, `movement.*`): landing faster than `fall_safe_mps` 14 costs a share of full health, linear up to 100% at `fall_lethal_mps` 30. Slide pressed within `fall_slide_window_s` 0.25 before touchdown or `fall_slide_grace_s` 0.1 after cancels it and slides. A press within `fall_mash_lock_s` 0.5 of the last one is ignored. Damage goes through `Player.take_damage`, so cards and aura apply. Emits `landed(player, impact_mps, share, clean)`.

Tunables: `aura.pulse_interval_s` 2.5, `aura.pulse_radius_m` 6 (+`aura.pulse_radius_per_rank_m` 2), `aura.pulse_shove_mps` 10.

## 12. Downed and revive

| Key | Default | Range | Use |
|---|---|---|---|
| `player.health` | 100 | 80-200 | |
| `player.revive_time_s` | 3.0 | 2-5 | Hold-to-revive time |
| `player.downed_bleedout_s` | 30.0 | 15-45 | Time until dead |

```
ALIVE ──health <= 0 (Not Today check first)──► DOWNED ──teammate holds revive revive_time_s──► ALIVE (health = proposed 50%)
DOWNED ──bleedout elapsed──► DEAD ──next LULL begins──► respawn beside a living teammate (assumption)
all players DOWNED or DEAD ──► RUN_FAILED
```
- On DOWNED: combo resets (`combo_reset(p, "downed")`); aura meter is kept (no banking, nothing lost but the multiplier); active aura ends.
- Downed players crawl slowly (*proposed* 1.0 m/s) and cannot fire.
- Reviver must stay within *proposed* `player.revive_range_m` = 2.0; reviver cannot fire during the hold; interruption resets progress.
- Backlog for co-op, not built (#69): the revive plays as an animation on both heroes, a mid-air clasped-forearm handshake that hauls the downed one up, in the spirit of the one in Predator. Our own choreography, timed to `player.revive_time_s`. The scoring handshake (§3) is separate.
- Lost It All medal if the combo was 100+ when downed; villain gloats on PA.
- Emits `player_downed(p, combo_count)`, `revive_started(reviver, p)`, `revive_cancelled(reviver, p)`, `player_revived(p, reviver)`, `player_died(p)`, `run_failed()`.

## 13. Medals

Streak medals at every `combo.medal_every_kills` (5, 10, 15 ... unbounded), each +`combo.medal_mult_step` and a timing window (§2, §3). Optional names in `medals.named_streaks` (10 Warm-Up, 25 Brrrrrt, 50 Workplace Incident, 100 Mass Layoff, 250 Hiring Freeze, 500 Hostile Takeover are older drafts). The highest is always Last Action Hero, now at 150 (#68). ≥ `medals.splash_threshold` (100) pops larger. Lost It All: downed on a 100+ streak.

## 14. Events signal bus

All on `Events` (autoload). Typed arguments; `p` = player peer id (int).

| Signal | Args |
|---|---|
| `headshot` | player, enemy, killed |
| `shot_fired` | p: int, weapon_id: StringName |
| `kill_registered` | p: int, victim: Node, cause: StringName |
| `combo_changed` | p: int, streak: int, mult: float |
| `combo_timer_refreshed` | p: int, timer: float |
| `combo_reset` | p: int, reason: StringName ("lapse", "downed") |
| `style_window_opened` | p: int, kind: StringName ("medal", "quip"), seconds: float |
| `style_action` | p: int, action: StringName, gain: float, in_window: bool |
| `aura_charged` | p: int, meter: float, capacity: float |
| `aura_ready` | p: int |
| `aura_activated` | p: int, sync_group_id: int |
| `aura_sync_formed` | group_id: int, players: Array[int] |
| `aura_extended` | p: int, remaining: float |
| `aura_ended` | p: int, kills_during: int, total_time: float |
| `running_penalty_changed` | p: int, active: bool |
| `cowering_changed` | p: int, active: bool |
| `medal_awarded` | p: int, medal_id: StringName, splash: bool |
| `enemy_spawned` | enemy: Node, spawn_type: StringName |
| `enemy_state_changed` | enemy: Node, state: StringName |
| `enemy_died` | enemy: Node, killer: int, cause: StringName, death_style: StringName |
| `captain_spawned` / `captain_died` | captain: Node (, killer: int) |
| `pickup_spawned` / `pickup_collected` | type: StringName, pos: Vector3 (, p: int) |
| `prop_exploded` | prop: Node, instigator: int, chain_depth: int |
| `power_weapon_picked` / `power_weapon_dropped` | p: int, weapon_id: StringName |
| `grenade_fired` | p: int, mode: StringName |
| `wave_telegraphed` / `wave_started` / `wave_cleared` | wave_id: StringName |
| `wave_intensity_changed` | level: int |
| `lull_started` / `lull_ended` | area_id: StringName |
| `section_completed` | section_id: int |
| `upgrade_offered` | p: int, card_ids: Array[StringName] |
| `upgrade_picked` | p: int, card_id: StringName |
| `player_downed` | p: int, combo_count: int |
| `revive_started` / `revive_cancelled` | reviver: int, p: int |
| `player_revived` | p: int, reviver: int |
| `player_died` | p: int |
| `not_today_triggered` | p: int |
| `run_failed` / `run_completed` | (none) |
| `settings_changed` | seat: int (local seat 0-3, -1 = whole PC), key: String |
| `augment_container_opened` | p: Player |
| `steroid_crate_taken` | p: Player, mass: float |
| `pa_line_requested` | line_id: StringName |
| `one_liner_said` | player, line (aura start and end only) |
| `flow_chained` | player, links, names, gain |
| `reload_beat` | player, beat ("start", "good", "perfect", "jam", "done") |
| `signage_seen` | p: int, level: int |

## 15. Assumptions in this spec

Every *proposed* key above, plus: one-liner "big kill" definition; cigar and joint sharing one key; squad-wide slow-mo; activator invulnerable during intro; no charging during aura; Overflow strength scaling and Deep Reserves end-shockwave scaling; Not Today requiring a full meter; per-player upgrade picks and stacking categories; aura panic radius and rally immunity; player-count scaling; respawn at the next lull; prop falloff and player damage. Each is listed in `10-open-questions.md` §2 for the director to confirm or cut.
