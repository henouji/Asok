extends "res://scripts/shot_level_up.gd"
## godot --headless --path . --script res://scripts/shot_towers.gd
## Shots of the Battery and Banner towers go in docs/shots/011/. Same CPU painting as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/011"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01, 02: the two cards; with the Banner's picked, the sets it would make
	_level_up(["upgrade", "swap", "corner_battery"])
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("corner_battery")
	await _shot("01-battery-card")
	_level_up(["upgrade", "swap", "corner_banner"])
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("corner_banner")
	await _shot("02-banner-card")
	main.screen._on_card("corner_banner")
	main.screen.fly_t = 9.0
	await _shot("03-banner-place")
	# 04: in a fight, both towers built, the Banner's effect ready
	var c := _fight_run(5, "Brute", 1)
	var b: Board = main.run.board
	b.build_tower(b.id_at(6), "banner")
	b.build_tower(b.id_at(12), "battery")
	b.player_id = b.id_at(6)
	c.banner_ready = true
	c.event_id = b.id_at(2)
	c.run.charge = 1
	c.phase = "pick"
	c.dice = [6, 1]
	c.rerolled = true
	main.refresh()
	await _shot("04-fight")
	quit(0)
