extends "res://scripts/shot_screens.gd"
## godot --headless --path . --script res://scripts/shot_win_pick.gd
## Shots for the new space after a win go in docs/shots/008/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	DIR = "res://docs/shots/008"
	preload("res://scenes/map_screen.gd").instant = true
	super()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: the map: each Fight shows the kind of space it promises; one is hovered
	main.start_run("5")
	var r: RunState = main.run
	var kinds := ["A", "D", "C", "B"]
	var k := 0
	for e in r.map.nodes:   # all four kinds in one shot
		if e["type"] == "fight":
			e["kind"] = kinds[k % 4]
			k += 1
	main.screen.b3._sig = ""   # draw the changed kinds
	main.refresh()
	main.screen.b3.hover = r.map_targets()[0]
	await _shot("01-map-kinds")
	# 02: a won fight with a level banked: the new space first, a card hovered
	var c := _won_fight()
	c.offer = ["A+", "K", "D"]
	main.screen._rebuild_buttons()
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("K")
	await _shot("02-pick")
	# 03: placing it on a plot
	main.screen._on_card("A+")
	main.screen.fly_t = 9.0
	await _shot("03-place")
	# 04: only two plots left: it replaces a space
	c = _won_fight()
	var b: Board = main.run.board
	while b.can_lose_plot():
		b.fill(b.plot_ids()[0], ["R", "H", "A"][b.plot_ids().size() % 3])
	c.offer = ["C", "X", "A"]
	main.refresh()
	main.screen._on_card("X")
	main.screen.fly_t = 9.0
	await _shot("04-replace")
	quit(0)

func _won_fight() -> Combat:
	var c := _fight_run(5, "Brute", 1)
	c.enemy_hp = 0
	c.phase = "won"
	c.banked = 1
	c.log = "Brute is defeated!"
	main.refresh()
	main.screen._on_continue()
	return c
