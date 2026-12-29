extends SceneTree
## godot --headless --path . --script res://scripts/smoke_back.gd
## Android's back button: closes a panel, pauses a run, leaves an end screen for the menu. (From the menu it leaves the game.)

var main
var bad := 0

func _init() -> void:
	SaveFile.on = true
	SaveFile.clear()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		bad += 1

func _back() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)   # what Godot sends
	await create_timer(0.1).timeout

func _overlays() -> int:
	return main.find_children("*", "", true, false).filter(func(n): return n is Overlay and not n.is_queued_for_deletion()).size()

func _run() -> void:
	await create_timer(0.2).timeout
	main.open_options(main.screen)
	await _back()
	_check(_overlays() == 0 and main.kind == "start", "closes the options, stays in the menu")
	main.start_run("7")
	await _back()
	_check(_overlays() == 1 and paused, "pauses a run")
	main.open_options(main.find_children("*", "", true, false).filter(func(n): return n is PauseMenu)[0])
	await _back()
	_check(_overlays() == 1 and paused, "closes only the panel on top")
	await _back()
	_check(_overlays() == 0 and not paused and main.kind == "map", "goes on with the run")
	main.run.phase = "defeat"
	main.refresh()
	await _back()
	_check(main.kind == "start", "leaves the end screen for the menu")
	SaveFile.clear()
	print("back: %d wrong" % bad)
	quit(1 if bad > 0 else 0)
