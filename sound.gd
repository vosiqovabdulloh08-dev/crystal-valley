extends Node
# Звуки: файлы из art/ и простые синтезированные тона.

var main: Node3D
var clips := {}
var walked := 0.0
var last := Vector3.ZERO

func _ready() -> void:
	for n in ["footstep_grass_000", "footstep_grass_001", "footstep_grass_002", "impactWood_heavy_000", "explosionCrunch_000", "impactGlass_medium_000"]:
		clips[n] = load("res://art/%s.ogg" % n)
	clips.win = tones([523.0, 659.0, 784.0, 1047.0])
	clips.lose = tones([392.0, 330.0, 262.0, 196.0])
	clips.dig = thump()
	var m := AudioStreamPlayer.new()
	m.stream = load("res://art/grasslands.ogg")
	m.stream.loop = true
	m.volume_db = -17.0
	add_child(m)
	m.play()

func wav(f: Callable, seconds: float) -> AudioStreamWAV:
	var n := int(seconds * 22050)
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n: d.encode_s16(i * 2, int(clampf(f.call(i / 22050.0) * minf(1.0, (n - i) / 200.0), -1, 1) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.data = d
	return s

func tones(notes: Array) -> AudioStreamWAV:
	return wav(func(t: float) -> float:
		var s := 0.0
		for i in 4:
			var u: float = t - i * 0.13
			if u > 0.0: s += sin(TAU * notes[i] * u) * exp(-4.0 * u)
		return s * 0.25, 1.1)

func thump() -> AudioStreamWAV:
	return wav(func(t: float) -> float: return (randf() - 0.5) * exp(-18.0 * t) + sin(TAU * 90.0 * t) * exp(-14.0 * t) * 0.5, 0.25)

func play(n: String, db := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = clips[n]
	p.volume_db = db
	p.pitch_scale = randf_range(0.94, 1.07)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

func _physics_process(_dt: float) -> void:
	var p: Vector3 = main.player.global_position
	if main.player.is_on_floor(): walked += Vector2(p.x - last.x, p.z - last.z).length()
	last = p
	if walked > 2.2:
		walked = 0.0
		play("footstep_grass_00%d" % (randi() % 3), -8.0)
