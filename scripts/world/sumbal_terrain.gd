class_name SumbalTerrain
extends Node3D
## Phase 1 procedural 2km x 2km (1km radius) terrain inspired by Sumbal-Inderkote, Bandipora.
## Note: Real permitted OSM/elevation import is scheduled for Phase 3.

const MAP_SIZE := 2000.0
const HALF_SIZE := 1000.0
const GRID_RES := 96 # Good balance of detail and FPS for 4GB RAM Android

static func get_height_at(x: float, z: float) -> float:
	# Gentle central valley for Sumbal settlement + Jhelum-style shallow stream trough
	var dist := Vector2(x, z).length()
	var valley := 0.0
	# Surrounding Kashmir mountain ring near 650m-1000m radius
	if dist > 320.0:
		var t := clampf((dist - 320.0) / 680.0, 0.0, 1.0)
		valley += pow(t, 1.85) * 95.0
	# Rolling hills and ridges
	var n1 := sin(x * 0.008) * cos(z * 0.008) * 6.5
	var n2 := sin(x * 0.021 + 1.2) * cos(z * 0.019 - 0.5) * 2.4
	var ridge := absf(sin((x + z) * 0.0045)) * 4.5
	# Shallow stream bed winding near x = -70
	var stream_center := -70.0 + sin(z * 0.012) * 38.0
	var stream_dist := absf(x - stream_center)
	var stream_dip := -2.6 * exp(-(stream_dist * stream_dist) / 380.0)
	# Flatten central CS arena slightly near (0,0)
	var center_flat := clampf((dist - 55.0) / 110.0, 0.15, 1.0)
	return (n1 + n2 + ridge) * center_flat + valley + stream_dip

func build(is_cs_arena: bool) -> void:
	_build_environment()
	_build_terrain_mesh()
	_build_water()
	_build_roads()
	_build_village_buildings(is_cs_arena)
	_build_trees_multimesh()

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.80, 0.90)
	sky_mat.ground_bottom_color = Color(0.18, 0.22, 0.16)
	sky_mat.ground_horizon_color = Color(0.64, 0.72, 0.78)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.78, 0.88)
	env.fog_density = 0.0012
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.25
	sun.shadow_enabled = GameConfig.graphics_quality >= 1
	add_child(sun)

func _build_terrain_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := MAP_SIZE / float(GRID_RES)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()

	for gz in range(GRID_RES + 1):
		for gx in range(GRID_RES + 1):
			var wx := -HALF_SIZE + gx * step
			var wz := -HALF_SIZE + gz * step
			var wy := get_height_at(wx, wz)
			verts.append(Vector3(wx, wy, wz))
			# Vertex coloring: valley grass, agricultural tint, rocky mountains, snow peaks
			if wy < -0.6:
				cols.append(Color(0.36, 0.32, 0.25))
			elif wy < 8.0:
				cols.append(Color(0.24, 0.42, 0.20))
			elif wy < 36.0:
				cols.append(Color(0.30, 0.36, 0.22))
			elif wy < 68.0:
				cols.append(Color(0.40, 0.39, 0.37))
			else:
				cols.append(Color(0.86, 0.90, 0.95))

	for gz in range(GRID_RES):
		for gx in range(GRID_RES):
			var i0 := gz * (GRID_RES + 1) + gx
			var i1 := i0 + 1
			var i2 := i0 + (GRID_RES + 1)
			var i3 := i2 + 1
			# Triangle 1
			st.set_color(cols[i0]); st.add_vertex(verts[i0])
			st.set_color(cols[i1]); st.add_vertex(verts[i1])
			st.set_color(cols[i2]); st.add_vertex(verts[i2])
			# Triangle 2
			st.set_color(cols[i1]); st.add_vertex(verts[i1])
			st.set_color(cols[i3]); st.add_vertex(verts[i3])
			st.set_color(cols[i2]); st.add_vertex(verts[i2])

	st.generate_normals()
	var mesh := st.commit()

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.metallic = 0.0

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "SumbalTerrainMesh"
	mesh_inst.mesh = mesh
	mesh_inst.material_override = mat
	add_child(mesh_inst)

	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "StreamWater"
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.0, 2000.0)
	water.mesh = plane
	water.position = Vector3(-70.0, -1.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.36, 0.56, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.15
	mat.metallic = 0.25
	water.material_override = mat
	add_child(water)

func _build_roads() -> void:
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.20, 0.20, 0.22)
	road_mat.roughness = 0.95

	# North-South Sumbal Highway Strip
	var ns := MeshInstance3D.new()
	var box_ns := BoxMesh.new()
	box_ns.size = Vector3(11.0, 0.18, 900.0)
	ns.mesh = box_ns
	ns.material_override = road_mat
	ns.position = Vector3(0.0, get_height_at(0.0, 0.0) + 0.12, 0.0)
	add_child(ns)

	# East-West Bridge/Link Road
	var ew := MeshInstance3D.new()
	var box_ew := BoxMesh.new()
	box_ew.size = Vector3(520.0, 0.22, 9.0)
	ew.mesh = box_ew
	ew.material_override = road_mat
	ew.position = Vector3(-15.0, get_height_at(0.0, 0.0) + 0.18, 0.0)
	add_child(ew)

func _build_village_buildings(is_cs_arena: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.76, 0.71, 0.62)
	wall_mat.roughness = 0.85
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.45, 0.18, 0.14) # Classic Kashmir sloped tin roof tint
	roof_mat.roughness = 0.55

	# Compact tactical cover layout near center for CS mode
	var cs_blocks := [
		Vector3(-18, 0, -14), Vector3(18, 0, -14),
		Vector3(-18, 0, 14), Vector3(18, 0, 14),
		Vector3(0, 0, 0), Vector3(-28, 0, 0), Vector3(28, 0, 0)
	]
	for p in cs_blocks:
		_spawn_house(p.x, p.z, 7.5, 4.4, 7.5, wall_mat, roof_mat)

	if is_cs_arena:
		return

	# BR village clusters across Sumbal valley
	for i in range(42):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(65.0, 560.0)
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		if absf(x) < 16.0 or absf(x - (-70.0)) < 28.0:
			continue
		var w := rng.randf_range(7.0, 14.0)
		var h := rng.randf_range(4.2, 8.2)
		var d := rng.randf_range(7.0, 14.0)
		_spawn_house(x, z, w, h, d, wall_mat, roof_mat)

func _spawn_house(x: float, z: float, w: float, h: float, d: float, wall_mat: Material, roof_mat: Material) -> void:
	var gy := get_height_at(x, z)
	var body := StaticBody3D.new()
	body.position = Vector3(x, gy + h * 0.5 - 0.5, z)

	var mesh_inst := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d)
	mesh_inst.mesh = bm
	mesh_inst.material_override = wall_mat
	body.add_child(mesh_inst)

	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(w + 1.0, 0.8, d + 1.0)
	roof.mesh = rm
	roof.material_override = roof_mat
	roof.position = Vector3(0.0, h * 0.5 + 0.4, 0.0)
	body.add_child(roof)

	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(w, h, d)
	col.shape = cs
	body.add_child(col)
	add_child(body)

func _build_trees_multimesh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 774
	var count := 220 if GameConfig.graphics_quality >= 1 else 120

	var trunks := MultiMesh.new()
	trunks.transform_format = MultiMesh.TRANSFORM_3D
	trunks.instance_count = count
	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.25
	t_mesh.bottom_radius = 0.42
	t_mesh.height = 5.5
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color(0.28, 0.19, 0.12)
	t_mesh.material = t_mat
	trunks.mesh = t_mesh

	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	crowns.instance_count = count
	var c_mesh := CylinderMesh.new()
	c_mesh.top_radius = 0.2
	c_mesh.bottom_radius = 2.9
	c_mesh.height = 7.0
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color(0.14, 0.31, 0.15)
	c_mesh.material = c_mat
	crowns.mesh = c_mesh

	for i in range(count):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(48.0, 760.0)
		var x := cos(ang) * rad
		var z := sin(ang) * rad
		var y := get_height_at(x, z)
		var sc := rng.randf_range(0.8, 1.45)
		var bt := Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), Vector3(x, y + 2.5 * sc, z))
		var bc := Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), Vector3(x, y + 7.2 * sc, z))
		trunks.set_instance_transform(i, bt)
		crowns.set_instance_transform(i, bc)

	var tm := MultiMeshInstance3D.new()
	tm.multimesh = trunks
	add_child(tm)
	var cm := MultiMeshInstance3D.new()
	cm.multimesh = crowns
	add_child(cm)
