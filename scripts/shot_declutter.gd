extends "res://scripts/shot_polish.gd"
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://scripts/shot_declutter.gd -- --out=DIR
## Real shots of what the fight screen says and when: a roll's choices, the mouse on a choice, a nudge, a
## trap and a space out of reach, a trap being built, the witch, the pause menu, and placing a card.
## They go in docs/shots/027/ unless --out names another folder.

func _init() -> void:
	dir = "res://docs/shots/027"
	super()

func _point(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv, true)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var c := _fight("Brute", 2)
	var b: Board = main.run.board
	var s = main.screen
	for i in b.size():
		if b.entry(i)["type"] == "P":
			c.hazards[b.id_at(i)] = Enemies.new_hazard("spikes")
	c.dice = [4]
	c.phase = "pick"
	main.refresh()
	await _shot("01-one-die", 3.0)
	c.dice = [4, 6]
	c.rerolled = true
	main.refresh()
	await _shot("02-two-dice", 2.0)
	_point(s._choice_rect(1, 2).get_center())
	await _shot("03-on-a-button", 0.6)
	for i in s._targets():
		if s._targets()[i]["cost"] > 0:
			_point(s.screen_pos_of(i))
			await _shot("04-on-a-nudge-%d" % i, 0.6)
			break
	for i in b.size():
		if c.hazards.has(b.id_at(i)) and not s._targets().has(i):
			_point(s.screen_pos_of(i))
			await _shot("05-on-a-trap", 0.6)
			break
	_point(s.screen_pos_of(b.size() - 3))
	await _shot("06-out-of-reach", 0.6)
	_point(Vector2(2, 400))
	var at: int = b.id_at(b.size() - 3)
	c.phase = "roll"
	c.hazards[at] = Enemies.new_hazard("spikes")
	c.events = [{"t": "build", "id": at, "hazard": "spikes", "pass": 4, "land": 10}]
	main.refresh()
	await _shot("07-trap-built", 0.65)
	await create_timer(1.0).timeout
	main.start_run("9", "witch")
	var r: RunState = main.run
	b = r.board
	r._start_fight("Slime")
	c = r.combat
	r.charge = 3
	c.kegs[b.id_at(4)] = 9
	c.dice = [3, 6]
	c.rerolled = true
	c.phase = "pick"
	main.refresh()
	await _shot("08-witch", 3.0)
	main.open_pause()
	await _shot("09-pause", 0.5)
	main.get_child(-1).close()
	c.enemy_hp = 0
	c.kegs.clear()
	c.phase = "won"
	main.refresh()
	main.screen._on_continue()
	await _shot("10-new-space", 2.5)
	main.screen._on_card(c.offer[0])
	await _shot("11-place-it", 1.5)
	quit()
