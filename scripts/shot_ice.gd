extends SceneTree
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://scripts/shot_ice.gd -- --out=DIR
## Real shots of the Frozen Keep: choosing it, its ring in a fight, and a slide.

var main
var dir := "res://docs/shots/025"

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			dir = a.substr(6)
	seed(7)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _shot(name: String, sec: float = 1.0) -> void:
	RenderingServer.render_loop_enabled = false   # nothing is drawn while it waits (run it with --fixed-fps 60)
	await create_timer(sec).timeout
	RenderingServer.render_loop_enabled = true
	for k in 5:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("saved ", name)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	Unlocks.grant("witch")
	Unlocks.grant("frozen")
	main.new_run(main.screen)
	await _shot("01-choose", 1.5)
	main.start_run("5", "knight", "frozen")
	var r: RunState = main.run
	var b := r.board
	await _shot("06-map", 1.5)
	r._start_fight("Slime")
	var c := r.combat
	var icy := 1
	while not b.is_icy(icy):
		icy += 1
	b.player_id = b.id_at(maxi(icy - 2, 0))
	main.refresh()
	await _shot("02-fight", 2.5)
	c.dice = [icy - b.player_index()]
	c.phase = "pick"
	main.refresh()
	await _shot("03-dice", 2.0)
	c.play(c.options()[0])
	main.refresh()
	await _shot("04-slide", 0.45)
	await _shot("05-after", 2.5)
	r._start_fight("Frost Wolf")   # its wind is on the buttons
	main.kind = ""
	main.refresh()
	c = r.combat
	c.wind = Balance.WIND_STEPS
	c.dice = [2, 5]
	c.rerolled = true
	c.phase = "pick"
	main.refresh()
	await _shot("07-wind", 2.5)
	quit()
