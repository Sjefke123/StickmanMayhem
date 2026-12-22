extends Node
## Sound: a small pool of players plus looping, cross-faded music.

const N := 14
var pool: Array[AudioStreamPlayer] = []
var cache := {}
var last := {}
var music_a: AudioStreamPlayer
var current := ""
var silent := DisplayServer.get_name() == "headless"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if silent: return
	for i in N:
		var p := AudioStreamPlayer.new(); p.bus = "Sfx"; add_child(p); pool.append(p)
	music_a = AudioStreamPlayer.new(); music_a.bus = "Music"; add_child(music_a)

func play(n: String, vol := 0.0, pitch_var := 0.08) -> void:
	if silent: return
	var now := Time.get_ticks_msec()
	if now - int(last.get(n, -999)) < 35: return
	last[n] = now
	if not cache.has(n):
		var path := "res://audio/sfx/%s.wav" % n
		cache[n] = load(path) if ResourceLoader.exists(path) else null
	if cache[n] == null: return
	for p in pool:
		if not p.playing:
			p.stream = cache[n]; p.volume_db = vol; p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var); p.play(); return

func music(n: String) -> void:
	if silent or n == current: return
	current = n
	var tw := create_tween()
	if music_a.playing: tw.tween_property(music_a, "volume_db", -40.0, 0.35)
	tw.tween_callback(func():
		var s: AudioStreamOggVorbis = load("res://audio/music/%s.ogg" % n)
		s.loop = true
		music_a.stream = s; music_a.volume_db = 0.0; music_a.play())

func set_volumes(m: float, s: float) -> void:
	for q in [["Music", m * 0.6], ["Sfx", s]]:
		var i := AudioServer.get_bus_index(q[0])
		if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(q[1], 0.0001))); AudioServer.set_bus_mute(i, q[1] <= 0.001)
