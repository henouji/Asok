extends RefCounted
var t

## Every sound named in the screens has its files, and no file is left over.
func test_every_sound_has_its_file() -> bool:
	var used := {}
	var call_rx := RegEx.create_from_string("Sfx\\.play(?:\\.bind)?\\((.*)")
	var name_rx := RegEx.create_from_string("\"([a-z_]+)\"")
	for f in DirAccess.get_files_at("res://scenes"):
		if not f.ends_with(".gd") or f == "sfx.gd":
			continue
		for line in FileAccess.get_file_as_string("res://scenes/" + f).split("\n"):
			for m in call_rx.search_all(line):
				# only the sounds: not the event fields and values a call chooses by
				var arg := m.get_string(1)
				for skip in ["e\\[\"[a-z]+\"\\] == \"[a-z]+\"", "e\\[\"[a-z]+\"\\]", "\"[a-z]+\":"]:
					arg = RegEx.create_from_string(skip).sub(arg, "", true)
				for n in name_rx.search_all(arg):
					used[n.get_string(1)] = true
	t.check(used.size() > 40, "found the calls: %d" % used.size())
	var files := {}
	for s in used:
		for p in Sfx.files(s):
			files[p.get_file()] = true
			t.check(ResourceLoader.exists(p) and load(p) is AudioStream, "%s is missing" % p)
	for f in DirAccess.get_files_at("res://art/sfx"):
		if f.ends_with(".wav"):
			t.check(files.has(f), "%s is never played" % f)
	return true

func test_volumes_set_their_own_bus() -> bool:
	var was := [Settings.sound_volume, Settings.music_volume]
	var sound := AudioServer.get_bus_index("Sound")
	var music := AudioServer.get_bus_index("Music")
	t.check(sound > 0 and music > 0, "both buses are there")
	Settings.sound_volume = 0.0
	Settings.music_volume = 1.0
	Sfx.apply_volume()
	Music.apply_volume()
	t.check(AudioServer.is_bus_mute(sound), "0 is silent")
	t.check(not AudioServer.is_bus_mute(music) and is_zero_approx(AudioServer.get_bus_volume_db(music)), "1 is full")
	Settings.sound_volume = 1.0
	Settings.music_volume = 0.0
	Sfx.apply_volume()
	Music.apply_volume()
	t.check(not AudioServer.is_bus_mute(sound) and AudioServer.is_bus_mute(music), "and the other way round")
	Settings.sound_volume = was[0]
	Settings.music_volume = was[1]
	Sfx.apply_volume()
	Music.apply_volume()
	return true

func test_silent_until_started() -> bool:
	Sfx.play("click")   # tests and tools never start it
	return true

func test_no_take_twice_in_a_row() -> bool:
	var parent := Node.new()
	t.root.add_child(parent)
	Sfx.start(parent)
	var it := Sfx._it
	var last := ""
	var seen := {}
	for k in 60:
		it._last.clear()   # as if some time went by
		it._play("dice")
		t.check(it._take["dice"] != last, "%s came twice" % last)
		last = it._take["dice"]
		seen[last] = true
	t.check(seen.size() == Sfx.TAKES["dice"], "all the rolls come up: %d" % seen.size())
	parent.free()
	return true
