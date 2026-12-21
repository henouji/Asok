extends SceneTree
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --script res://scripts/shot_screens.gd

var main

func _init() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	_run.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://docs/shots/001")
	img.save_png("res://docs/shots/001/%s.png" % name)
	print("saved ", name, " ", img.get_size())

func _fight_run(seed_in: int, enemy: String, cleared: int = 0) -> Combat:
	main.start_run(str(seed_in))
	var r: RunState = main.run
	r.fights_won = cleared
	r._start_fight(enemy)
	main.refresh()
	return r.combat

func _run() -> void:
	await _shot("01-start")
	main.start_run("123")
	main.run.map.entries[1]["cleared"] = true
	main.run.map.clears = 1
	main.run.map.pos = 1
	main.run.map_roll()
	main.run.message = "Slime defeated."
	main.refresh()
	await _shot("02-map")
	# fight with dice rolled and nudge targets
	var c := _fight_run(123, "Brute")
	main.run.charge = 2
	main.run.hp = 33
	main.run.block = 0
	c.roll()
	main.refresh()
	await _shot("03-fight-dice")
	# level-up panel
	c = _fight_run(7, "Slime")
	main.run.board.player_id = main.run.board.id_at(14)
	c.dice = [3, 5]
	c.phase = "pick"
	c.play(c.options()[0])
	main.refresh()
	await _shot("04-levelup")
	# placing
	main.screen._on_card("add_A")
	await _shot("05-place")
	# rot and lock
	c = _fight_run(9, "Warden", 2)
	c.rot[main.run.board.id_at(2)] = true
	c.rot[main.run.board.id_at(9)] = true
	c.lock[main.run.board.id_at(6)] = 2
	c.lock[main.run.board.id_at(12)] = 1
	main.run.board.upgrade(main.run.board.id_at(1))
	main.run.board.upgrade(main.run.board.id_at(10))
	main.run.board.player_id = main.run.board.id_at(7)
	c.move_index = 3
	c.log = "Warden: blocks 10. a space rots."
	c.roll()
	main.refresh()
	await _shot("06-rot-lock")
	# victory / defeat
	main.start_run("5")
	main.run.fights_won = 6
	main.run.level = 5
	main.run.turns = 61
	main.run.phase = "victory"
	main.refresh()
	await _shot("07-victory")
	main.start_run("5")
	main.run.fights_won = 3
	main.run.level = 3
	main.run.turns = 34
	main.run.death_enemy = "Warden"
	main.run.phase = "defeat"
	main.refresh()
	await _shot("08-defeat")
	# Part 3: placing a corner piece, with a Shrine and a Forge already installed
	c = _fight_run(11, "Slime")
	var bd: Board = main.run.board
	bd.install_corner(bd.id_at(4), "shrine")
	bd.player_id = bd.id_at(14)
	c.dice = [3, 5]
	c.phase = "pick"
	c.play(c.options()[0])
	main.refresh()
	if "corner_forge" in c.offer:
		main.screen._on_card("corner_forge")
	elif "corner_shrine" in c.offer:
		main.screen._on_card("corner_shrine")
	await _shot("09-corner-piece")
	quit(0)
