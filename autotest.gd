extends Node
# Бот: проходит игру сам, проверяет механики, делает снимки, меряет FPS.
# Запуск: игра.exe -- --autotest папка

var main: Node3D
var out := ""
var checks := {}
var notes := {}
static var restarted := false

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func look(p: Vector3) -> void:
	var d: Vector3 = p - main.player.cam.global_position
	main.player.rotation.y = atan2(-d.x, -d.z)
	main.player.cam.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func walk(target: Vector3, near: float, limit: float, done: Callable) -> void:
	var pl: CharacterBody3D = main.player
	var t := 0.0
	var last := pl.global_position
	var stuck := 0.0
	var side := 0.0
	var sgn := 1.0
	while t < limit:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		pl.hp = 100
		if done.call(): break
		var d := Vector2(target.x - pl.global_position.x, target.z - pl.global_position.z)
		if d.length() < near: break
		stuck = stuck + dt if pl.global_position.distance_to(last) < 3.0 * dt else 0.0
		last = pl.global_position
		side -= dt
		if stuck > 0.4:
			side = 1.6
			stuck = 0.0
			if randf() < 0.3: sgn = -sgn
		var m := d.normalized()
		if side > 0.0: m = m.rotated(1.45 * sgn)
		pl.bot_jump = side > 1.2
		pl.bot_move = m
		look(target)
	pl.bot_move = Vector2.ZERO
	pl.bot_jump = false

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[a.find("--autotest") + 1]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if restarted: _after_restart()
	else: _run()

func _after_restart() -> void:
	main.player.bot = true
	await wait(2.0)
	await shot("8_restart")
	var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out + "/result.json"))
	r.checks["перезапуск по R"] = main.player.is_on_floor() and main.got == 0 and main.crystals.size() == 5
	_save(r.checks, r.notes)
	get_tree().quit()

func _save(c: Dictionary, n: Dictionary) -> void:
	var f := FileAccess.open(out + "/result.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({checks = c, notes = n, ok = not c.values().has(false)}, "  "))
	f.close()

func _fps() -> void:
	# камера медленно делает круг за 20 секунд
	var pl: CharacterBody3D = main.player
	var times: Array[float] = []
	var sum := 0.0
	var prev := Time.get_ticks_usec()
	while sum < 20.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - prev) / 1e6
		prev = now
		sum += dt
		times.append(dt)
		pl.rotation.y = sum / 20.0 * TAU
		pl.cam.rotation.x = -0.05
	times.sort()
	notes["fps_avg"] = snappedf(times.size() / sum, 0.1)
	var worst := times.slice(int(times.size() * 0.99))
	var ws := 0.0
	for x in worst: ws += x
	notes["fps_1pct_low"] = snappedf(worst.size() / ws, 0.1)
	notes["видеопамять_МБ"] = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	notes["размер окна"] = str(get_viewport().get_visible_rect().size)

func _run() -> void:
	var pl: CharacterBody3D = main.player
	pl.bot = true
	main.spawn_t = 9999.0
	await wait(2.5)
	checks["игрок стоит на земле"] = pl.is_on_floor() and absf(pl.global_position.y - main.height(0, 7) - 0.9) < 0.6
	look(main.at(main.CRATES, 2.0))
	await wait(0.3)
	await shot("1_start")
	await _fps()
	# ящики
	checks["ящики стояли спокойно"] = main.crates.all(func(c): return c.linear_velocity.length() < 0.3)
	var before: Array = main.crates.map(func(c): return c.global_position)
	for i in 3:
		look(main.at(main.CRATES, 1.5 + i))
		pl.fire()
		await wait(0.5)
		if i == 1: await shot("2_explosion")
	await wait(2.0)
	var moved := 0
	for i in before.size():
		if main.crates[i].global_position.distance_to(before[i]) > 0.5: moved += 1
	checks["взрыв раскидал ящики"] = moved >= 5
	notes["ящиков сдвинуто"] = moved
	await shot("3_crates")
	# скелет за стеной
	var w: Array = main.WALLS[0]
	var side := Vector2(sin(w[2]), cos(w[2]))
	pl.global_position = main.at(w[0] + side * 8.0, 1.2)
	var e: Node = main.spawn_enemy(w[0] - side * 8.0)
	var t := 0.0
	var h0: int = main.hits_taken
	var seen := false
	while t < 14.0 and main.hits_taken == h0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		look(e.global_position)
		if not seen and e.global_position.distance_to(pl.global_position) < 6.5:
			seen = true
			await shot("4_golem")
	if not seen: await shot("4_golem")
	var reached: bool = main.hits_taken > h0
	notes["скелет обошёл стену"] = reached
	notes["скелет, секунд"] = snappedf(t, 0.1)
	if main.tools: checks["скелет обошёл стену (навигация)"] = reached
	# скелет бьёт, потом игрок побеждает его огнём
	e.global_position = pl.global_position + Vector3(1.5, 0.5, 0)
	await wait(1.5)
	checks["скелет бьёт игрока"] = main.hits_taken > h0
	var k: int = main.kills
	for i in 8:
		if main.kills > k: break
		look(e.global_position)
		pl.fire()
		await wait(0.5)
	checks["скелет побеждён огнём"] = main.kills > k
	# кристаллы
	pl.global_position = main.at(Vector2(0, 7), 1.5)
	var first := true
	while main.crystals.size() > 0:
		var c: Area3D = main.crystals[0]
		var pos := c.global_position
		var have: int = main.got
		var taken := func() -> bool: return main.got > have
		if main.tools != null and Vector2(pos.x - main.MOUND.x, pos.z - main.MOUND.z).length() < 13.0:
			await walk(pos, 18.0, 60.0, taken)
			look(main.MOUND + Vector3(0, 5, 0))
			if first: await shot("5_mound")
			await walk(pos, 11.0, 20.0, taken)
			var d0: int = main.tools.digs
			for i in 80:
				if main.got > have: break
				look(pos)
				pl.hp = 100
				pl.dig()
				if i % 2 == 0: pl.fire()
				pl.bot_move = Vector2(pos.x - pl.global_position.x, pos.z - pl.global_position.z).normalized()
				pl.bot_jump = i % 6 == 5
				await wait(0.25)
				if first and i == 4: await shot("6_dig")
			pl.bot_move = Vector2.ZERO
			pl.bot_jump = false
			notes["копал раз"] = main.tools.digs - d0
			checks["выкопал кристалл из холма"] = main.got > have
			first = false
		else:
			await walk(pos, 0.3, 90.0, taken)
		if main.got == have:
			notes["не дошёл до"] = str(pos) + " стоит " + str(pl.global_position)
			break
	checks["собрано 5 кристаллов"] = main.got == 5
	await walk(main.at(Vector2.ZERO), 1.5, 90.0, func() -> bool: return main.state == "win")
	await wait(0.6)
	if main.state != "win": notes["где застрял"] = str(pl.global_position) + " касается: " + str(range(pl.get_slide_collision_count()).map(func(i): return [pl.get_slide_collision(i).get_collider(), pl.get_slide_collision(i).get_normal()])) + " пол " + str(pl.is_on_floor())
	checks["победа у алтаря"] = main.state == "win"
	await shot("7_win")
	main.state = "play"
	pl.hp = 5
	main.player_hit()
	checks["проигрыш срабатывает"] = main.state == "lose"
	if main.tools: main.tools.report(checks, notes)
	notes["физика"] = ProjectSettings.get_setting("physics/3d/physics_engine")
	_save(checks, notes)
	restarted = true
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_R
	ev.pressed = true
	Input.parse_input_event(ev)
