extends "res://scripts/shot_level_up.gd"
## godot --headless --path . --script res://scripts/shot_tokens.gd
## Shots of the reroll tokens go in docs/shots/013/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/013"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: two tokens, the Reroll button with its price; the move past Start would earn a third
	var c := _roll(2, 5)
	main.screen.hover_die = 0
	await _shot("01-reroll-button")
	# 02: no tokens left, so no button
	_roll(0, 5)
	await _shot("02-no-tokens")
	# 03: the map strip
	main.run.phase = "map"
	main.run.combat = null
	main.run.tokens = 3
	main.refresh()
	await _shot("03-map")
	quit(0)

func _roll(tokens: int, die: int) -> Combat:
	var c := _fight_run(5, "Brute", 1)
	var b: Board = main.run.board
	b.player_id = b.id_at(21)
	c.event_id = b.id_at(8)
	c.run.charge = 2
	c.run.tokens = tokens
	c.phase = "pick"
	c.dice = [die]
	c.events = []
	main.refresh()
	main.screen.b3.show_dice(c.dice)
	return c
