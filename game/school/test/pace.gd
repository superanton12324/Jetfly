extends Node
## Plays one line at three speeds and saves what comes out of the radio: tools/gd run res://school/test/pace.tscn -- --test --out=<folder>
func _ready() -> void:
	SchoolSave.use("user://test_school.cfg")
	var r: Node = load("res://school/radio.gd").new()
	add_child(r)
	await get_tree().process_frame
	var bus := AudioServer.get_bus_index("Radio")
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus, rec)
	for p: float in [1.0, 0.8, 1.3]:
		SchoolSave.set_option("pace", p)
		r.pace()
		r.hush(); r.say("menu1" if r.lines().has("menu1") else "a1")
		rec.set_recording_active(true)
		var t := Time.get_ticks_msec()
		r.quiet = 1.0; r.tick(0.0)
		var want: float = r.now.long
		while not r.now.is_empty():
			await get_tree().process_frame
			r.tick(get_process_delta_time())
		print("pace %.2f: the line should take %.2f s, took %.2f, sound over: %s" % [p, want, (Time.get_ticks_msec() - t) / 1000.0, r._voice.get_playback_position() == 0.0 or not r._voice.playing])
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav("%s/pace_%d.wav" % [Shot.args.get("out", "user://"), int(p * 100)])
	get_tree().quit()
