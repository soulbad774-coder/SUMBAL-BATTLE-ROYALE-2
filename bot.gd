class_name SumbalBot
extends CharacterBody3D

signal eliminated(victim: Node, killer: Node)

var bot_name: String = "Bot"
var team_id: int = 1
var health: float = 100.0
var max_health: float = 100.0
var armor: float = 50.0
var speed: float = 5.2
var fire_cooldown: float = 0.0
var patrol_dir: Vector3 = Vector3.ZERO
var patrol_timer: float = 0.0
var alive: bool = true

var safe_zone: SafeZone = null
var _body_mesh: MeshInstance3D

func _ready() -> void:
	add_to_group("combatants")
	add_to_group("bots")

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)

	_body_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.45
	mesh.height = 1.8
	_body_mesh.mesh = mesh
	_body_mesh.position.y = 0.9
	var mat := StandardMaterial3D.new()
	# Blue tint for teammate bots in CS mode, Red-Orange for enemies
	mat.albedo_color = Color(0.16, 0.48, 0.88) if team_id == 0 else Color(0.76, 0.16, 0.14)
	_body_mesh.material_override = mat
	add_child(_body_mesh)

func _physics_process(delta: float) -> void:
	if not alive:
		return

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	patrol_timer -= delta

	if not is_on_floor():
		velocity.y -= 18.0 * delta

	var target := _find_nearest_enemy()
	var desired_dir := Vector3.ZERO

	# BR safe zone priority
	if safe_zone and safe_zone.active and safe_zone.is_outside(global_position):
		desired_dir = (safe_zone.center - global_position)
		desired_dir.y = 0.0
		desired_dir = desired_dir.normalized()
		take_damage(safe_zone.damage_per_sec * delta, null)
	elif target:
		var to_target := target.global_position - global_position
		var dist := to_target.length()
		to_target.y = 0.0
		if dist > 16.0:
			desired_dir = to_target.normalized()
		# Look at target smoothly
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
		if dist < 85.0 and fire_cooldown <= 0.0:
			_try_fire(target)
	else:
		if patrol_timer <= 0.0:
			patrol_timer = randf_range(2.0, 4.5)
			patrol_dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		desired_dir = patrol_dir

	velocity.x = desired_dir.x * speed
	velocity.z = desired_dir.z * speed
	move_and_slide()

func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_dist := 140.0
	for node in get_tree().get_nodes_in_group("combatants"):
		if node == self or not is_instance_valid(node):
			continue
		if not node.get("alive"):
			continue
		if node.get("team_id") == team_id:
			continue
		var d := global_position.distance_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	return best

func _try_fire(target: Node3D) -> void:
	fire_cooldown = randf_range(0.55, 1.15)
	var space := get_world_3d().direct_space_state
	var from_pos := global_position + Vector3(0.0, 1.35, 0.0)
	var to_pos := target.global_position + Vector3(0.0, 1.25, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.exclude = [self]
	var hit := space.intersect_ray(query)
	if hit and hit.collider == target:
		if target.has_method("take_damage"):
			target.take_damage(randf_range(6.0, 12.0), self)

func take_damage(amount: float, attacker: Node = null) -> void:
	if not alive:
		return
	var remaining := amount
	if armor > 0.0:
		var absorbed := minf(armor, remaining * 0.4)
		armor -= absorbed
		remaining -= absorbed
	health -= remaining
	if health <= 0.0:
		alive = false
		visible = false
		set_physics_process(false)
		emit_signal("eliminated", self, attacker)
		queue_free()
