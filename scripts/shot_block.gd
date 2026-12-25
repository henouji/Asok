extends "res://scripts/shot_win_pick.gd"
## godot --headless --path . --script res://scripts/shot_block.gd
## Shots for Block that lasts, the set goals and paid skips go in docs/shots/015/. Same CPU painting
## as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/015"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: a Charge set (four kegs) and a Defend set; a move through spikes: the Block before and after
	var c := _fight_run(123, "Slime", 2)
	var b: Board = main.run.board
	for i in [9, 10, 11]:
		b.set_space(b.id_at(i), "D")
	for i in [13, 15]:
		b.set_space(b.id_at(i), "C")
	b.set_space(b.id_at(17), "C")
	_hz(c, 2, "spikes")
	c.event_id = b.id_at(21)
	c.target_id = b.id_at(5)
	b.player_id = b.id_at(1)
	main.run.charge = 4
	main.run.block = 9
	c.dice = [2]
	c.phase = "pick"
	main.refresh()
	main.screen.hover_die = 0
	await _shot("01-block-and-kegs")
	# 02: what a space of a Defend set says
	main.screen.hover_die = -1
	main.screen.hover = 10
	main.screen.b3.hover = 10
	await _shot("02-set-hover")
	# 03: skipping the new space pays a token
	_won_fight()
	main.run.tokens = 1
	main.refresh()
	main.screen.reward_t = 1.0
	await _shot("03-skip")
	quit(0)
