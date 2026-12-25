extends "res://scripts/shot_win_pick.gd"
## godot --headless --path . --script res://scripts/shot_monsters.gd
## Shots for the monsters' own rules go in docs/shots/016/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/016"

func _stage(c: Combat, move: int, at: int, die: int) -> void:
	var b: Board = main.run.board
	b.player_id = b.id_at(at)
	c.event_id = b.id_at(21)
	c.move_index = move
	c._pick_target()
	c.dice = [die]
	c.phase = "pick"
	main.refresh()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: Slime: Ooze on an Attack, about to spread again
	var c := _fight_run(5, "Slime", 0)
	_hz(c, 2, "ooze")
	_hz(c, 1, "ooze")
	_stage(c, 2, 20, 4)
	await _shot("01-slime-ooze")
	# 02: Brute: the damage that cancels Big Spikes
	c = _fight_run(5, "Brute", 0)
	c.brace = 12
	_stage(c, 1, 0, 1)
	await _shot("02-brute-stagger")
	# 03: Hexer: a cursed space, and the next curse coming
	c = _fight_run(5, "Hexer", 0)
	c.lock[main.run.board.id_at(7)] = 8
	_stage(c, 3, 8, 2)
	await _shot("03-hexer-curse")
	# 04: Shover: the label counts the trap behind the landing space
	c = _fight_run(5, "Shover", 0)
	_hz(c, 9, "spikes")
	_hz(c, 13, "spikes")
	_stage(c, 1, 9, 2)
	main.screen.hover_die = 0
	await _shot("04-shover-trap")
	quit(0)
