extends Node
## Global signal bus. Anything a player does carries that player as the first
## argument so nothing has to assume a single global player (co-op safe).
## Signals are emitted from other scripts, hence the unused_signal ignores.

# --- combat ---
@warning_ignore("unused_signal")
signal enemy_killed(enemy: Node3D, killer: Node, is_captain: bool, cause: String)
## Bullet to the head; killed = it was the killing shot.
@warning_ignore("unused_signal")
signal headshot(player: Node, enemy: Node3D, killed: bool)
@warning_ignore("unused_signal")
signal explosion(position: Vector3, radius: float, instigator: Node)
@warning_ignore("unused_signal")
signal player_downed(player: Node)
@warning_ignore("unused_signal")
signal player_revived(player: Node)

# --- combo / style / aura ---
@warning_ignore("unused_signal")
signal combo_changed(player: Node, streak: int, mult: float)
@warning_ignore("unused_signal")
signal style_action(player: Node, action: String, gain: float, in_window: bool)
## A style timing window opened: kind "medal" (any action).
@warning_ignore("unused_signal")
signal style_window_opened(player: Node, kind: String, seconds: float)
## The one quip: said when Pure Aura starts and when it ends. Nowhere else.
@warning_ignore("unused_signal")
signal one_liner_said(player: Node, line: String)
## A stunt was chained onto another: links in the chain so far, their names, multiplier gained.
@warning_ignore("unused_signal")
signal flow_chained(player: Node, links: int, names: Array, gain: float)
## Belt reload beats: "start", "good", "perfect", "jam", "done".
@warning_ignore("unused_signal")
signal reload_beat(player: Node, beat: String)
@warning_ignore("unused_signal")
signal aura_changed(player: Node, ratio: float, state: int)
@warning_ignore("unused_signal")
signal aura_activated(player: Node, synced: bool)
@warning_ignore("unused_signal")
signal aura_ended(player: Node)
@warning_ignore("unused_signal")
signal juice_rank_changed(player: Node, rank_index: int, up: bool)
signal juice_stage_changed(player: Node, stage: int, up: bool)
@warning_ignore("unused_signal")
signal medal_earned(player: Node, medal: String, big: bool)

# --- level flow ---
@warning_ignore("unused_signal")
signal wave_started(section_index: int, wave_index: int, wave_count: int)
@warning_ignore("unused_signal")
signal wave_cleared(section_index: int, wave_index: int)
@warning_ignore("unused_signal")
signal section_cleared(section_index: int)
@warning_ignore("unused_signal")
signal upgrade_offered(cards: Array)
@warning_ignore("unused_signal")
signal upgrade_picked(card_id: String)
@warning_ignore("unused_signal")
signal run_completed

# --- presentation ---
## player == null means "everyone" (PA announcements, section titles).
@warning_ignore("unused_signal")
signal hud_message(player: Node, text: String, seconds: float)
