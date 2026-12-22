extends "res://scripts/shot_screens.gd"
## godot --headless --path . --script res://scripts/shot_map.gd
## Shots for the branching map go in docs/shots/007/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	DIR = "res://docs/shots/007"
	preload("res://scenes/map_screen.gd").instant = true
	super()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	main.start_run("123")
	await _shot("01-map-start")
	# 02: one die from the Entrance: both spaces it can reach are lit, with their routes
	main.run.map_roll()
	main.run.map_dice = [3]
	main.refresh()
	await _shot("02-one-die")
	# 03: after a reroll, either die can be used: two rows lit
	main.run.map_reroll()
	main.run.map_dice = [3, 5]
	main.refresh()
	await _shot("03-after-reroll")
	# 04: mid-run, a trail behind, spaces passed faded
	var r: RunState = main.run
	r.map_dice = []
	for d in [2, 4, 3]:
		var m := r.map
		m.move_to(m.targets(d)[0])
		m.clear_here()
	r.map_dice = [2]
	main.refresh()
	await _shot("04-mid-run")
	# 05: close to the boss: a big roll ends on it
	r.map.move_to(r.map.rows[Balance.MAP_ROWS - 1][0])
	r.map_dice = [5]
	main.refresh()
	await _shot("05-boss-stops-you")
	quit()
