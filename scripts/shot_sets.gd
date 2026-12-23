extends "res://scripts/shot_win_pick.gd"
## godot --headless --path . --script res://scripts/shot_sets.gd
## Shots for sets (three of a family on one side) go in docs/shots/009/. Same CPU painting as
## shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/009"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: placing an Attack: gold where it completes a set
	var c := _won_fight()
	c.offer = ["A", "H", "C"]
	main.screen._rebuild_buttons()
	main.screen._on_card("A")
	main.screen.fly_t = 9.0
	await _shot("01-place")
	# 02: a fight with an Attack set on side 1 and a Defend set on side 3; the die reaches a set space
	c = _fight_run(123, "Hexer", 1)
	var b: Board = main.run.board
	b.fill(b.id_at(9), "A")
	b.set_space(b.id_at(19), "H")
	b.fill(b.id_at(20), "D")
	b.player_id = b.id_at(5)
	c.event_id = b.id_at(16)
	c.dice = [4]
	c.phase = "pick"
	main.refresh()
	await _shot("02-fight")
	main.screen.hover = 9
	main.screen.b3.hover = 9
	await _shot("03-hover")
	quit(0)
