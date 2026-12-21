extends SceneTree
## godot --headless --path . --script res://scripts/shot_screens.gd
## Shots for brief 002 go in docs/shots/002/. This machine has no display, so each shot is painted
## on the CPU by Pnt (scenes/paint.gd) from the same draw code; buttons are drawn as plain boxes.

var main
const DIR := "res://docs/shots/002"

func _init() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	_run.call_deferred()

func _shot(name: String) -> void:
	await process_frame
	var img := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	img.fill(UI.BG)
	Pnt.img = img
	var scr: Control = main.screen
	scr._draw()
	var f := ThemeDB.fallback_font
	for ch in scr.get_children():
		if not (ch is Control) or not ch.visible or ch.is_queued_for_deletion():
			continue
		var r := Rect2(ch.position, ch.size)
		if ch is Button:
			Pnt.rect(scr, r, Color(0.21, 0.22, 0.27))
			Pnt.rect(scr, r, Color(0.38, 0.4, 0.46), false, 2.0)
			var fc: Color = ch.get_theme_color("font_color") if ch.has_theme_color_override("font_color") else UI.TEXT
			UI.text_c(scr, ch.text, r.get_center(), 20, fc)
		elif ch is LineEdit:
			Pnt.rect(scr, r, Color(0.08, 0.08, 0.1))
			Pnt.rect(scr, r, Color(0.38, 0.4, 0.46), false, 2.0)
			UI.text(scr, ch.text if ch.text != "" else ch.placeholder_text, r.position + Vector2(10, 8), 22, UI.TEXT if ch.text != "" else UI.DIM)
	Pnt.img = null
	DirAccess.make_dir_recursive_absolute(DIR)
	img.save_png("%s/%s.png" % [DIR, name])
	print("saved ", name, " ", img.get_size())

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
	await _shot("01-start")
	# 02: several hazards (one strengthened), intent highlight, primed marks, event space, banked level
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
	c.banked = 1
	main.run.level = 2
	main.run.charge = 1
	main.run.hp = 24
	c.turns = 4
	c.log = "Attack: 7 damage (0 Charge). Hexer: builds Rot 0/4."
	main.refresh()
	await _shot("02-fight-hazards-intent")
	# 03: dice targets with damage previews (and a nudge)
	c.dice = [3, 5]
	c.phase = "pick"
	main.run.charge = 2
	main.refresh()
	await _shot("03-dice-damage-preview")
	# 04: event card drawn (Draw Two -> Surge, Patch)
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
	# 05: a Wall: the 6 would pass the Wall, so it stops there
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
	await _shot("05-wall")
	# 06: rewards after a fight (2 banked; one already picked)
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
	await _shot("07-rewards")
	# victory / defeat
	main.start_run("5")
	main.run.fights_won = 6
	main.run.level = 7
	main.run.turns = 44
	main.run.phase = "victory"
	main.refresh()
	await _shot("08-victory")
	main.start_run("5")
	main.run.fights_won = 3
	main.run.level = 4
	main.run.turns = 27
	main.run.death_enemy = "Brute"
	main.run.phase = "defeat"
	main.refresh()
	await _shot("09-defeat")
	quit(0)
