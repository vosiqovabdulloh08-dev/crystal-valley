extends Node
# Всё, что добавляют инструменты: Terrain3D, Voxel Tools, навигация (Recast), Effekseer.
# Jolt Physics включён в project.godot.

const FX := {
	explosion = ["res://fx/03_Hanmado01/Effect/hit_hanmado_0409.efkefc", 1.0],
	hit = ["res://fx/02_Tktk03/ToonHit.efkefc", 0.3],
	death = ["res://fx/02_Tktk03/ToonHit.efkefc", 1.0],
	pickup = ["res://fx/02_Tktk03/Light.efkefc", 1.0],
	win = ["res://fx/00_Version16/Barrior01.efkefc", 1.0],
}

var main: Node3D
var terrain: Terrain3D
var voxels: VoxelTerrain
var vt: VoxelTool
var region: NavigationRegion3D
var digs := 0
var fx_played := {}
var fx_max_instances := 0

func build() -> void:
	_terrain()
	await _voxels()
	await _navigation()

# ---------- Terrain3D: земля, трава, камни ----------
func _tex(n: String) -> Terrain3DTextureAsset:
	var t := Terrain3DTextureAsset.new()
	t.name = n
	t.albedo_texture = load("res://demo/assets/textures/%s_alb_ht.png" % n)
	t.normal_texture = load("res://demo/assets/textures/%s_nrm_rgh.png" % n)
	t.uv_scale = 0.12
	return t

func _terrain() -> void:
	terrain = Terrain3D.new()
	terrain.free_editor_textures = false
	terrain.region_size = Terrain3D.SIZE_256
	terrain.collision_mode = Terrain3DCollision.FULL_GAME
	main.add_child(terrain)
	terrain.set_camera(main.player.cam)
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = true
	terrain.material.set_shader_param("auto_base_texture", 1)
	terrain.material.set_shader_param("auto_overlay_texture", 0)
	terrain.material.set_shader_param("auto_slope", 2.0)
	terrain.assets.set_texture_asset(0, _tex("ground037"))
	terrain.assets.set_texture_asset(1, _tex("rock023"))
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RF)
	for z in 256:
		for x in 256: img.set_pixel(x, z, Color(main.height(x - 128, z - 128), 0, 0))
	terrain.data.import_images([img, null, null], Vector3(-128, 0, -128), 0.0, 1.0)
	terrain.data.calc_height_range(true)
	var rock := Terrain3DMeshAsset.new()
	rock.name = "Rock"
	rock.scene_file = load("res://demo/assets/models/RockA.tscn")
	terrain.assets.set_mesh_asset(0, rock)
	var xf: Array[Transform3D] = []
	while xf.size() < 160:
		var p := Vector2(randf_range(-115, 115), randf_range(-115, 115))
		if main.free_spot(p):
			xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.08, 0.28)), main.at(p)))
	terrain.instancer.add_transforms(0, xf)
	var grass: Node3D = load("res://addons/terrain_3d/extras/particle_example/Terrain3DParticles.tscn").instantiate()
	grass.process_material.set_shader_parameter("min_scale", Vector3(0.1, 0.16, 0.1))
	grass.process_material.set_shader_parameter("max_scale", Vector3(0.12, 0.30, 0.12))
	grass.process_material.set_shader_parameter("position_offset", Vector3(0, 0.45, 0))
	terrain.add_child(grass)

# ---------- Voxel Tools: холм, который можно копать ----------
func _voxels() -> void:
	voxels = VoxelTerrain.new()
	voxels.mesher = VoxelMesherTransvoxel.new()
	var g := VoxelGeneratorFlat.new()
	g.channel = VoxelBuffer.CHANNEL_SDF
	g.height = -1000.0  # пустота, холм лепим сами
	voxels.generator = g
	voxels.bounds = AABB(Vector3(-32, -16, -32), Vector3(64, 48, 64))
	voxels.max_view_distance = 128
	voxels.generate_collisions = true
	voxels.material_override = main.mat(Color(0.36, 0.27, 0.22))
	voxels.position = main.MOUND
	main.add_child(voxels)
	var v := VoxelViewer.new()
	v.view_distance = 96
	v.position = main.MOUND
	main.add_child(v)
	vt = voxels.get_voxel_tool()
	vt.channel = VoxelBuffer.CHANNEL_SDF
	for i in 1200:
		await get_tree().process_frame
		if vt.is_area_editable(AABB(Vector3(-20, -8, -20), Vector3(40, 28, 40))): break
	vt.mode = VoxelTool.MODE_ADD
	vt.do_sphere(Vector3(0, -1, 0), 12.0)
	for i in 14:
		var a := i * TAU / 14.0
		vt.do_sphere(Vector3(cos(a) * 9.0, randf_range(-1, 4), sin(a) * 9.0), randf_range(3.0, 5.0))
	vt.mode = VoxelTool.MODE_REMOVE
	await get_tree().create_timer(1.0).timeout

func hidden_crystals() -> Array[Vector3]:
	return [main.MOUND + Vector3(-5, 2.0, 5), main.MOUND + Vector3(5, 2.0, -3)]

func dig(p: Vector3, r: float) -> void:
	var l := p - voxels.global_position
	if l.length() > 20.0: return
	vt.do_sphere(l, r)
	digs += 1
	main.sound.play("dig", -4.0)

# ---------- Навигация (внутри Godot работает Recast) ----------
func _navigation() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.5
	nm.cell_height = 0.25
	nm.agent_radius = 1.0
	nm.agent_height = 2.5
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 45.0
	var map := main.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nm.cell_size)
	NavigationServer3D.map_set_cell_height(map, nm.cell_height)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, 0.1)
	var src := NavigationMeshSourceGeometryData3D.new()
	src.add_faces(terrain.generate_nav_mesh_source_geometry(AABB(Vector3(-118, -60, -118), Vector3(236, 160, 236)), false), Transform3D.IDENTITY)
	for w in main.WALLS:
		var b := Basis(Vector3.UP, w[2])
		var o: Vector3 = main.at(w[0])
		var pts := PackedVector3Array()
		for c in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			pts.append(o + b * (c * Vector3(w[1] * 0.5, 0, 0.8)))
		src.add_projected_obstruction(pts, o.y - 10.0, 20.0, false)
	for t in main.blockers: _circle(src, t.pos, t.radius, 6)
	_circle(src, main.MOUND, 14.0, 16)
	_circle(src, Vector3.ZERO, 3.3, 10)
	region = NavigationRegion3D.new()
	main.add_child(region)
	var done := [false]
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void: done[0] = true)
	while not done[0]: await get_tree().process_frame
	region.navigation_mesh = nm
	await get_tree().physics_frame
	await get_tree().physics_frame

func _circle(src: NavigationMeshSourceGeometryData3D, c: Vector3, r: float, n: int) -> void:
	var pts := PackedVector3Array()
	for i in n: pts.append(c + Vector3(cos(i * TAU / n), 0, sin(i * TAU / n)) * r)
	src.add_projected_obstruction(pts, c.y - 10.0, 20.0, false)

func make_agent(e: Node3D) -> NavigationAgent3D:
	var a := NavigationAgent3D.new()
	a.path_desired_distance = 1.5
	a.target_desired_distance = 1.5
	a.path_height_offset = 0.5
	e.add_child(a)
	return a

# ---------- Effekseer: эффекты ----------
func fx(n: String, p: Vector3) -> void:
	var em := EffekseerEmitter3D.new()
	em.effect = load(FX[n][0])
	em.autoplay = true
	em.autofree = true
	em.position = p
	em.scale = Vector3.ONE * FX[n][1]
	if n == "explosion": em.color = Color(1.0, 0.5, 0.2)
	main.add_child(em)
	fx_played[n] = fx_played.get(n, 0) + 1

func crystal_fx(c: Node3D) -> void:
	var em := EffekseerEmitter3D.new()
	em.effect = load("res://fx/00_Version16/Aura01.efkefc")
	em.autoplay = true
	em.position.y = -0.8
	em.scale = Vector3.ONE * 0.5
	c.add_child(em)

func _process(_dt: float) -> void:
	fx_max_instances = maxi(fx_max_instances, EffekseerSystem.get_total_instance_count())

func report(checks: Dictionary, notes: Dictionary) -> void:
	checks["навигационная карта построена"] = region.navigation_mesh.get_polygon_count() > 50
	checks["эффекты Effekseer играли"] = fx_max_instances > 0 and fx_played.size() >= 4
	checks["раскопки Voxel Tools"] = digs > 0
	checks["Terrain3D: земля есть"] = terrain.data.get_region_count() > 0
	notes["эффекты"] = fx_played
	notes["частиц Effekseer максимум"] = fx_max_instances
