extends SceneTree
## godot --headless --path . --script res://scripts/shot_screens.gd
## Shots for brief 003 go in docs/shots/003/. This machine has no display and no GPU, so the 3D
## view is painted on the CPU by VoxPaint (same models, same layout, same camera maths; flat face
## shading, no real light or shadows), then the screen's own HUD is painted on top by Pnt.
## Buttons, the seed field and the checkbox are drawn as toy boxes.

var main
const DIR := "res://docs/shots/003"

func _init() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	preload("res://scenes/fight_screen.gd").instant = true
	_run.call_deferred()

func _shot(name: String) -> void:
	for k in 3:
		await process_frame
	var img := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	img.fill(UI.BG)
	var scr: Control = main.screen
	if main.kind == "fight":
		scr.b3.paint(img)
	Pnt.img = img
	scr._draw()
	Pnt.img = null
	if main.kind == "start":
		scr.paint_knight(img)
	Pnt.img = img
	for ch in scr.get_children():
		if not (ch is Control) or not ch.visible or ch.is_queued_for_deletion() or ch is SubViewportContainer:
			continue
		var r := Rect2(ch.position, ch.size)
		if ch is CheckBox:
			UI.panel(scr, r, UI.PANEL, 14)
			var bx := Rect2(r.position + Vector2(12, r.size.y / 2.0 - 11), Vector2(22, 22))
			Pnt.rrect(scr, bx, 5, UI.EDGE)
			Pnt.rrect(scr, bx.grow(-3), 3, UI.GOOD if ch.button_pressed else Color.WHITE)
			UI.text(scr, ch.text, r.position + Vector2(44, r.size.y / 2.0 - 13), 18, UI.TEXT)
		elif ch is Button:
			var fill := UI.GOLD
			var sb = ch.get_theme_stylebox("normal")
			if sb is StyleBoxFlat:
				fill = sb.bg_color
			UI.panel(scr, r, fill, 16)
			var fs: int = ch.get_theme_font_size("font_size")
			if ch.alignment == HORIZONTAL_ALIGNMENT_LEFT:
				var lines: PackedStringArray = ch.text.split("\n")
				var x: float = r.position.x + (sb.content_margin_left if sb is StyleBoxFlat else 12)
				var y: float = r.get_center().y - lines.size() * (fs + 6) / 2.0
				for k in lines.size():
					UI.text(scr, lines[k], Vector2(x, y + k * (fs + 6)), fs if k == 0 else fs - 2, UI.TEXT if k == 0 else UI.DIM)
			else:
				UI.text_c(scr, ch.text, r.get_center(), fs, UI.TEXT)
		elif ch is LineEdit:
			UI.panel(scr, r, UI.PANEL, 14)
			UI.text(scr, ch.text if ch.text != "" else ch.placeholder_text, r.position + Vector2(14, 10), 22, UI.TEXT if ch.text != "" else UI.DIM)
	# the fight screen's reward icons go over the cards
	if main.kind == "fight" and scr.c != null and scr.c.phase == "reward":
		for b in scr.dyn:
			if b.has_meta("reward"):
				scr._reward_icon(b.position + Vector2(28, b.size.y / 2.0), b.get_meta("reward"))
	Pnt.img = null
	DirAccess.make_dir_recursive_absolute(DIR)
	img.save_png("%s/%s.png" % [DIR, name])
	print("saved ", name)

func _fight_run(seed_in: int, enemy: String, cleared: int = 0) -> Combat:
	main.start_run(str(seed_in))
	var r: RunState = main.run
	r.fights_won = cleared
	r._start_fight(enemy)
	main.refresh()
	return r.combat

func _hz(c: Combat, i: int, kind: String, extra: int = 0) -> void:
	var id := c.run.board.id_at(i)
	c.hazards[id] = Enemies.new_hazard(kind)
	c.hazards[id]["pass"] += extra * Balance.STRENGTHEN_PASS
	c.hazards[id]["land"] += extra * Balance.STRENGTHEN_LAND

func _run() -> void:
	main.show_start()
	await _shot("01-start")
	# 02: a fight with several hazards (one strengthened), the intent frame, the event space
	var c := _fight_run(123, "Hexer", 2)
	var b: Board = main.run.board
	_hz(c, 2, "spikes")
	_hz(c, 9, "spikes", 1)
	_hz(c, 13, "rot")
	_hz(c, 20, "ooze")
	b.upgrade(b.id_at(1))
	b.upgrade(b.id_at(8))
	b.player_id = b.id_at(7)
	c.move_index = 0
	c.target_id = b.id_at(11)
	c.event_id = b.id_at(16)
	c.lock[b.id_at(19)] = 2
	c.banked = 1
	main.run.level = 2
	main.run.charge = 1
	main.run.block = 6
	main.run.hp = 24
	c.turns = 4
	c.log = "Attack: 7 damage (0 Charge). Hexer: builds Rot 0/4."
	main.refresh()
	await _shot("02-fight-hazards-intent")
	# 03: the dice settled, with targets and damage labels (one nudged)
	c.dice = [3, 5]
	c.phase = "pick"
	main.run.charge = 2
	main.refresh()
	await _shot("03-dice-damage-preview")
	# 04: an event card drawn (Draw Two -> Surge, Patch)
	c = _fight_run(77, "Slime", 1)
	b = main.run.board
	_hz(c, 5, "spikes")
	_hz(c, 17, "spikes")
	main.run.event_deck = ["patch", "surge", "draw_two"]
	main.run.hp = 18
	b.player_id = b.id_at(1)
	c.event_id = b.id_at(3)
	c.dice = [2, 6]
	c.phase = "pick"
	c.play(c.route_to(3))
	main.refresh()
	await _shot("04-event-card")
	# 05: the Warden, a Wall that stops the 6, Big Spikes, a lock
	c = _fight_run(31, "Warden", 4)
	b = main.run.board
	_hz(c, 9, "wall")
	_hz(c, 11, "big_spikes")
	_hz(c, 5, "spikes")
	b.player_id = b.id_at(4)
	c.move_index = 2
	c.target_id = b.id_at(13)
	c.event_id = b.id_at(19)
	c.lock[b.id_at(10)] = 2
	c.log = "Warden: builds Wall."
	c.dice = [3, 6]
	c.phase = "pick"
	main.refresh()
	await _shot("05-wall-boss")
	# 06-07: rewards after a fight, then a space being placed
	c = _fight_run(5, "Brute", 1)
	b = main.run.board
	_hz(c, 2, "big_spikes")
	c.banked = 2
	main.run.level = 3
	c.enemy_hp = 1
	b.player_id = b.id_at(22)
	c.dice = [3, 3]
	c.phase = "pick"
	c.play(c.options()[0])   # passes Start (3rd banked level) and lands the killing Attack
	main.refresh()
	await _shot("06-won-before-rewards")
	main.screen._on_continue()
	if "fill_A" in c.offer:
		main.screen._on_card("fill_A")
	else:
		main.screen._on_card(c.offer[0])
	await _shot("07-rewards-place")
	# 08: a grown board (Expand x2, upgrades, a Shrine and a Forge): the camera zooms out
	c = _fight_run(9, "Shover", 3)
	b = main.run.board
	b.insert_after(b.id_at(3), "P")
	b.insert_after(b.id_at(9), "A")
	b.upgrade(b.id_at(1))
	b.upgrade(b.id_at(4))
	b.upgrade(b.id_at(10))
	b.install_corner(b.empty_corner_ids()[0], "shrine")
	b.install_corner(b.empty_corner_ids()[0], "forge")
	b.player_id = b.id_at(12)
	_hz(c, 15, "spikes", 2)
	c.target_id = b.id_at(2)
	c.event_id = b.id_at(21)
	main.refresh()
	await _shot("08-grown-board")
	# 09: the map
	main.start_run("5")
	main.run.map_roll()
	main.refresh()
	await _shot("09-map")
	# 10, 11: victory, defeat
	main.start_run("5")
	main.run.fights_won = 6
	main.run.level = 7
	main.run.turns = 44
	main.run.phase = "victory"
	main.refresh()
	await _shot("10-victory")
	main.start_run("5")
	main.run.fights_won = 3
	main.run.level = 4
	main.run.turns = 27
	main.run.death_enemy = "Brute"
	main.run.phase = "defeat"
	main.refresh()
	await _shot("11-defeat")
	quit(0)
