extends RefCounted
var t

func _started() -> Node:
	var parent := Node.new()
	t.root.add_child(parent)
	Music.start(parent)
	return parent

## Lets the music's own clock run.
func _run(sec: float) -> void:
	for k in ceili(sec * 20):
		Music._it._process(0.05)

func test_every_track_has_its_file() -> bool:
	var files := {}
	var tracks := ["menu"]
	for w in Worlds.DATA.values():
		for track in ["map", "fight", "boss"]:
			tracks.append(w["music"] + track)
	for track in tracks:
		for p in Music.files(track):
			files[p.get_file()] = true
			t.check(FileAccess.file_exists(p) and Music.stream(p).get_length() > 60.0, "%s is a long track" % p)
	for f in DirAccess.get_files_at(Music.DIR):
		if f.ends_with(".ogg"):
			t.check(files.has(f), "%s is never played" % f)
	return true

func test_a_run_picks_its_track() -> bool:
	var run := RunState.new(7)
	t.check(Music.for_run(run) == "map", "the map")
	run._start_fight("Brute")
	t.check(Music.for_run(run) == "fight", "a fight")
	run.combat.phase = "win_pick"
	t.check(Music.for_run(run) == "map", "picking a card after a win")
	run._start_fight(Enemies.BOSSES.values()[0])
	t.check(Music.for_run(run) == "boss", "the boss")
	run.combat.phase = "won"
	t.check(Music.for_run(run) == "", "the boss falls")
	run.combat.phase = "lost"
	t.check(Music.for_run(run) == "", "a lost fight")
	run.phase = "defeat"
	t.check(Music.for_run(run) == "", "the end")
	return true

func test_the_frozen_keep_has_its_own_set() -> bool:
	var run := RunState.new(7, "knight", "frozen")
	t.check(Music.for_run(run) == "frozen_map", "the map")
	run._start_fight(Enemies.NORMAL["frozen"][0])
	t.check(Music.for_run(run) == "frozen_fight", "a fight")
	t.check(Music.files("frozen_fight").size() == 2, "two that take turns")
	run.combat.phase = "win_pick"
	t.check(Music.for_run(run) == "frozen_map", "picking a card after a win")
	run._start_fight(Enemies.BOSSES["frozen"])
	t.check(Music.for_run(run) == "frozen_boss", "the boss")
	run.combat.phase = "won"
	t.check(Music.for_run(run) == "", "the boss falls")
	return true

func test_one_track_fades_into_the_next() -> bool:
	var parent := _started()
	var it := Music._it
	Music.play("map")
	_run(2.0)
	t.check(it._track == "map" and it._level == 1.0, "the map plays")
	Music.play("fight")
	_run(0.3)
	t.check(it._track == "map" and it._level < 1.0, "it fades out first")
	_run(2.0)
	t.check(it._track == "fight" and it._level == 1.0, "then the fight")
	Music.play("")
	_run(1.0)
	t.check(it._track == "" and not it._player.playing, "and silence")
	parent.free()
	return true

func test_it_waits_while_you_are_away() -> bool:
	var parent := _started()
	var it := Music._it
	Music.play("map")
	_run(2.0)
	it.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Music.play("fight")
	_run(3.0)
	t.check(it._track == "map", "nothing changes in the background")
	it.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_run(1.0)
	t.check(it._track == "fight", "it goes on when you are back")
	parent.free()
	return true

func test_fight_tracks_take_turns() -> bool:
	var parent := _started()
	var last := ""
	for k in 6:
		Music.play("fight")
		_run(1.0)
		t.check(Music._it._take["fight"] != last, "%s came twice" % last)
		last = Music._it._take["fight"]
		Music.play("map")
		_run(2.0)
	parent.free()
	return true
