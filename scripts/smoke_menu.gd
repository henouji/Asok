extends SceneTree
## godot --headless --path . --script res://scripts/smoke_menu.gd
## The main menu and the pause menu with real key presses and clicks: pausing stops a fight in the
## middle of its playback, leaving loses nothing, and a new run asks before it ends the saved one.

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

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev, true)
	await _wait(0.1)

func _button(label: String) -> Button:
	var found: Button = null
	for b in main.find_children("*", "Button", true, false):
		if (b.text == label or (b is ToyButton and b.glyphs == label)) and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			found = b   # the last one is on top
	return found

func _click(label: String) -> void:
	var b := _button(label)
	if b == null:
		_check(false, "there is a button %s" % label)
		return
	var at := b.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		root.push_input(ev, true)
	await _wait(0.1)

func _overlays() -> int:
	return main.find_children("*", "", true, false).filter(func(n): return n is Overlay and not n.is_queued_for_deletion()).size()

func _run() -> void:
	await _wait(0.2)
	_check(main.kind == "start" and _button("Continue") == null and not main.menu_button.visible, "no run: no Continue, no menu button")
	await _wait(12.0)   # the siege: more than one monster falls
	_check(main.screen._foe >= 1 and main.screen.b3.knight_i > 0, "the siege plays: monster %d, knight at %d" % [main.screen._foe, main.screen.b3.knight_i])
	for p in ["How to play", "Options"]:
		await _click(p)
		_check(_overlays() == 1, p + " opens")
		await _key(KEY_ENTER)
		_check(_overlays() == 1, "Enter does not press the button behind it")
		await _key(KEY_ESCAPE)
		_check(_overlays() == 0, "Esc closes it")
	main.screen.field.text = "7"
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_check(main.kind == "map" and main.run.seed_value == 7, "arrow and Enter start a run with the typed seed")
	# a fight, stopped in the middle of its playback
	main.run.map_move(main.run.map_targets()[0])
	main.refresh()
	await _wait(0.5)
	main.screen._on_roll()
	await _wait(1.5)
	main.run.combat.play(main.run.combat.options()[0])
	main.refresh()
	await _wait(0.1)
	_check(main.screen.playing, "the move is playing back")
	await _key(KEY_ESCAPE)
	var left: int = main.run.combat.events.size()
	var knight: Vector3 = main.screen.b3.knight.position
	await _wait(1.0)
	_check(paused and left > 0 and main.run.combat.events.size() == left and main.screen.b3.knight.position == knight, "Esc pauses it: %d events wait" % left)
	await _click("Options")
	_check(_overlays() == 2, "options over the pause menu")
	await _key(KEY_ESCAPE)
	_check(_overlays() == 1 and paused, "Esc closes only the options")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(not paused and _overlays() == 0 and main.run.combat.events.size() < left, "Esc again goes on")
	# leave in the middle, come back to the same fight
	await _click("{menu}")
	_check(paused, "the menu button pauses too")
	var hp: int = main.run.hp
	var foe: int = main.run.combat.enemy_hp
	await _click("Main menu")
	_check(main.kind == "start" and not paused and _button("Continue") != null, "back at the main menu, with Continue")
	await _wait(2.0)
	await _click("New run")
	_check(main.kind == "start" and _overlays() == 1, "a new run asks first")
	await _click("Back")
	await _click("Continue")
	_check(main.kind == "fight" and main.run.hp == hp and main.run.combat.enemy_hp == foe, "Continue: the same fight")
	await _wait(0.5)
	main.show_start()
	await _wait(0.2)
	await _click("New run")
	await _click("Start")
	_check(main.kind == "map" and main.run.fights_won == 0 and main.run.combat == null, "a new run, once confirmed")
	# the first win unlocks the witch and the Frozen Keep, and the next run can have both
	main.run.phase = "victory"
	main.refresh()
	await _wait(2.0)
	_check(_overlays() == 1 and main.run.unlocked == ["witch", "frozen"], "the first win says what it unlocked")
	await _click("Got it")
	_check(_overlays() == 1, "one after the other")
	await _click("Got it")
	await _click("Play again")
	var card: Array = main.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("hero", "") == "witch")
	_check(card.size() == 1, "she is on the New run panel")
	if card.size() == 1:
		card[0].pressed.emit()
	var place: Array = main.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("world", "") == "frozen")
	_check(place.size() == 1, "and so is the Keep")
	if place.size() == 1:
		place[0].pressed.emit()
	await _click("Start")
	_check(main.kind == "map" and main.run.hero == "witch" and main.run.world == "frozen" and main.run.hp == Balance.WITCH_HP, "a run with the witch")
	main.run._start_fight("Brute")
	main.refresh()
	await _wait(0.5)
	await _click(main.screen.dyn[0].glyphs)   # her throw button
	_check(main.screen.throwing, "the throw button asks where")
	await _key(KEY_ESCAPE)
	_check(not main.screen.throwing and not paused and main.run.charge == Balance.WITCH_START_CHARGE, "Esc keeps the keg")
	SaveFile.clear()
	print("menu: %d wrong" % bad)
	quit(1 if bad > 0 else 0)
