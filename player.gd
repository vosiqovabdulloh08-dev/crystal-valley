extends CharacterBody3D

var main: Node3D
var cam := Camera3D.new()
var hp := 100
var cooldown := 0.0
var dig_cd := 0.0
var bot := false               # только для автотеста
var bot_move := Vector2.ZERO
var bot_jump := false

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.4
	c.height = 1.8
	cs.shape = c
	add_child(cs)
	cam.position.y = 0.65
	cam.fov = 75
	cam.far = 600
	add_child(cam)
	cam.make_current()
	floor_max_angle = deg_to_rad(50)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-ev.relative.x * 0.0025)
		cam.rotation.x = clampf(cam.rotation.x - ev.relative.y * 0.0025, -1.5, 1.5)

func key(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0

func fire() -> void:
	if cooldown > 0.0: return
	cooldown = 0.35
	var f: Node3D = load("res://fireball.gd").new()
	f.main = main
	f.dir = -cam.global_basis.z
	f.position = cam.global_position + f.dir * 0.5
	main.add_child(f)

func _physics_process(dt: float) -> void:
	cooldown -= dt
	dig_cd -= dt
	if not main.ready_to_play: return
	var v := Vector3.ZERO
	var jump := false
	if main.state == "play":
		if bot:
			v = Vector3(bot_move.x, 0, bot_move.y) * 9.0
			jump = bot_jump
		else:
			var d := Vector3(key(KEY_D) - key(KEY_A), 0, key(KEY_S) - key(KEY_W)).normalized()
			v = global_basis * d * (9.0 if key(KEY_SHIFT) > 0 else 5.5)
			jump = key(KEY_SPACE) > 0
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): fire()
			if key(KEY_F) > 0: dig()
	velocity.x = v.x
	velocity.z = v.z
	velocity.y -= 20.0 * dt
	if jump and is_on_floor(): velocity.y = 8.0
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is RigidBody3D:
			c.get_collider().apply_central_impulse(-c.get_normal() * 2.5)
	if global_position.y < -30.0: global_position = main.at(Vector2(0, 7), 2.0)

func dig() -> void:
	if main.tools == null or dig_cd > 0.0: return
	dig_cd = 0.2
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * 6.0)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r: main.tools.dig(r.position, 1.8)
