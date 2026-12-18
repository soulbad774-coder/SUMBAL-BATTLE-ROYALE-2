extends Node
## Global configuration for SUMBAL BATTLE ROYALE.
## Supports BR (2-50 players, starts with ANY count >= 2) and CS (1v1, 2v2, 3v3, 4v4).

enum Mode {
	BR,
	CS_1V1,
	CS_2V2,
	CS_3V3,
	CS_4V4
}

var current_mode: Mode = Mode.BR
## Flexible BR player count: even if fewer than 50 join (2, 4, 6, 7, 8, ...), match starts!
var br_total_players: int = 12
var auto_aim_enabled: bool = true
var auto_aim_strength: float = 0.22
var auto_aim_fov_deg: float = 16.0
var auto_aim_range: float = 110.0
var look_sensitivity: float = 0.0045
var graphics_quality: int = 1 # 0 = Low, 1 = Medium, 2 = High

func get_mode_title() -> String:
	match current_mode:
		Mode.BR:
			return "BATTLE ROYALE (%dP)" % get_total_combatants()
		Mode.CS_1V1:
			return "CLASH SQUAD 1v1"
		Mode.CS_2V2:
			return "CLASH SQUAD 2v2"
		Mode.CS_3V3:
			return "CLASH SQUAD 3v3"
		Mode.CS_4V4:
			return "CLASH SQUAD 4v4"
	return "BATTLE ROYALE"

func is_cs_mode() -> bool:
	return current_mode != Mode.BR

func get_total_combatants() -> int:
	match current_mode:
		Mode.BR:
			# Always starts with whatever count >= 2 is available up to 50
			return clampi(br_total_players, 2, 50)
		Mode.CS_1V1:
			return 2
		Mode.CS_2V2:
			return 4
		Mode.CS_3V3:
			return 6
		Mode.CS_4V4:
			return 8
	return 2

func get_team_size() -> int:
	match current_mode:
		Mode.CS_1V1:
			return 1
		Mode.CS_2V2:
			return 2
		Mode.CS_3V3:
			return 3
		Mode.CS_4V4:
			return 4
	return 1

func set_br_count(count: int) -> void:
	br_total_players = clampi(count, 2, 50)
	current_mode = Mode.BR

func set_cs_mode(total_players: int) -> void:
	match total_players:
		2:
			current_mode = Mode.CS_1V1
		4:
			current_mode = Mode.CS_2V2
		6:
			current_mode = Mode.CS_3V3
		8:
			current_mode = Mode.CS_4V4
		_:
			current_mode = Mode.CS_4V4
