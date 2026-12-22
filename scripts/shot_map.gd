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
	# 02: two stops in, a trail behind, the next row lit
	var r: RunState = main.run
	for k in 2:
		r.map.move_to(r.map_targets()[-1])
		r.map.clear_here()
	main.refresh()
	await _shot("02-mid-run")
	# 03: hovering a lit space shows what it is
	main.screen.b3.hover = r.map_targets()[0]
	main.refresh()
	await _shot("03-hover")
	# 04: last row done: next stop is the boss
	main.screen.b3.hover = -1
	while r.map.boss_in() > 1:
		r.map.move_to(r.map_targets()[0])
		r.map.clear_here()
	main.refresh()
	await _shot("04-boss-next")
	quit()
