extends SceneTree
## xvfb-run godot --path . --rendering-driver opengl3 --script res://scripts/shot_menu.gd
## Real shots (they need a display, not --headless) of the main menu, its panels and the pause menu,
## in docs/shots/019/.

const DIR := "res://docs/shots/019"
var main

func _init() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _shot(name: String, sec: float = 0.4) -> void:
	await create_timer(sec).timeout
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [DIR, name])
	print("saved ", name)

func _press(label: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if b.text == label and not b.is_queued_for_deletion():
			b.pressed.emit()
			return
	printerr("no button ", label)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	await _shot("01-menu", 1.2)
	SaveFile.on = true
	main.start_run("9")
	main.run.map_move(main.run.map_targets()[0])
	main.refresh()
	await create_timer(1.0).timeout
	main.open_pause()
	await _shot("02-pause")
	_press("Main menu")
	await _shot("03-continue", 3.2)
	_press("New run")
	await _shot("04-new-run")
	_press("Keep it")
	_press("Options")
	await _shot("05-options")
	_press("Done")
	_press("How to play")
	await _shot("06-how-to-play")
	SaveFile.clear()
	quit()
