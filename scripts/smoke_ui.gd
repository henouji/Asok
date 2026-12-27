extends SceneTree
## Plays whole runs through the real screens (no mouse; calls the same handlers). Headless ok.
var main
var ghost_checks := 0
var ghost_bad := 0
var wins := 0
var swaps := 0
var swap_bad := 0
var resumed := 0
var resume_bad := 0
var thrown := 0
var buttons := 0
var button_bad := 0
var views := 0
var covered := 0
var keg_bad := 0

## A left click, the way the mouse would.
func _click_at(p: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = p
	return ev

## No space of the wall lies under a button.
func _check_clear(s) -> void:
	var view: IsoCam = s.b3.view_goal()
	views += 1
	for b in s.dyn:
		for i in main.run.board.size():
			if Rect2(b.position, b.size).has_point(view.project(s.b3.space_top(i))):
				covered += 1
				printerr("a button covers space %d of %d" % [i, main.run.board.size()])

func _init() -> void:
	preload("res://scenes/fight_screen.gd").instant = true
	SaveFile.on = true
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _run() -> void:
	var finished := 0
	for sd in [1, 2, 3, 4, 5, 6]:
		main.start_run(str(sd), "witch" if sd % 2 == 0 else "knight")
		main.run.unlocks_at_start = Milestones.ids()
		if sd <= 2:   # the milestone towers from the first fight on
			var mb: Board = main.run.board
			for k in 3:
				mb.build_tower(mb.id_at(6 + 6 * k), [["catapult", "storm", "frost"], ["storm", "portal", "catapult"]][sd - 1][k])
		if sd > 2:   # the new towers from the first fight on
			var tb: Board = main.run.board
			tb.build_tower(tb.id_at(6), "battery" if sd % 2 == 0 else "banner")
			tb.build_tower(tb.id_at(12), ["wizard", "cauldron", "roost"][sd % 3])
			tb.build_tower(tb.id_at(18), "banner")
			tb.set_space(tb.id_at(11), "L")
		var guard := 0
		while main.run.phase != "victory" and main.run.phase != "defeat" and guard < 3000:
			guard += 1
			if guard % 11 == 0:   # close the game and go on with the saved run
				var was: String = main.run.phase
				var hp: int = main.run.hp
				main.show_start()
				main.continue_run()
				resumed += 1
				if main.run == null or main.run.phase != was or main.run.hp != hp:
					resume_bad += 1
					printerr("continue went wrong in %s" % was)
					break
			var r: RunState = main.run
			var s = main.screen
			match r.phase:
				"map":
					r.map_move(r.map_targets()[0]); main.refresh()
				"rest":
					r.continue_after_rest(); main.refresh()
				"fight":
					var c: Combat = r.combat
					if c.phase in ["roll", "pick"]:
						_check_clear(s)
					if c.can_throw() and guard % 2 == 0:   # the witch: the button, then a space
						s._on_throw()
						var had := c.kegs.size()
						var on: int = c.keg_targets()[guard % c.keg_targets().size()]
						s._gui_input(_click_at(s.screen_pos_of(r.board.index_of(on))))
						thrown += 1
						if c.kegs.size() != had + 1 or s.throwing:
							keg_bad += 1
							printerr("throwing a keg at index %d went wrong" % r.board.index_of(on))
							s.throwing = false
						continue
					if c.phase == "roll": s._on_roll()
					elif c.phase == "pick":
						var pick: Dictionary = c.options()[0]
						if c.can_reroll() and guard % 3 == 0: s._on_reroll()
						for o in c.options():
							if r.board.entry(o["target"])["type"] == "A": pick = o
						# the ghost preview must match what the move really does (cards aside)
						var g: Dictionary = s._ghost(pick)
						var foe := c.enemy_hp
						if pick["nudge"] == 0:   # its button must lead where the board says
							var land: int = c.preview(pick["steps"])["landed"]
							var btns: Array = s.dyn.filter(func(b): return b is ChoiceButton and b.get_meta("i") == land)
							if btns.size() != 1 or not s._targets().has(land):
								button_bad += 1
								printerr("%d buttons for a %d" % [btns.size(), pick["steps"]])
							elif guard % 5 == 0:   # by the button (it plays the events too, so no ghost check)
								var from := r.board.player_index()
								var dice := c.dice.duplicate()
								btns[0].pressed.emit()
								buttons += 1
								if r.board.player_index() == from and c.phase == "pick" and c.dice == dice:
									button_bad += 1
									printerr("the button did nothing")
								continue
						c.play(pick)
						var drew := false
						for e in c.events:
							if e["t"] == "card": drew = true
							if e["t"] == "hit_enemy" and e["src"] == "burn": foe -= e["dmg"]
						if not drew and c.phase not in ["won", "lost", "forge"]:
							ghost_checks += 1
							# the enemy acts after the move: a shove onto a trap counts too
							if g["hp"] != r.hp or g["charge"] != r.charge or g["max_hp"] != r.max_hp or g["tokens"] != r.tokens or g["block"] != r.block or g["dealt"] != foe - c.enemy_hp:
								ghost_bad += 1
								printerr("ghost %s, real hp %d/%d charge %d tokens %d block %d dealt %d" % [g, r.hp, r.max_hp, r.charge, r.tokens, r.block, foe - c.enemy_hp])
						main.refresh()
					elif c.phase == "win_pick":
						wins += 1
						if wins % 4 == 0:   # skip some, take the rest
							s._on_skip()
						else:
							s._on_card(c.offer[wins % 3])
							s._gui_input(_click_at(s.screen_pos_of(r.board.index_of(WinPick.targets(r.board)[0]))))
					elif c.phase == "reward":
						if c.tower_due and guard % 2 == 0:
							s._on_skip()
							continue
						var rw: String = "swap" if "swap" in c.offer else c.offer[guard % c.offer.size()]
						s._on_card(rw)
						var tid: int = LevelUp.targets(rw, r.board, r.board.player_id)[0]
						if rw == "swap":
							swaps += 1
							var was: Array = r.board.entries.duplicate(true)
							for k in 3:   # pick the first space, take it back, pick it again
								s._gui_input(_click_at(s.screen_pos_of(r.board.index_of(tid))))
								if s.swap_first != (-1 if k == 1 else tid) or r.board.entries != was:
									swap_bad += 1
									printerr("swap click %d: first is %d" % [k, s.swap_first])
							tid = LevelUp.swap_partners(r.board, tid)[0]
						s._gui_input(_click_at(s.screen_pos_of(r.board.index_of(tid))))
					elif c.phase == "forge":
						c.choose_forge(LevelUp.targets("upgrade", r.board)[0]); main.refresh()
					else: s._on_continue()
			if guard % 7 == 0:
				await process_frame
		if main.run.phase in ["victory", "defeat"]:
			finished += 1
		await process_frame
	print("smoke: %d/6 runs reached an end screen" % finished)
	print("ghost preview: %d moves checked, %d wrong" % [ghost_checks, ghost_bad])
	print("new spaces after wins: %d offered" % wins)
	print("swaps: %d picked with an undo first, %d wrong" % [swaps, swap_bad])
	print("continue: %d times, %d wrong" % [resumed, resume_bad])
	print("kegs: %d thrown, %d wrong" % [thrown, keg_bad])
	print("choice buttons: %d pressed, %d wrong" % [buttons, button_bad])
	print("buttons beside the wall: %d views, %d spaces covered" % [views, covered])
	SaveFile.clear()
	quit(0 if views > 0 and covered == 0 and buttons > 0 and button_bad == 0 and thrown > 0 and keg_bad == 0 and resume_bad == 0 and finished == 6 and wins > 0 and swaps > 0 and swap_bad == 0 and ghost_bad == 0 else 1)
