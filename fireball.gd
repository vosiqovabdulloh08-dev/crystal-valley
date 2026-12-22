extends Node3D

var main: Node3D
var dir := Vector3.FORWARD
var life := 2.5

func _ready() -> void:
	var s := SphereMesh.new()
	s.radius = 0.22
	s.height = 0.44
	add_child(main.mesh_node(s, main.mat(Color(1, 0.55, 0.15), 1.0, 4.0)))
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.55, 0.2)
	l.omni_range = 6.0
	add_child(l)

func _physics_process(dt: float) -> void:
	life -= dt
	var to := global_position + dir * 32.0 * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, to)
	q.exclude = [main.player.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r:
		main.explode(r.position + r.normal * 0.2)
		queue_free()
	elif life <= 0.0: queue_free()
	else: global_position = to
