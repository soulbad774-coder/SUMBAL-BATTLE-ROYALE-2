extends Control
## Premium red-and-black SUMBAL BATTLE ROYALE Lobby Menu.

var _mode_label: Label
var _br_count_label: Label
var _br_slider: HSlider
var _auto_aim_btn: Button
var _gfx_btn: Button

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.custom_minimum_size = Vector2(720, 520)
	root.position -= Vector2(360, 260)
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var title := Label.new()
	title.text = "SUMBAL BATTLE ROYALE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.95, 0.22, 0.18))
	root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Sumbal–Inderkote, Bandipora  •  Offline Phase 1"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.80, 0.86))
	root.add_child(subtitle)

	_mode_label = Label.new()
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_label.add_theme_font_size_override("font_size", 20)
	_mode_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	root.add_child(_mode_label)

	# Mode Row: BR + CS 1v1 / 2v2 / 3v3 / 4v4
	var modes_row := HBoxContainer.new()
	modes_row.alignment = BoxContainer.ALIGNMENT_CENTER
	modes_row.add_theme_constant_override("separation", 8)
	root.add_child(modes_row)

	_add_btn(modes_row, "BR (2-50P)", func():
		GameConfig.set_br_count(int(_br_slider.value))
		_refresh_labels()
	)
	_add_btn(modes_row, "CS 1v1 (2P)", func():
		GameConfig.set_cs_mode(2)
		_refresh_labels()
	)
	_add_btn(modes_row, "CS 2v2 (4P)", func():
		GameConfig.set_cs_mode(4)
		_refresh_labels()
	)
	_add_btn(modes_row, "CS 3v3 (6P)", func():
		GameConfig.set_cs_mode(6)
		_refresh_labels()
	)
	_add_btn(modes_row, "CS 4v4 (8P)", func():
		GameConfig.set_cs_mode(8)
		_refresh_labels()
	)

	# Flexible BR Player Count Slider (2 to 50)
	_br_count_label = Label.new()
	_br_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_br_count_label)

	_br_slider = HSlider.new()
	_br_slider.min_value = 2
	_br_slider.max_value = 50
	_br_slider.step = 1
	_br_slider.value = GameConfig.br_total_players
	_br_slider.value_changed.connect(func(v):
		GameConfig.set_br_count(int(v))
		_refresh_labels()
	)
	root.add_child(_br_slider)

	# Settings Row: Auto-Aim + Graphics
	var opts_row := HBoxContainer.new()
	opts_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opts_row.add_theme_constant_override("separation", 12)
	root.add_child(opts_row)

	_auto_aim_btn = _add_btn(opts_row, "AUTO-AIM: ON", func():
		GameConfig.auto_aim_enabled = not GameConfig.auto_aim_enabled
		_refresh_labels()
	)
	_gfx_btn = _add_btn(opts_row, "GFX: MED", func():
		GameConfig.graphics_quality = (GameConfig.graphics_quality + 1) % 3
		_refresh_labels()
	)

	# PLAY Button
	var play_btn := Button.new()
	play_btn.text = "PLAY NOW"
	play_btn.custom_minimum_size = Vector2(300, 62)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_btn.add_theme_font_size_override("font_size", 24)
	play_btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/game_world.tscn")
	)
	root.add_child(play_btn)

	_refresh_labels()

func _add_btn(parent: Node, label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(126, 46)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _refresh_labels() -> void:
	_mode_label.text = "SELECTED: %s" % GameConfig.get_mode_title()
	_br_count_label.text = "BR Players: %d (starts even if under 50 — minimum 2)" % int(_br_slider.value)
	_auto_aim_btn.text = "AUTO-AIM (FF): %s" % ("ON" if GameConfig.auto_aim_enabled else "OFF")
	var gfx_names := ["LOW", "MED", "HIGH"]
	_gfx_btn.text = "GFX: %s" % gfx_names[GameConfig.graphics_quality]
