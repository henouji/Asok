extends "res://scripts/shot_ice.gd"
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://scripts/shot_frozen.gd -- --out=DIR
## Real shots of the Frozen Keep's monsters with their traps on the wall, the map and the victory.

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	Settings.tutorial = false
	for nm in Enemies.NORMAL["frozen"] + [Enemies.BOSSES["frozen"]]:
		main.start_run("5", "knight", "frozen")
		var r: RunState = main.run
		r._start_fight(nm)
		var c := r.combat
		var hp := r.hp
		for k in 3:   # three moves of the monster's, without the player's
			c._enemy_act(false)
			r.hp = hp
		c.move_index = 1 if nm != "Mammoth" else 0
		c._pick_target()
		c.events.clear()
		c.dice = [3]
		c.phase = "pick"
		main.refresh()
		await _shot(nm.to_lower().replace(" ", "-"), 2.2)
	main.start_run("5", "knight", "frozen")
	await _shot("map", 1.2)
	main.run.message = "You rest and heal 9 HP."
	main.run.phase = "rest"
	main.refresh()
	await _shot("rest", 1.0)
	main.run.phase = "victory"
	main.refresh()
	await _shot("victory", 1.2)
	quit()
