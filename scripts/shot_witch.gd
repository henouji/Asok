extends SceneTree
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://scripts/shot_witch.gd -- --out=DIR
## Real shots of the witch: choosing her, her fight with kegs on the wall, a throw, a blast, map, rest and victory.

var main
var dir := "res://docs/shots/024"

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			dir = a.substr(6)
	seed(7)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _shot(name: String, sec: float = 1.0) -> void:
	await create_timer(sec).timeout
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("saved ", name)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	Unlocks.grant("witch")
	main.new_run(main.screen)
	await _shot("01-choose", 1.5)
	main.start_run("5", "witch")
	await _shot("02-map", 1.5)
	main.start_run("9", "witch")
	var r: RunState = main.run
	var b := r.board
	for i in {2: "A", 4: "C", 8: "R", 10: "A", 14: "A", 16: "D"}:
		if not b.entry(i)["corner"]:
			b.set_space(b.id_at(i), {2: "A", 4: "C", 8: "R", 10: "A", 14: "A", 16: "D"}[i])
	r._start_fight("Brute")
	var c := r.combat
	b.player_id = b.id_at(2)
	r.charge = 3
	var plots := b.plot_ids()
	for k in mini(3, plots.size()):
		c.hazards[plots[k]] = Enemies.new_hazard("spikes")
	c.kegs[plots[0]] = 9
	c.kegs[b.id_at(8)] = 6
	main.refresh()
	await _shot("03-fight", 2.5)
	main.screen._on_throw()
	await _shot("04-throwing", 1.5)
	c.throw_keg(b.id_at(4))
	main.screen.throwing = false
	main.refresh()
	await _shot("05-in-the-air", 0.25)
	await create_timer(1.5).timeout
	c.dice = [3, 6]
	c.phase = "pick"
	main.refresh()
	await _shot("06-dice", 2.0)
	c.play(c.options()[1])
	main.refresh()
	for k in 14:
		await _shot("07-move-%02d" % k, 0.18)
	await create_timer(3.0).timeout
	r.message = "You rest and heal 12 HP."
	r.phase = "rest"
	main.refresh()
	await _shot("08-rest", 1.0)
	Unlocks._have.clear()
	r.phase = "victory"
	main.refresh()
	await _shot("09-victory", 1.2)
	await _shot("10-unlocked", 1.5)
	quit()
