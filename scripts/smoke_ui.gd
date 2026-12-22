extends SceneTree
## Plays whole runs through the real screens (no mouse; calls the same handlers). Headless ok.
var main

func _init() -> void:
	preload("res://scenes/fight_screen.gd").instant = true
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _run() -> void:
	var finished := 0
	for sd in [1, 2, 3, 4, 5, 6]:
		main.start_run(str(sd))
		var guard := 0
		while main.run.phase != "victory" and main.run.phase != "defeat" and guard < 3000:
			guard += 1
			var r: RunState = main.run
			var s = main.screen
			match r.phase:
				"map":
					if r.map_dice.is_empty():
						s._roll()
					else:
						r.map_move(r.map_dice[0]); main.refresh()
				"rest":
					r.continue_after_rest(); main.refresh()
				"fight":
					var c: Combat = r.combat
					if c.phase == "roll": s._on_roll()
					elif c.phase == "pick":
						var pick: Dictionary = c.options()[0]
						for o in c.options():
							if r.board.entry(o["target"])["type"] == "A": pick = o
						c.play(pick); main.refresh()
					elif c.phase == "reward":
						var rw: String = c.offer[0]
						s._on_card(rw)
						var tid: int = LevelUp.targets(rw, r.board, r.board.player_id)[0]
						# click the target the way the mouse would
						var ev := InputEventMouseButton.new()
						ev.pressed = true
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.position = s.screen_pos_of(r.board.index_of(tid))
						s._gui_input(ev)
					elif c.phase == "forge":
						c.choose_forge(LevelUp.targets("upgrade", r.board)[0]); main.refresh()
					else: s._on_continue()
			if guard % 7 == 0:
				await process_frame
		if main.run.phase in ["victory", "defeat"]:
			finished += 1
		await process_frame
	print("smoke: %d/6 runs reached an end screen" % finished)
	quit(0 if finished == 6 else 1)
