extends Node3D
# Общая игра для обеих версий. Всё, что дают инструменты, лежит в tools.gd (есть только в Godot_Tools).

const HALF := 128.0                 # карта 256 x 256 метров
const MOUND := Vector3(38, 0, -34)  # кристальный холм
const CRYSTALS := [Vector2(-70, -60), Vector2(75, 45), Vector2(-55, 72)]  # ещё 2 в холме
const WALLS := [[Vector2(-30, -26), 26.0, 0.7], [Vector2(34, 18), 24.0, -0.5], [Vector2(-26, 32), 24.0, 2.2], [Vector2(4, -52), 22.0, 0.1]]
const SPAWNS := [Vector2(-90, 0), Vector2(90, -70), Vector2(0, 92), Vector2(80, 85)]
const CRATES := Vector2(13, -8)

var noise := FastNoiseLite.new()
var tools: Node = null
var sound: Node
var player: CharacterBody3D
var enemies: Array[Node] = []
var crates: Array[RigidBody3D] = []
var crystals: Array[Area3D] = []
var blockers: Array[Dictionary] = []  # стволы деревьев, для навигации
var got := 0
var state := "play"
var spawn_t := 6.0
var kills := 0
var hits_taken := 0
var ready_to_play := false
var label: Label
var center: Label
var tip: Label
var bar: ProgressBar

func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 9.0
	var flat := smoothstep(10.0, 30.0, Vector2(x, z).length())
	flat *= smoothstep(13.0, 28.0, Vector2(x - MOUND.x, z - MOUND.z).length())
	var e := maxf(0.0, maxf(absf(x), absf(z)) - 100.0)
	return h * flat + e * e * 0.055

func at(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + up, p.y)

func mat(c: Color, rough := 0.9, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func mesh_node(mesh: Mesh, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	return n

func _ready() -> void:
	seed(7)
	noise.seed = 7
	noise.frequency = 0.011
	_sky()
	_ui()
	if tools_exist():
		tools = load("res://tools.gd").new()
		tools.main = self
		add_child(tools)
	_trees()
	_walls()
	_altar()
	player = load("res://player.gd").new()
	player.main = self
	player.position = at(Vector2(0, 7), 1.5)
	add_child(player)
	sound = load("res://sound.gd").new()
	sound.main = self
	add_child(sound)
	if tools:
		await tools.build()
	else:
		_plain_ground()
		_plain_mound()
	_crates()
	_crystals()
	ready_to_play = true
	center.text = ""
	if "--autotest" in OS.get_cmdline_user_args():
		var t: Node = load("res://autotest.gd").new()
		t.main = self
		add_child(t)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- общее для обеих версий ----------
func _sky() -> void:
	var sky_m := ShaderMaterial.new()
	sky_m.shader = load("res://art/sky.gdshader")
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sky_m
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.62, 0.8)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.ssao_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color(0.92, 0.72, 0.6)
	e.fog_density = 0.0016
	e.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -130, 0)
	sun.light_color = Color(1.0, 0.87, 0.72)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

func _mk_label(ui: CanvasLayer, size: int, preset: int, pos: Vector2, centered: bool) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	ui.add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.position += pos
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var back := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.21, 0.29, 0.78)
	box.set_corner_radius_all(18)
	back.add_theme_stylebox_override("panel", box)
	back.position = Vector2(16, 14)
	back.size = Vector2(660 if tools_exist() else 470, 172 if tools_exist() else 142)
	ui.add_child(back)
	label = _mk_label(ui, 20, Control.PRESET_TOP_LEFT, Vector2(34, 54), false)
	bar = ProgressBar.new()
	bar.position = Vector2(34, 28)
	bar.size = Vector2(260, 18)
	bar.value = 100
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1, 0.48, 0.42)
	fill.set_corner_radius_all(9)
	bar.add_theme_stylebox_override("fill", fill)
	ui.add_child(bar)
	tip = _mk_label(ui, 18, Control.PRESET_BOTTOM_LEFT, Vector2(18, -40), false)
	tip.text = "WASD ходить · Shift бег · Пробел прыжок · ЛКМ огонь · " + ("F копать · " if tools_exist() else "") + "R заново · Esc выход"
	center = _mk_label(ui, 38, Control.PRESET_FULL_RECT, Vector2.ZERO, true)
	center.text = "Загрузка…"
	_mk_label(ui, 26, Control.PRESET_FULL_RECT, Vector2.ZERO, true).text = "+"

func _tree_mesh(n: String) -> Mesh:
	# модель Kenney (CC0); цвета листвы и ствола задаём свои
	var root: Node3D = load("res://art/%s.glb" % n).instantiate()
	var src: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var xf := src.transform
	var up := src.get_parent()
	while up is Node3D and up != root:
		xf = up.transform * xf
		up = up.get_parent()
	var out := ArrayMesh.new()
	for s in src.mesh.get_surface_count():
		var st := SurfaceTool.new()
		st.append_from(src.mesh, s, xf)
		st.commit(out)
		var leaf: bool = "leaf" in src.mesh.surface_get_material(s).resource_name
		out.surface_set_material(s, mat(Color(0.17, 0.38, 0.2) if leaf else Color(0.42, 0.27, 0.17)))
	root.free()
	return out

func tools_exist() -> bool: return ResourceLoader.exists("res://tools.gd")

func free_spot(p: Vector2) -> bool:
	if p.length() < 20.0 or p.distance_to(Vector2(MOUND.x, MOUND.z)) < 22.0: return false
	for c in CRYSTALS:
		if p.distance_to(c) < 5.0: return false
	for s in SPAWNS:
		if p.distance_to(s) < 5.0: return false
	for w in WALLS:
		if p.distance_to(w[0]) < w[1] * 0.5 + 3.0: return false
	return true

func _trees() -> void:
	var spots: Array[Transform3D] = []
	var body := StaticBody3D.new()
	add_child(body)
	while spots.size() < 220:
		var p := Vector2(randf_range(-112, 112), randf_range(-112, 112))
		if not free_spot(p): continue
		var s := randf_range(0.8, 1.5)
		spots.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s), at(p, -0.1)))
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.35 * s
		cy.height = 5.0
		cs.shape = cy
		cs.position = at(p, 2.0)
		body.add_child(cs)
		blockers.append({pos = at(p), radius = 0.4 * s})
	var names := ["tree_pineTallA_detailed", "tree_pineTallC_detailed", "tree_pineRoundC"]
	for k in names.size():
		var part := spots.filter(func(x): return spots.find(x) % names.size() == k)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tree_mesh(names[k])
		mm.instance_count = part.size()
		for i in part.size(): mm.set_instance_transform(i, part[i].scaled_local(Vector3.ONE * 1.8))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)

func _walls() -> void:
	for w in WALLS:
		var b := StaticBody3D.new()
		var size := Vector3(w[1], 7.0, 1.6)
		var box := BoxMesh.new()
		box.size = size
		b.add_child(mesh_node(box, mat(Color(0.64, 0.57, 0.52))))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		b.add_child(cs)
		b.position = at(w[0], 0.8)
		b.rotation.y = w[2]
		add_child(b)

func _altar() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 3.0
	cyl.height = 1.9
	_solid(cyl, mat(Color(0.74, 0.67, 0.6)), at(Vector2.ZERO, 0.35))
	var heart := PrismMesh.new()
	heart.size = Vector3(0.9, 2.0, 0.9)
	add_child(mesh_node(heart, mat(Color(0.35, 0.85, 1.0), 0.2, 1.6), at(Vector2.ZERO, 2.4)))
	for i in 5:
		var a := i * TAU / 5.0
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.55, 3.4, 0.55)
		_solid(pillar, mat(Color(0.66, 0.6, 0.56)), at(Vector2(cos(a), sin(a)) * 3.0, 1.6))
	var l := OmniLight3D.new()
	l.position = at(Vector2.ZERO, 2.5)
	l.light_color = Color(0.4, 0.8, 1.0)
	l.omni_range = 14.0
	l.light_energy = 3.0
	add_child(l)

func _crates() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 1.1
	var m := mat(Color(0.86, 0.6, 0.36))
	m.albedo_texture = load("res://art/wood.png")
	m.uv1_scale = Vector3(3, 2, 1)
	for y in 5:
		for i in 5 - y:
			for k in 2:
				var r := RigidBody3D.new()
				r.mass = 8.0
				r.add_child(mesh_node(box, m))
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				sh.size = box.size
				cs.shape = sh
				r.add_child(cs)
				r.position = at(CRATES, 0.6 + y * 1.11) + Vector3((i - (4 - y) * 0.5) * 1.15, 0, k * 1.15)
				add_child(r)
				crates.append(r)

func _crystals() -> void:
	var pts: Array[Vector3] = []
	for c in CRYSTALS: pts.append(at(c, 1.0))
	if tools: pts.append_array(tools.hidden_crystals())
	else: pts.append_array([MOUND + Vector3(-5, 7.4, 5), MOUND + Vector3(5, 7.6, -3)] as Array[Vector3])
	for p in pts:
		var a := Area3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(0.7, 1.6, 0.7)
		a.add_child(mesh_node(pr, mat(Color(0.35, 0.85, 1.0), 0.2, 2.5)))
		var l := OmniLight3D.new()
		l.light_color = Color(0.35, 0.85, 1.0)
		l.omni_range = 7.0
		l.light_energy = 2.0
		a.add_child(l)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.6
		cs.shape = sh
		a.add_child(cs)
		a.position = p
		a.body_entered.connect(_touched.bind(a))
		add_child(a)
		crystals.append(a)
		if tools: tools.crystal_fx(a)

func _touched(b: Node3D, a: Area3D) -> void:
	if b != player or not crystals.has(a): return
	crystals.erase(a)
	got += 1
	sound.play("impactGlass_medium_000", 2.0)
	if tools: tools.fx("pickup", a.global_position)
	a.queue_free()

# ---------- версия без инструментов ----------
func _plain_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(HALF)
	for z in range(-n, n + 1):
		for x in range(-n, n + 1):
			var h := height(x, z)
			var slope := absf(height(x + 1, z) - h) + absf(height(x, z + 1) - h)
			st.set_color(Color(0.27, 0.36, 0.17).lerp(Color(0.4, 0.37, 0.34), smoothstep(0.5, 1.2, slope)))
			st.add_vertex(Vector3(x, h, z))
	var w := 2 * n + 1
	for z in w - 1:
		for x in w - 1:
			var i := z * w + x
			for j in [i, i + 1, i + w, i + 1, i + w + 1, i + w]: st.add_index(j)
	st.generate_normals()
	var m := mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	_solid(st.commit(), m, Vector3.ZERO)

func _plain_mound() -> void:
	# копать нельзя: просто твёрдый холм, кристаллы лежат сверху
	var s := SphereMesh.new()
	s.radius = 28.0
	s.height = 56.0
	var b := _solid(s, mat(Color(0.36, 0.27, 0.22)), MOUND - Vector3(0, 21, 0))
	# сетка сферы вырождена на макушке, и игрок там застревал: берём готовую форму
	var ball := SphereShape3D.new()
	ball.radius = s.radius
	(b.get_child(1) as CollisionShape3D).shape = ball

func _solid(mesh: Mesh, m: Material, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.add_child(mesh_node(mesh, m))
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	b.add_child(cs)
	b.position = pos
	add_child(b)
	return b

# ---------- правила ----------
func explode(p: Vector3) -> void:
	sound.play("explosionCrunch_000", -6.0)
	for c in crates:
		var d := c.global_position - p
		if d.length() < 6.0:
			c.apply_central_impulse((d.normalized() + Vector3.UP * 0.5) * 75.0 * (1.0 - d.length() / 6.0))
	for e in enemies.duplicate():
		if e.global_position.distance_to(p) < 3.5: e.hurt()
	if tools:
		tools.fx("explosion", p)
		tools.dig(p, 2.2)
		return
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 1.6
	var n := mesh_node(s, mat(Color(1, 0.5, 0.15), 1.0, 3.0), p)
	add_child(n)
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.25)
	t.tween_callback(n.queue_free)

func player_hit() -> void:
	if state != "play": return
	hits_taken += 1
	player.hp -= 12
	sound.play("impactWood_heavy_000")
	if tools: tools.fx("hit", player.cam.global_position - player.cam.global_basis.z * 2.0)
	if player.hp <= 0: finish("lose")

func finish(s: String) -> void:
	state = s
	sound.play(s)
	center.text = "ПОБЕДА!\nВсе кристаллы на алтаре\nR: сыграть ещё" if s == "win" else "Скелеты победили\nR: попробовать снова"
	if s == "win" and tools: tools.fx("win", at(Vector2.ZERO, 0.5))

func spawn_enemy(p: Vector2) -> Node:
	var e: CharacterBody3D = load("res://enemy.gd").new()
	e.main = self
	e.position = at(p, 1.5)
	add_child(e)
	enemies.append(e)
	return e

func _process(dt: float) -> void:
	if not ready_to_play: return
	if state == "play":
		spawn_t -= dt
		if spawn_t <= 0.0:
			spawn_t = 11.0
			if enemies.size() < 5: spawn_enemy(SPAWNS[randi() % SPAWNS.size()])
		if got >= 5 and Vector2(player.global_position.x, player.global_position.z).length() < 4.5: finish("win")
	bar.value = player.hp
	var goal := "Собери 5 кристаллов (светятся голубым)" if got < 5 else "Вернись к алтарю в центре!"
	if tools and got < 5: goal += "\n2 спрятаны внутри бурого холма: копай его (F или огонь)"
	label.text = "%s\nКристаллы: %d / 5    Скелетов побеждено: %d\nFPS: %d" % [goal, got, kills, Engine.get_frames_per_second()]

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode == KEY_ESCAPE: get_tree().quit()
		elif ev.physical_keycode == KEY_R and ready_to_play: get_tree().reload_current_scene()
