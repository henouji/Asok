extends SceneTree
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://scripts/shot_polish.gd -- --out=DIR
## Real shots (they need a display, not --headless) of every screen, to judge the look as a whole.
## They go in docs/shots/023/ unless --out names another folder. --only=map,slime takes the shots with one of those in the name.

var main
var dir := "res://docs/shots/023"
var only := ""

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
	seed(7)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _shot(name: String, sec: float = 1.0) -> void:
	if only != "" and not Array(only.split(",")).any(func(o): return o in name):
		return
	# Undrawn frames are quick, so the wait is not in real time: this needs --fixed-fps 60. Take the
	# switch out if the game ever gets GPU particles or shaders that move with TIME (they stand still undrawn).
	RenderingServer.render_loop_enabled = false
	await create_timer(sec).timeout
	RenderingServer.render_loop_enabled = true
	for k in 5:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("saved ", name)

## A fight in the middle of a run: a grown ring, towers, traps.
func _fight(enemy: String, at: int, hp: int = 24) -> Combat:
	main.start_run("9")
	var r: RunState = main.run
	r.fights_won = 3
	r.level = 3
	r.hp = hp
	r.charge = 2
	r.block = 6
	var b := r.board
	for i in {2: "A", 4: "C", 8: "R", 10: "L", 14: "K", 16: "D"}:
		if not b.entry(i)["corner"]:
			b.set_space(b.id_at(i), {2: "A", 4: "C", 8: "R", 10: "L", 14: "K", 16: "D"}[i])
	b.upgrade(b.id_at(1))
	var corners := b.empty_corner_ids()
	b.build_tower(corners[0], "wizard")
	b.build_tower(corners[1], "banner")
	r._start_fight(enemy)
	var c := r.combat
	b.player_id = b.id_at(at)
	main.refresh()
	return c

func _traps(c: Combat, kinds: Array) -> void:
	var plots := main.run.board.plot_ids() as Array
	for k in mini(kinds.size(), plots.size()):
		c.hazards[plots[k]] = Enemies.new_hazard(kinds[k])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	await _shot("01-menu", 2.0)
	main.start_run("5")
	await _shot("02-map", 1.5)
	var c := _fight("Slime", 3)
	_traps(c, ["ooze", "spikes"])
	main.refresh()
	await _shot("03-fight-slime", 3.0)
	c.dice = [3, 5]
	c.phase = "pick"
	main.refresh()
	await _shot("04-fight-dice", 2.5)
	c = _fight("Brute", 9)
	_traps(c, ["spikes", "big_spikes", "spikes"])
	main.refresh()
	await _shot("05-fight-brute", 3.0)
	c = _fight("Hexer", 15)
	_traps(c, ["rot", "rot", "spikes"])
	main.refresh()
	await _shot("06-fight-hexer", 3.0)
	c = _fight("Warden", 20)
	_traps(c, ["wall", "big_spikes", "spikes"])
	main.refresh()
	await _shot("07-fight-warden", 3.0)
	c = _fight("Shover", 6)
	main.refresh()
	c.enemy_hp = 0
	c.phase = "won"
	main.refresh()
	await _shot("08-fight-won", 2.0)
	main.screen._on_continue()
	await _shot("09-fight-cards", 2.5)
	main.run.message = "You rest and heal 12 HP."
	main.run.phase = "rest"
	main.refresh()
	await _shot("10-rest", 1.0)
	main.run.phase = "victory"
	main.refresh()
	await _shot("11-victory", 2.5)
	c = _fight("Brute", 9, 0)
	main.run.death_enemy = "Brute"
	main.run.death_by = "Big Spikes"
	main.run.death_landed = true
	c.phase = "lost"
	main.run.phase = "defeat"
	main.refresh()
	await _shot("12-defeat", 2.5)
	quit()
