extends Node3D
## Complete Phase 1 Match Controller:
## - BR Mode (2..50 players, starts with ANY available count >= 2)
## - CS Mode (1v1, 2v2, 3v3, 4v4) — Best of 7 rounds (first to 4 wins!)
## - Mobile Touch Controls + Desktop Keyboard/Mouse

var _terrain: SumbalTerrain
var _safe_zone: SafeZone
var _player: SumbalPlayer
var _bots: Array[SumbalBot] = []

var _kills: int = 0
var _match_time: float = 0.0
var _team0_rounds: int = 0
var _team1_rounds: int = 0
var _round_over: bool = false
var _match_over: bool = false
var _firing_held: bool = false
var _joystick_touch_id: int = -1
var _joystick_origin: Vector2 = Vector2.ZERO

var _status_label: Label
var _weapon_label: Label
var _hit_label: Label
var _hit_fade: float = 0.0
var _end_panel: PanelContainer
var _end_label: Label

func _ready() -> void:
	_terrain = SumbalTerrain.new()
	add_child(_terrain)
	_terrain.build(GameConfig.is_cs_mode())

	_safe_zone = SafeZone.new()
	add_child(_safe_zone)
	_safe_zone.active = not GameConfig.is_cs_mode()

	_build_hud()
	_start_round()

func _start_round() -> void:
	_round_over = false
	for b in _bots:
		if is_instance_valid(b):
			b.queue_free()
	_bots.clear()
	if is_instance_valid(_player):
		_player.queue_free()

	_safe_zone.current_radius = 420.0
	_safe_zone.active = not GameConfig.is_cs_mode()

	_player = SumbalPlayer.new()
	_player.team_id = 0
	var p_spawn: Vector3 = Vector3(0.0, 0.0, 32.0) if GameConfig.is_cs_mode() else Vector3(0.0, 0.0, 26.0)
	_player.position = Vector3(p_spawn.x, SumbalTerrain.get_height_at(p_spawn.x, p_spawn.z) + 1.5, p_spawn.z)
	_player.eliminated.connect(_on_combatant_eliminated)
	_player.hit_confirmed.connect(_on_player_hit)
	add_child(_player)

	var total: int = GameConfig.get_total_combatants()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()

	if GameConfig.is_cs_mode():
		var team_size: int = GameConfig.get_team_size()
		for i in range(team_size - 1):
			_spawn_bot("ALLY_%d" % (i + 1), 0, Vector3(-8.0 + float(i) * 8.0, 0.0, 30.0))
		for i in range(team_size):
			_spawn_bot("ENEMY_%d" % (i + 1), 1, Vector3(-12.0 + float(i) * 8.0, 0.0, -30.0))
	else:
		for i in range(total - 1):
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(35.0, minf(260.0, 80.0 + float(total) * 4.0))
			_spawn_bot("BOT_%02d" % (i + 1), i + 1, Vector3(cos(ang) * rad, 0.0, sin(ang) * rad))

func _spawn_bot(bname: String, tid: int, pos: Vector3) -> void:
	var b: SumbalBot = SumbalBot.new()
	b.bot_name = bname
	b.team_id = tid
	b.safe_zone = _safe_zone
	b.position = Vector3(pos.x, SumbalTerrain.get_height_at(pos.x, pos.z) + 1.5, pos.z)
	b.eliminated.connect(_on_combatant_eliminated)
	add_child(b)
	_bots.append(b)

func _on_player_hit(is_head: bool, dmg: float) -> void:
	_hit_label.text = ("HEADSHOT -%d" if is_head else "HIT -%d") % int(dmg)
	_hit_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2) if is_head else Color(1.0, 0.95, 0.4))
	_hit_fade = 0.6

func _on_combatant_eliminated(_victim: Node, killer: Node) -> void:
	if killer == _player:
		_kills += 1
	_check_win_condition()

func _check_win_condition() -> void:
	if _round_over or _match_over:
		return
	var team0_alive: int = 0
	var team1_alive: int = 0
	var total_alive: int = 0

	if is_instance_valid(_player) and _player.alive:
		team0_alive += 1
		total_alive += 1

	for b in _bots:
		if is_instance_valid(b) and b.alive:
			total_alive += 1
			if b.team_id == 0:
				team0_alive += 1
			else:
				team1_alive += 1

	if GameConfig.is_cs_mode():
		if team1_alive == 0:
			_team0_rounds += 1
			_finish_cs_round("ROUND WON!")
		elif team0_alive == 0:
			_team1_rounds += 1
			_finish_cs_round("ROUND LOST!")
	else:
		if is_instance_valid(_player) and not _player.alive:
			_show_end("ELIMINATED  •  KILLS: %d" % _kills)
		elif total_alive <= 1:
			_show_end("BOOYAH! VICTORY  •  KILLS: %d" % _kills)

func _finish_cs_round(msg: String) -> void:
	_round_over = true
	if _team0_rounds >= 4:
		_show_end("CS VICTORY  %d - %d  •  KILLS: %d" % [_team0_rounds, _team1_rounds, _kills])
	elif _team1_rounds >= 4:
		_show_end("CS DEFEAT  %d - %d  •  KILLS: %d" % [_team0_rounds, _team1_rounds, _kills])
	else:
		_hit_label.text = "%s (%d-%d)" % [msg, _team0_rounds, _team1_rounds]
		_hit_fade = 2.0
		await get_tree().create_timer(2.2).timeout
		if not _match_over:
			_start_round()

func _show_end(text: String) -> void:
	_match_over = true
	_end_label.text = text
	_end_panel.visible = true

func _process(delta: float) -> void:
	if not _match_over:
		_match_time += delta
	if _firing_held and is_instance_valid(_player):
		_player.fire()
	if _hit_fade > 0.0:
		_hit_fade -= delta
		_hit_label.visible = _hit_fade > 0.0

	if not GameConfig.is_cs_mode() and is_instance_valid(_player) and _player.alive:
		if _safe_zone.is_outside(_player.global_position):
			_player.take_damage(_safe_zone.damage_per_sec * delta, null)

	var alive_cnt: int = 0
	if is_instance_valid(_player) and _player.alive:
		alive_cnt += 1
	for b in _bots:
		if is_instance_valid(b) and b.alive:
			alive_cnt += 1

	var hp: int = int(_player.health) if is_instance_valid(_player) else 0
	var arm: int = int(_player.armor) if is_instance_valid(_player) else 0
	if GameConfig.is_cs_mode():
		_status_label.text = "%s  |  SCORE %d-%d  |  HP %d  ARM %d  |  KILLS %d" % [GameConfig.get_mode_title(), _team0_rounds, _team1_rounds, hp, arm, _kills]
	else:
		_status_label.text = "BR  |  ALIVE %d  |  HP %d  ARM %d  |  KILLS %d  |  ZONE %dm" % [alive_cnt, hp, arm, _kills, int(_safe_zone.current_radius)]

	if is_instance_valid(_player):
		var w: Dictionary = _player.get_current_weapon()
		_weapon_label.text = "%s  %d/%d" % [str(w["name"]), _player.mag_ammo, _player.reserve_ammo]

func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_player):
		return
	var half_w: float = get_viewport().get_visible_rect().size.x * 0.45
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed and te.position.x < half_w and _joystick_touch_id == -1:
			_joystick_touch_id = te.index
			_joystick_origin = te.position
		elif not te.pressed and te.index == _joystick_touch_id:
			_joystick_touch_id = -1
			_player.touch_move = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		if de.index == _joystick_touch_id:
			_player.touch_move = ((de.position - _joystick_origin) / 70.0).limit_length(1.0)
		else:
			_player.look_drag(de.relative)

func _build_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)

	_status_label = Label.new()
	_status_label.position = Vector2(18, 12)
	_status_label.add_theme_font_size_override("font_size", 20)
	_status_label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(_status_label)

	var ch: Label = Label.new()
	ch.text = "+"
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.position -= Vector2(8, 14)
	ch.add_theme_font_size_override("font_size", 26)
	layer.add_child(ch)

	_hit_label = Label.new()
	_hit_label.set_anchors_preset(Control.PRESET_CENTER)
	_hit_label.position -= Vector2(60, 48)
	_hit_label.add_theme_font_size_override("font_size", 20)
	_hit_label.visible = false
	layer.add_child(_hit_label)

	_weapon_label = Label.new()
	_weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_label.position.y -= 36
	_weapon_label.add_theme_font_size_override("font_size", 18)
	layer.add_child(_weapon_label)

	_make_btn(layer, "FIRE", Vector2(-150, -140), Vector2(120, 88), true, func(): _firing_held = true, func(): _firing_held = false)
	_make_btn(layer, "AIM", Vector2(-260, -135), Vector2(96, 58), true, func(): if is_instance_valid(_player): _player.is_aiming = true, func(): if is_instance_valid(_player): _player.is_aiming = false)
	_make_btn(layer, "JUMP", Vector2(-150, -240), Vector2(96, 54), false, func(): if is_instance_valid(_player): _player.jump(), func(): pass)
	_make_btn(layer, "CROUCH", Vector2(-260, -210), Vector2(96, 50), false, func(): if is_instance_valid(_player): _player.toggle_crouch(), func(): pass)
	_make_btn(layer, "PRONE", Vector2(-260, -270), Vector2(96, 50), false, func(): if is_instance_valid(_player): _player.toggle_prone(), func(): pass)
	_make_btn(layer, "RELOAD", Vector2(-370, -135), Vector2(96, 50), false, func(): if is_instance_valid(_player): _player.start_reload(), func(): pass)
	_make_btn(layer, "GUN+", Vector2(-370, -200), Vector2(96, 50), false, func(): if is_instance_valid(_player): _player.switch_weapon(), func(): pass)
	_make_btn(layer, "FPS/TPS", Vector2(-150, 16), Vector2(120, 44), false, func(): if is_instance_valid(_player): _player.toggle_camera(), func(): pass)
	_make_btn(layer, "LOBBY", Vector2(-285, 16), Vector2(115, 44), false, func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"), func(): pass)

	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.custom_minimum_size = Vector2(460, 200)
	_end_panel.position -= Vector2(230, 100)
	_end_panel.visible = false
	layer.add_child(_end_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	_end_panel.add_child(vb)

	_end_label = Label.new()
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.add_theme_font_size_override("font_size", 24)
	vb.add_child(_end_label)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	vb.add_child(hb)

	var restart: Button = Button.new()
	restart.text = "PLAY AGAIN"
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	hb.add_child(restart)

	var menu: Button = Button.new()
	menu.text = "MAIN MENU"
	menu.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	hb.add_child(menu)

func _make_btn(parent: Node, txt: String, offset: Vector2, sz: Vector2, hold: bool, on_down: Callable, on_up: Callable) -> void:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = sz
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0 if offset.y >= 0 else 1.0
	b.anchor_bottom = b.anchor_top
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + sz.x
	b.offset_bottom = offset.y + sz.y
	if hold:
		b.button_down.connect(on_down)
		b.button_up.connect(on_up)
	else:
		b.pressed.connect(on_down)
	parent.add_child(b)
