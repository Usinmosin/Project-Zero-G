extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3)
	cam.current = true
	get_root().add_child(cam)

	var sfx := AudioServer.get_bus_index("SFX")
	print("[audio] sfx_bus=", sfx, " volume_db=", AudioServer.get_bus_volume_db(sfx), " mute=", AudioServer.is_bus_mute(sfx))
	await _play_test("res://audio/sfx/impact_hard.wav", 0.0, 8.0)
	await _play_test("res://audio/sfx/bullet_whiz.mp3", -1.0, 8.0)
	quit(0)


func _play_test(path: String, volume_db: float, unit_size: float) -> void:
	var stream := load(path) as AudioStream
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.unit_size = unit_size
	p.max_distance = 80.0
	get_root().add_child(p)
	p.global_position = Vector3.ZERO
	p.play()
	await create_timer(0.2).timeout
	var idx := AudioServer.get_bus_index("SFX")
	print("[audio] ", path.get_file(), " playing=", p.playing, " pos=", p.get_playback_position(),
		" peak_db=", AudioServer.get_bus_peak_volume_left_db(idx, 0),
		" stream_len=", stream.get_length())
	await create_timer(0.1).timeout
	p.queue_free()
