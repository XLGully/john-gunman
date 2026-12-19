# Networking plan (4-player co-op) - not implemented yet

The prototype is single-player, but it is structured so co-op can be added without
rewriting gameplay code. This is the plan.

## What is already co-op-shaped

- **No global player.** Everything finds players through the `"players"` group
  (henchman targeting, panic, explosions, handshake partners,
  synchronized aura, checkpoints). Only `Player.is_local` reads input, owns the
  current camera and drives the HUD.
- **One spawn seam:** `main.gd::spawn_player(peer_id, pos, is_local)`. `Player.peer_id`
  is already there.
- **Per-player economy:** `Combo`, `Aura` and `StyleActions` are child nodes of each
  `Player`. Every `Events` signal that concerns a player carries that player as its
  first argument; the HUD filters on its bound player.
- **Kill credit** travels in `Events.enemy_killed(enemy, killer, is_captain, cause)`;
  each Player scores only kills where `killer == self`.
- **Handshake** already boosts both players (`StyleActions.receive_handshake`).
- **Synchronized aura** already checks other players' activation times
  (`Aura._check_sync`, `aura.sync_window_s`).

## Plan

1. **Transport:** `ENetMultiplayerPeer`, host-as-server (listen server). Steam later via
   a GodotSteam peer if needed.
2. **Authority:** the server is authoritative for enemies, waves, props, pickups, doors
   and upgrades. Clients are authoritative only for their own input/aim (the server
   validates fire rate).
3. **Spawning:**
   - `MultiplayerSpawner` under `Players` (spawn function calls `spawn_player`), and one
     under `Enemies` (spawns `Henchman` with `{captain: bool, position}`).
   - Enemy bullets (`EnemyFire`): the host flies them and applies damage; clients get
     `enemy_shot(from, dir)` and fly a harmless copy (damage 0) for looks and sound.
   - Corpses, tracers, casings and explosion VFX are **not** replicated as nodes;
     the server sends RPCs (`enemy_died(id, launch_velocity)`, `explosion(pos, radius)`)
     and every peer simulates the cosmetic result locally.
4. **Synchronization:**
   - `MultiplayerSynchronizer` on Player: position, yaw/pitch, velocity, current_weapon,
     downed, health, aura state/meter (for the diegetic glow).
   - `MultiplayerSynchronizer` on Henchman: position, rotation, mode. AI runs on the
     server only (`if not multiplayer.is_server(): return` in `_physics_process`).
5. **Shooting:** client sends `fire_state(held, aim_origin, aim_dir)` at tick rate; the
   server runs the M60 hitscan with the same code and applies damage. The client plays
   tracers, flash and casings immediately for feel (cosmetic prediction).
6. **Combo / aura:** computed on the server per player and replicated to the owner
   (owner-only properties). Style actions are client requests the server validates
   (quip window, handshake range, don't-look reported by the client with a server
   sanity check on explosion position and timing).
7. **Slow-mo:** `Engine.time_scale` is global, which is wrong with 4 players. Replace
   the aura intro with a local-only presentation effect (camera, audio pitch, VFX) on
   the activating client; the simulation keeps running at 1.0 on the server.
8. **Upgrades:** today one run-wide modifier layer in `Tuning`. For per-player picks,
   move the modifier dictionary onto each Player (`Player.mods`) and have weapon/aura
   code read `owner_player.get_mod(key)`; keep run-wide cards in Tuning.
9. **Downed / revive:** replace the solo auto-revive (`player.solo_auto_revive`) with
   a hold-to-revive interaction (`player.revive_time_s`) validated by the server. Add the
   handshake revive animation on both heroes here (decision #69, spec section 12).
10. **Pausing:** the menu pauses only offline (`GameMenu._apply_pause`); online the match
    carries on behind it. Upgrade picks never pause; every player picks for themselves once upgrades are per-player.

## Still assumes one player (audit, 2026-12-16)

| System | Assumption | Needed |
|---|---|---|
| `Tuning` modifiers + `RunState.picked` / `current_offer` / rerolls | One run-wide upgrade set, read by m60, combo, aura, juice, traversal, player and henchman (`henchman.ragdoll_impulse_mult`) | Plan step 8: `Player.mods`, one offer per player. Biggest gap |
| `aura.gd`, `aura_fx.gd`, `main.gd` | `Engine.time_scale` slows the whole process | Plan step 7 |
| `main.gd` `local_player`, HUD, `HypeAnnouncer` | One local player, one HUD and voice | One HUD per local player (splitscreen); online is fine |
| `Player` input | Reads global input actions and the one mouse | Per-device input for splitscreen; online is fine |
| Dev tweaks (`Tuning.set_tweak`, `main._cheat`) | Changes this process only | Host only, sent to everyone |
| `GameMenu` | One menu, for the local player | One per seat for splitscreen: it already takes its player and seat |
| `Melee` | The local player's own process decides who the punch hits (`_land`) | `swing()` becomes a request; the host runs `_land()` |
| `player.solo_auto_revive` | Solo revive | Plan step 9 |
| `AugmentContainer`, `SteroidCrate` | Claims are per player already, but each process decides its own; only the local player's visit opens cards, because offers are run-wide | Host owns the claim lists; one offer per player with `Player.mods` |
| Enemies, waves, drops, `RunState.rng`, `randf()` | Rolled locally in every process | Roll on the host, send results. Deaths, ragdolls and sparks may differ per client |
| `runtime/spinner_body.gd` (spinning decks, planks, arms) | Each copy runs its own `clock` | Share the host's `clock`; the angle follows from it |
| `SpawnDoor`, ledge goons (`henchman._hold_ledge_move`) | Door choice, offsets and posts are rolled locally | Host rolls, as for enemies |
| Fight zones (`WaveDirector._on_trigger`) | The first player in starts the fight for everyone | Decide: gather first, or pull the others in |

Already per player: settings (look, FOV, HUD layout, by `Player.seat`), combo, aura meter, style actions, steroid stage (`Juice`), traversal, camera boom, weapons. Starts and checkpoints spread four players out (`LevelBuilder.spread`), and a rope takes one player at a time (`SwingRope.is_held`).
