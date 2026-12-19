@tool
class_name KitCatalog
extends RefCounted
## Every ready-made piece: what the Level Kit panel lists and what pieces/*.tscn are built
## from (tools/build_kit.gd). Add a row, run that script, and the piece appears in the panel.
## Row: [id, name, script, settings, tip]

const DIR := "res://world/kit/pieces"
const THUMBS := "res://addons/level_kit/thumbs"
const ROWS := {
	"Tunnels": [
		["tunnel", "Tunnel", "kit_tunnel", {"cells": 3}, "Straight, 8 m wide. Set its length and look in the Inspector."],
		["corner_left", "Corner left", "kit_junction", {"exit_ahead": false, "exit_right": false}, "90 degree bend."],
		["corner_right", "Corner right", "kit_junction", {"exit_ahead": false, "exit_left": false}, "90 degree bend."],
		["junction", "Junction", "kit_junction", {}, "Crossroads or T. Exits you don't use seal themselves."],
		["tunnel_stairs", "Stairs tunnel", "kit_stairs", {"enclosed": true, "units": 4, "down": true}, "Long stairs with two rails to grind down."],
		["white_corridor", "White corridor", "kit_tunnel", {"cells": 5, "look": 5}, "Bright ribbed lab hallway."],
		["hex_hall", "Hex hall", "kit_hex", {"cells": 6}, "Big dark six-sided hallway with a lit floor and haze."],
		["metro_tunnel", "Metro tunnel", "kit_tunnel", {"cells": 4, "look": 1, "tracks": true}, "Tiled tunnel with railway tracks."],
		["collider_tunnel", "Collider tunnel", "kit_tunnel", {"cells": 4, "look": 4, "lhc_pipe": true}, "Tunnel with the big blue magnet pipe."],
		["cave_tunnel", "Cave tunnel", "kit_tunnel", {"cells": 4, "look": 2}, "Rock walls and pit props."],
	],
	"Rooms": [
		["room", "Room", "kit_room", {}, "Any size. Every wall has a doorway that opens when something joins it."],
		["pit_room", "Pit room", "kit_room", {"width": 6, "depth": 10, "height": 16, "pit_cells": 4, "pit_start": 3}, "Tall room with a bottomless pit across it."],
		["plaza", "Open plaza", "kit_room", {"width": 6, "depth": 6, "height": 6, "ceiling": false, "look": 3}, "Outdoors: walls, no roof."],
		["dome", "Globe dome", "kit_dome", {"look": 3}, "The big wooden globe at the CERN entrance."],
		["station", "Metro station", "kit_station", {"look": 1}, "Tracks down the middle, a platform each side."],
		["cave_room", "Cave chamber", "kit_room", {"width": 5, "depth": 5, "height": 10, "look": 2}, "Rock room with stalactites."],
		["shaft", "Deep shaft", "kit_room", {"width": 8, "depth": 16, "height": 28, "pit_cells": 12, "pit_start": 2, "look": 6}, "Huge blue shaft with a bottomless drop. Cross it on ropes."],
		["throne_hall", "Throne hall", "kit_throne_hall", {"look": 7}, "Grand hall: balcony, twin stairs, dais, windows."],
		["cavern", "Huge cavern", "kit_cavern", {"width": 12, "depth": 12, "height": 26, "look": 2}, "Domed rock hall. Ring it with gantries."],
	],
	"Walkways": [
		["gantry", "Gantry", "kit_gantry", {"cells": 3}, "Metal walkway. Its railings grind, and open where you join things."],
		["gantry_square", "Gantry corner", "kit_gantry", {"cells": 1}, "One 4 m square: corners and crossings."],
		["stairs", "Stairs", "kit_stairs", {"units": 2}, "Up one storey (4 m). Tick Down to descend."],
		["rope_gap", "Rope gap", "kit_rope", {"gap": true}, "8 m hole with swing ropes. Join gantries to both ends."],
		["long_rope_gap", "Long rope gap", "kit_rope", {"gap": true, "gap_cells": 3, "hook_height": 20.0}, "12 m hole, big swing."],
		["island", "Island", "kit_island", {}, "Painted platform for over water or a pit."],
		["spinner", "Spinning deck", "kit_spinner", {"arms": 2}, "Round platform that carries you, with laser arms to slide under."],
		["plank", "Swinging plank", "kit_spinner", {"shape": 1, "radius": 12.0}, "Long plank that turns like a clock hand. Ride it across."],
		["rope", "Single rope", "kit_rope", {}, "Hang it anywhere over a floor."],
		["railing", "Grind rail", "kit_railing", {"cells": 3}, "Free-standing rail. Line them up and they grind as one."],
	],
	"Hazards and doors": [
		["water", "Water", "kit_water", {}, "Fall in and you go back to the checkpoint."],
		["laser_gate", "Laser gate", "kit_trap", {}, "Knee slide under it or get thrown back."],
		["blade_gate", "Blade gate", "kit_trap", {"kind": 1}, "Spinning saws. Knee slide under."],
		["breach_door", "Shoot-down door", "kit_marker", {"kind": 4}, "Clear its fight, then shoot it until it blows."],
		["blast_door", "Blast door", "kit_marker", {"kind": 3}, "Slides open when its fight is cleared."],
	],
	"Science": [
		["liquid_tank", "Liquid tank", "kit_tank", {}, "Bursts when shot."],
		["gas_tank", "Gas tank", "kit_tank", {"kind": 1}, "The biggest bang."],
		["cryo_tank", "Cryo tank", "kit_tank", {"kind": 2}, "Freezes henchmen near it for a few seconds."],
		["element_cell", "Element cell", "kit_tank", {"kind": 3}, "Unstable. Goes off at a touch and chains."],
		["beam_chamber", "Beam chamber", "kit_beam_chamber", {"look": 4}, "Ring magnets and the beam that hits the boss."],
		["console", "Console", "kit_prop", {"kind": 3}, "Waist-high cover with screens."],
		["crystals", "Crystals", "kit_prop", {"kind": 8, "look": 2}, "Glowing cave crystals."],
	],
	"Cover and dressing": [
		["crates", "Crates", "kit_prop", {"kind": 0}, "Solid cover."],
		["desk", "Reception desk", "kit_prop", {"kind": 1}, "Solid cover."],
		["pillar", "Pillar", "kit_prop", {"kind": 2}, "Set its height to the room's."],
		["pipe_stack", "Pipe stack", "kit_prop", {"kind": 11}, "Solid cover."],
		["rocks", "Rocks", "kit_prop", {"kind": 10, "look": 2}, "Cave cover."],
		["train", "Train", "kit_prop", {"kind": 4}, "A parked metro carriage, 12 m."],
		["palm", "Palm tree", "kit_prop", {"kind": 12}, "For the staff lagoon."],
		["helipad", "Helipad", "kit_prop", {"kind": 5}, "Landing pad."],
		["helicopter", "Helicopter", "kit_prop", {"kind": 6, "look": 3}, "How the team arrives."],
		["floodlight", "Floodlight", "kit_prop", {"kind": 7, "look": 3}, "Lights up the side its arrow (-Z) faces."],
		["sign", "Sign", "kit_prop", {"kind": 9}, "Type your own words."],
	],
	"Gameplay": [
		["player_start", "Player start", "kit_marker", {"kind": 0}, "Where you spawn. One per level."],
		["wave_zone", "Fight zone", "kit_marker", {"kind": 1}, "Walk in and the waves start. Set the wave sizes in the Inspector."],
		["enemy_door", "Enemy door", "kit_marker", {"kind": 2}, "Enemies walk out along the arrow. Put its back against a wall."],
		["ledge_door", "Ledge door", "kit_marker", {"kind": 2, "hold_ledge": true}, "Enemy door whose goons stay on their ledge and shoot."],
		["checkpoint", "Checkpoint", "kit_marker", {"kind": 9}, "Where players come back after a fall in that fight."],
		["weapon", "Grenade launcher", "kit_marker", {"kind": 5}, "Weapon pickup."],
		["steroid_crate", "Steroid crate", "kit_marker", {"kind": 10}, "Small green crate. One dose of mass for each player. The label faces the arrow."],
		["augment_container", "Augment container", "kit_marker", {"kind": 11}, "The end-of-level pick. Put it past the last door, doors along the arrow. Without one it goes by the last Section out."],
		["boss_start", "Boss", "kit_marker", {"kind": 6}, "The General appears here after the last fight."],
		["section_in", "Section in", "kit_marker", {"kind": 7}, "Where this section joins the one before. Point the arrow out of the level."],
		["section_out", "Section out", "kit_marker", {"kind": 8}, "Where the next section joins on. Point the arrow out of the level."],
	],
}


static func path(id: String) -> String:
	return "%s/%s.tscn" % [DIR, id]
