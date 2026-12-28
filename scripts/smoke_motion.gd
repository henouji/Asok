extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://scripts/smoke_motion.gd
## Two things that must look calm: a fight opens with the view and the figures already in place (from
## every space the knight can stand on), and the gatehouse flag never jumps, also when a gust hits it.

const MAX_FLAG_STEP := 7.0   # degrees one frame may turn the free end of the flag

var main

func _init() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _tip(b3: Board3D) -> float:
	return b3._flag_joints.back().global_rotation.y

func _run() -> void:
	var turned := 0
	var opened := 0
	var worst := 0.0
	main.start_run("9")
	for at in main.run.board.size():
		main.start_run("9")
		var r: RunState = main.run
		r.board.player_id = r.board.id_at(at)
		r._start_fight("Slime")
		main.refresh()
		await process_frame
		var b3: Board3D = main.screen.b3
		var was := [b3.cam_yaw, b3.knight.rotation.y, b3.enemy.rotation.y]
		var most := 0.0
		for k in 40:
			await process_frame
			var now := [b3.cam_yaw, b3.knight.rotation.y, b3.enemy.rotation.y]
			most = maxf(most, absf(wrapf(now[0] - was[0], -180.0, 180.0)))
			for j in [1, 2]:
				most = maxf(most, rad_to_deg(absf(angle_difference(was[j], now[j]))))
		opened += 1
		if most > 0.5:
			turned += 1
			print("space %d: turned %.0f degrees at the start" % [at, most])
	# the flag, long into a fight, with a gust that starts again before it is over
	var b: Board3D = main.screen.b3
	b._t = 300.0
	await process_frame
	var last := _tip(b)
	for k in 360:
		if k in [30, 75]:
			b.wave_flag()
		await process_frame
		var now := _tip(b)
		worst = maxf(worst, rad_to_deg(absf(angle_difference(last, now))))
		last = now
	print("fights opened: %d, %d of them turned" % [opened, turned])
	print("flag: at most %.1f degrees in a frame (limit %.1f)" % [worst, MAX_FLAG_STEP])
	SaveFile.clear()
	quit(0 if opened > 0 and turned == 0 and worst <= MAX_FLAG_STEP else 1)
