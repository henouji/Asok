extends "res://scripts/shot_screens.gd"
## godot --headless --path . --script res://scripts/shot_reroll.gd
## Shots for brief 005 (keep or reroll) go in docs/shots/005/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	DIR = "res://docs/shots/005"
	super()

func _run() -> void:
	# 01: one die waiting, its space lit, the Reroll button in the roll slot
	var c := _fight_run(123, "Hexer", 2)
	var b: Board = main.run.board
	_hz(c, 9, "spikes")
	_hz(c, 13, "rot")
	b.player_id = b.id_at(4)
	main.run.charge = 1
	c.phase = "roll"
	c.roll()
	c.dice = [5]
	c.events = []
	main.refresh()
	main.screen.b3.show_dice(c.dice)
	await _shot("01-die-with-reroll")
	# 02: after the reroll: the first die and the new one, either can be used; no Reroll button
	c.reroll()
	c.dice = [5, 3]
	c.events = []
	main.refresh()
	main.screen.b3.show_dice(c.dice)
	await _shot("02-after-reroll")
	# 03: the map with one die and its Reroll button
	main.start_run("123")
	main.run.map_roll()
	main.refresh()
	await _shot("03-map-one-die")
	main.run.map_reroll()
	main.refresh()
	await _shot("04-map-after-reroll")
	quit()
