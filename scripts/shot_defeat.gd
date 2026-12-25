extends "res://scripts/shot_win_pick.gd"
## godot --headless --path . --script res://scripts/shot_defeat.gd
## Shots for the defeat screen and Continue on the start screen go in docs/shots/017/. Same CPU
## painting as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/017"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: beaten by the Warden with a grown ring
	var c := _fight_run(9, "Warden", 4)
	var b: Board = main.run.board
	for k in [[2, "R"], [5, "K"], [9, "A"], [11, "L"], [13, "X"], [17, "H"]]:
		b.set_space(b.id_at(k[0]), k[1])
	b.upgrade(b.id_at(1))
	b.build_tower(b.id_at(6), "shrine")
	b.build_tower(b.id_at(12), "battery")
	main.run.turns = 41
	main.run.level = 6
	c.enemy_hp = 12
	_hz(c, 20, "big_spikes")
	b.player_id = b.id_at(19)
	main.run.hp = 6
	c.event_id = -1
	c.dice = [1]
	c.phase = "pick"
	c.play(c.options()[0])
	main.run.finish_fight()
	main.refresh()
	await _shot("01-defeat")
	# 02: a run in progress: Continue
	SaveFile.on = true
	main.start_run("9")
	main.show_start()
	await _shot("02-continue")
	SaveFile.clear()
	quit(0)
