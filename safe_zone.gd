class_name SafeZone
extends Node3D

var center: Vector3 = Vector3.ZERO
var current_radius: float = 420.0
var target_radius: float = 20.0
var shrink_speed: float = 3.2
var damage_per_sec: float = 4.0
var active: bool = true

var _ring_mesh: MeshInstance3D

func _ready() -> void:
	_ring_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 140.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	_ring_mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.55, 1.0, 0.18)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mesh.material_override = mat
	add_child(_ring_mesh)
	_update_visual()

func _process(delta: float) -> void:
	if not active:
		visible = false
		return
	visible = true
	if current_radius > target_radius:
		current_radius = maxf(target_radius, current_radius - shrink_speed * delta)
		_update_visual()

func _update_visual() -> void:
	if _ring_mesh:
		_ring_mesh.global_position = Vector3(center.x, 40.0, center.z)
		_ring_mesh.scale = Vector3(current_radius, 1.0, current_radius)

func is_outside(pos: Vector3) -> bool:
	if not active:
		return false
	return Vector2(pos.x - center.x, pos.z - center.z).length() > current_radius
