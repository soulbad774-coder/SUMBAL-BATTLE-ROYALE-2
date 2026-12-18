class_name SumbalPlayer
extends CharacterBody3D

signal eliminated(victim: Node, killer: Node)
signal hit_confirmed(is_headshot: bool, dmg: float)

var team_id: int = 0
var alive: bool = true
var health: float = 100.0
var max_health: float = 100.0
var armor: float = 50.0
var is_first_person: bool = false
var is_sprinting: bool = false
var stance: int = 0 # 0 = Stand, 1 = Crouch, 2 = Prone
var is_aiming: bool = false

var current_weapon_idx: int = 0
var mag_ammo: int = 30
var reserve_ammo: int = 180
var fire_cooldown: float = 0.0
var reload_timer: float = 0.0

var yaw: float = 0.0
var pitch: float = -0.06
var touch_move: Vector2 = Vector2.ZERO

var _pivot: Node3D
var _camera: Camera3D
var _body_mesh: MeshInstance3D
var _col_shape: CollisionShape3D

func _ready() -> void:
	add_to_group("combatants")
	add_to_group("player")

	_col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.46
	cap.height = 1.85
	_col_shape.shape = cap
	_col_shape.position.y = 0.92
	add_child(_col_shape)

	_body_mesh = MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.46
	bm.height = 1.85
	_body_mesh.mesh = bm
	_body_mesh.position.y = 0.92
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.45, 0.92)
	_body_mesh.material_override = mat
	add_child(_body_mesh)

	_pivot = Node3D.new()
	_pivot.position = Vector3(0.0, 1.48, 0.0)
	add_child(_pivot)

	_camera = Camera3D.new()
	_camera.fov = 74.0
	_pivot.add_child(_camera)

	_equip_weapon(0)
	_apply_camera_mode()

func _equip_weapon(idx: int) -> void:
	current_weapon_idx = idx % WeaponSystem.WEAPONS.size()
	var w: Dictionary = WeaponSystem.WEAPONS[current_weapon_idx]
	mag_ammo = int(w["mag_size"])
	reserve_ammo = int(w["reserve"])
	reload_timer = 0.0

func switch_weapon() -> void:
	_equip_weapon(current_weapon_idx + 1)

func get_current_weapon() -> Dictionary:
	return WeaponSystem.WEAPONS[current_weapon_idx]

func toggle_camera() -> void:
	is_first_person = not is_first_person
	_apply_camera_mode()

func _apply_camera_mode() -> void:
	_body_mesh.visible = not is_first_person
	if is_first_person:
		_camera.position = Vector3(0.0, 0.0, 0.0)
	else:
		_camera.position = Vector3(0.65, 0.65, 4.6)

func toggle_crouch() -> void:
	stance = 1 if stance != 1 else 0
	_update_stance()

func toggle_prone() -> void:
	stance = 2 if stance != 2 else 0
	_update_stance()

func _update_stance() -> void:
	match stance:
		0:
			_pivot.position.y = 1.48
			_body_mesh.scale = Vector3(1.0, 1.0, 1.0)
		1:
			_pivot.position.y = 1.05
			_body_mesh.scale = Vector3(1.0, 0.68, 1.0)
		2:
			_pivot.position.y = 0.55
			_body_mesh.scale = Vector3(1.0, 0.36, 1.35)

func start_reload() -> void:
	var w := get_current_weapon()
	if reload_timer > 0.0 or mag_ammo >= int(w["mag_size"]) or reserve_ammo <= 0:
		return
	reload_timer = float(w["reload_time"])

func jump() -> void:
	if is_on_floor() and alive:
		stance = 0
		_update_stance()
		velocity.y = 7.4

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0028
		pitch = clampf(pitch - event.relative.y * 0.0028, -1.25, 1.25)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_V:
				toggle_camera()
			KEY_C:
				toggle_crouch()
			KEY_Z:
				toggle_prone()
			KEY_R:
				start_reload()
			KEY_Q:
				switch_weapon()
			KEY_SPACE:
				jump()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func look_drag(relative: Vector2) -> void:
	yaw -= relative.x * GameConfig.look_sensitivity
	pitch = clampf(pitch - relative.y * GameConfig.look_sensitivity, -1.2, 1.2)

func _physics_process(delta: float) -> void:
	if not alive:
		return

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			var w := get_current_weapon()
			var need := int(w["mag_size"]) - mag_ammo
			var load_amt := mini(need, reserve_ammo)
			mag_ammo += load_amt
			reserve_ammo -= load_amt

	if not is_on_floor():
		velocity.y -= 18.0 * delta

	var input_vec := touch_move
	if input_vec.length() < 0.05:
		input_vec = Vector2(
			Input.get_axis("ui_left", "ui_right"),
			Input.get_axis("ui_up", "ui_down")
		)
		if Input.is_key_pressed(KEY_A): input_vec.x -= 1.0
		if Input.is_key_pressed(KEY_D): input_vec.x += 1.0
		if Input.is_key_pressed(KEY_W): input_vec.y -= 1.0
		if Input.is_key_pressed(KEY_S): input_vec.y += 1.0
	input_vec = input_vec.limit_length(1.0)

	var move_speed := 7.2
	if stance == 1:
		move_speed = 4.2
	elif stance == 2:
		move_speed = 2.4
	elif is_sprinting or Input.is_key_pressed(KEY_SHIFT):
		move_speed = 10.6

	var dir := (Basis(Vector3.UP, yaw) * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	velocity.x = dir.x * move_speed
	velocity.z = dir.z * move_speed

	# Free Fire-style smooth Auto-Aim / Aim Assist when aiming or firing
	if GameConfig.auto_aim_enabled:
		_apply_free_fire_auto_aim(delta)

	rotation.y = yaw
	_pivot.rotation.x = pitch
	_camera.fov = lerpf(_camera.fov, 46.0 if is_aiming else 74.0, 12.0 * delta)

	move_and_slide()
	# Keep within 1km radius boundary
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > 985.0:
		flat = flat.normalized() * 985.0
		global_position.x = flat.x
		global_position.z = flat.y

func _apply_free_fire_auto_aim(delta: float) -> void:
	var best_target: Node3D = null
	var best_angle := deg_to_rad(GameConfig.auto_aim_fov_deg)
	var cam_pos := _camera.global_position
	var cam_fwd := -_camera.global_transform.basis.z
	var space := get_world_3d().direct_space_state

	for node in get_tree().get_nodes_in_group("combatants"):
		if node == self or not is_instance_valid(node):
			continue
		if not node.get("alive") or node.get("team_id") == team_id:
			continue
		var aim_point := node.global_position + Vector3(0.0, 1.32, 0.0)
		var to_target := aim_point - cam_pos
		var dist := to_target.length()
		if dist > GameConfig.auto_aim_range:
			continue
		var angle := cam_fwd.angle_to(to_target.normalized())
		if angle < best_angle:
			var q := PhysicsRayQueryParameters3D.create(cam_pos, aim_point)
			q.exclude = [self]
			var hit := space.intersect_ray(q)
			if hit and hit.collider == node:
				best_angle = angle
				best_target = node

	if best_target:
		var aim_pt := best_target.global_position + Vector3(0.0, 1.32, 0.0)
		var d := (aim_pt - cam_pos).normalized()
		var target_yaw := atan2(-d.x, -d.z)
		var target_pitch := clampf(asin(clampf(d.y, -0.95, 0.95)), -1.15, 1.15)
		var strength := GameConfig.auto_aim_strength * (1.8 if is_aiming else 1.0)
		yaw = lerp_angle(yaw, target_yaw, clampf(strength * 14.0 * delta, 0.0, 1.0))
		pitch = lerpf(pitch, target_pitch, clampf(strength * 14.0 * delta, 0.0, 1.0))

func fire() -> void:
	if not alive or fire_cooldown > 0.0 or reload_timer > 0.0:
		return
	if mag_ammo <= 0:
		start_reload()
		return
	var w := get_current_weapon()
	fire_cooldown = float(w["fire_rate"])
	mag_ammo -= 1

	var cam_pos := _camera.global_position
	var cam_fwd := -_camera.global_transform.basis.z
	var to_pos := cam_pos + cam_fwd * float(w["range"])
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam_pos, to_pos)
	q.exclude = [self]
	var hit := space.intersect_ray(q)
	if hit and hit.collider and hit.collider.has_method("take_damage"):
		var victim: Node = hit.collider
		if victim.get("team_id") == team_id:
			return
		var is_head := (hit.position.y - victim.global_position.y) >= 1.38
		var dmg := float(w["damage"]) * (float(w["headshot_mult"]) if is_head else 1.0)
		victim.take_damage(dmg, self)
		emit_signal("hit_confirmed", is_head, dmg)

func take_damage(amount: float, attacker: Node = null) -> void:
	if not alive:
		return
	var remaining := amount
	if armor > 0.0:
		var absorbed := minf(armor, remaining * 0.45)
		armor -= absorbed
		remaining -= absorbed
	health -= remaining
	if health <= 0.0:
		health = 0.0
		alive = false
		emit_signal("eliminated", self, attacker)
