extends CharacterBody3D
# Скелет (модель KayKit, CC0). Без инструментов идёт прямо на игрока, с навигацией обходит стены.

var main: Node3D
var hp := 2
var attack := 0.0
var anim: AnimationPlayer
var agent: NavigationAgent3D = null

func _ready() -> void:
	var m: Node3D = load("res://art/Skeleton_Warrior.glb").instantiate()
	m.scale = Vector3.ONE * 1.2
	m.position.y = -1.15
	m.rotation.y = PI
	add_child(m)
	anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["Running_A", "Skeletons_Idle"]: anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.6
	c.height = 2.3
	cs.shape = c
	add_child(cs)
	floor_max_angle = deg_to_rad(50)
	if main.tools: agent = main.tools.make_agent(self)

func hurt() -> void:
	hp -= 1
	if hp <= 0:
		main.enemies.erase(self)
		main.kills += 1
		if main.tools: main.tools.fx("death", global_position)
		queue_free()

func _physics_process(dt: float) -> void:
	attack -= dt
	var p: Vector3 = main.player.global_position
	var dist := global_position.distance_to(p)
	var goal := p
	if agent and dist > 2.0:
		agent.target_position = p
		goal = agent.get_next_path_position()
	var d := goal - global_position
	d.y = 0
	var playing: bool = main.state == "play"
	if dist < 2.1 and attack <= 0.0 and playing:
		attack = 1.2
		anim.play("Melee_Unarmed_Attack_Punch_A", 0.1)
		main.player_hit()
	var dir := d.normalized()
	if d.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 8.0 * dt))
	var speed := 4.6 if dist > 1.7 and playing else 0.0
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y -= 20.0 * dt
	move_and_slide()
	if attack < 0.4: anim.play("Running_A" if speed > 0.0 else "Skeletons_Idle", 0.2)
