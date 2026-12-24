extends "res://scripts/shot_level_up.gd"
## godot --headless --path . --script res://scripts/shot_elites.gd
## Shots of the monsters and Elites on the map go in docs/shots/014/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/014"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: the whole map: every monster, the Elites on gold
	main.start_run("5")
	await _shot("01-map")
	# 02: an Elite in reach, hovered: its HP and what it gives
	var r: RunState = main.run
	var id := -1
	for i in r.map.nodes.size():
		if r.map.nodes[i]["elite"] and id < 0:
			id = i
	while not r.map_targets().has(id):   # walk towards it
		for j in r.map_targets():
			if j == id or not r.map._route(j, id).is_empty():
				r.map.move_to(j)
				r.map.clear_here()
				break
	main.refresh()
	main.screen.b3.hover = id
	await _shot("02-elite-hover")
	# 03: the fight
	r.map_move(id)
	main.refresh()
	await _shot("03-elite-fight")
	# 04: beaten: the choice of towers
	var c := r.combat
	c.enemy_hp = 0
	c.phase = "won"
	c.win_picked = true
	r.finish_fight()
	c.offer = ["corner_battery", "corner_cauldron"]
	main.refresh()
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("corner_battery")
	await _shot("04-elite-towers")
	quit(0)
