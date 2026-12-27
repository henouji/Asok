extends SceneTree
## godot --headless --path . --script res://scripts/smoke_playback.gd
## Plays fights through the real fight screen WITH the animated playback (time runs 4x), clicking
## the way a player would (dice, spaces, reward cards). Checks that every event plays without a
## script error, that input waits for playback, and that the screen matches the state after.
## After "--": --part N plays only the N-th fight of the plan (0-10), to run them side by side.
var main
var errors := 0
var kinds := {}

func _init() -> void:
	Engine.time_scale = 4.0
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _click(s: Control, p: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = p
	s._gui_input(ev)

func _check(s: Control, what: String) -> void:
	var c: Combat = main.run.combat
	if c == null:
		return
	var b3: Board3D = s.b3
	if c.phase in ["roll", "pick", "forge", "win_pick", "reward"] and b3.knight_i != main.run.board.player_index():
		errors += 1
		printerr("knight shown on %d, state %d (%s)" % [b3.knight_i, main.run.board.player_index(), what])
	if s.shown["hp"] != main.run.hp or s.shown["enemy_hp"] != maxi(c.enemy_hp, 0):
		errors += 1
		printerr("HUD numbers differ from the state (%s)" % what)
	for id in c.hazards:
		if not b3.hz.has(id):
			errors += 1
			printerr("hazard %d not shown (%s)" % [id, what])
	for id in b3.hz:
		if not c.hazards.has(id):
			errors += 1
			printerr("hazard %d still shown (%s)" % [id, what])
	if b3._sig != "" and b3.board_sig(c.run.board) != b3._sig:
		errors += 1
		printerr("the ring shown is out of date (%s)" % what)

func _settled(s) -> void:
	var guard := 0
	while s.playing and guard < 4000:
		guard += 1
		await process_frame
	await process_frame

func _run() -> void:
	var actions := 0
	var plan := [[11, ""], [12, "Shover"], [13, "Warden"], [14, "Hexer"], [15, "Slime"], [16, "Brute"],
		[17, "Ice Spider"], [18, "Frost Wolf"], [19, "Snowman"], [20, "Mammoth"], [21, "Frost Dragon"]]
	var args := OS.get_cmdline_user_args()
	if "--part" in args:
		plan = [plan[int(args[args.find("--part") + 1])]]
	for p in plan:
		var sd: int = p[0]
		main.start_run(str(sd), "knight", "frozen" if sd > 16 else "rampart")
		if p[1] != "":
			main.run.hp = 200
			main.run.max_hp = 200
			main.run.board.fill(main.run.board.id_at(9), "A")   # an Attack set, so its bonus plays too
			main.run.board.build_tower(main.run.board.id_at(6), "banner")
			main.run.board.build_tower(main.run.board.id_at(12), "battery")
			if sd % 2 == 1:   # every other fight: the Wizard Tower, Oil Cauldron, Dragon Roost and Ballista
				for k in 3:
					main.run.board.entries[6 + 6 * k]["type"] = ["wizard", "cauldron", "roost"][k]
				main.run.board.set_space(main.run.board.id_at(9), "L")
				main.run.charge = 2
			if sd in [12, 14, 15]:   # the milestone towers
				for k in 3:
					main.run.board.entries[6 + 6 * k]["type"] = {12: ["catapult", "storm", "roost"], 14: ["frost", "storm", "catapult"],
						15: ["portal", "frost", "catapult"]}[sd][k]
			main.run._start_fight(p[1])
			if p[1] in ["Slime", "Brute"] or sd > 16:   # long enough for their own moves to play
				main.run.combat.enemy_hp = 70
				main.run.combat.enemy_max = 70
			main.refresh()
		var guard := 0
		while main.run.phase != "victory" and main.run.phase != "defeat" and guard < 600 and actions < 700:
			guard += 1
			var r: RunState = main.run
			var s = main.screen
			match r.phase:
				"map":
					if p[1] != "":
						break   # a set-up fight: done once it ends
					r.map_move(r.map_targets()[-1]); main.refresh()
				"rest":
					r.continue_after_rest(); main.refresh()
				"fight":
					var c: Combat = r.combat
					for e in c.events:
						kinds[e["t"]] = true
					await _settled(s)
					_check(s, "before %s" % c.phase)
					actions += 1
					if c.phase == "roll":
						s._on_roll()
					elif c.phase == "pick" and c.can_reroll() and actions % 3 == 0:
						s._on_reroll()   # the Reroll button: the die tumbles again
					elif c.phase == "pick":
						# alternate: click a die, or click a target space
						var t: Dictionary = s._targets()
						var ev_i: int = r.board.index_of(c.event_id)
						if t.has(ev_i):
							_click(s, s.screen_pos_of(ev_i))   # take the event space: cards
						elif actions % 2 == 0 and c.dice.size() > 0:
							_click(s, s.b3.die_screen(0))
						elif not t.is_empty():
							_click(s, s.screen_pos_of(t.keys()[0]))
						if c.phase == "pick" and not s.playing:
							c.play(c.options()[0]); main.refresh()
					elif c.phase == "win_pick":
						if sd % 3 == 0:
							s._on_skip()
						else:
							s._on_card(c.offer[actions % 3])
							_click(s, s.screen_pos_of(r.board.index_of(WinPick.targets(r.board)[0])))
					elif c.phase == "reward":
						var rw: String = "swap" if "swap" in c.offer else c.offer[actions % c.offer.size()]
						s._on_card(rw)
						var tid: int = LevelUp.targets(rw, r.board, r.board.player_id)[0]
						_click(s, s.screen_pos_of(r.board.index_of(tid)))
						if rw == "swap":
							_click(s, s.screen_pos_of(r.board.index_of(LevelUp.swap_partners(r.board, tid)[0])))
					elif c.phase == "forge":
						_click(s, s.screen_pos_of(r.board.index_of(LevelUp.targets("upgrade", r.board)[0])))
					else:
						s._on_continue()
			await process_frame
	var ks: Array = kinds.keys()
	ks.sort()
	print("playback smoke: %d fight actions, %d check errors" % [actions, errors])
	print("event kinds played: ", ks)
	quit(0 if errors == 0 else 1)
