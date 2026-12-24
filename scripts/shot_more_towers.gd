extends "res://scripts/shot_level_up.gd"
## godot --headless --path . --script res://scripts/shot_more_towers.gd
## Shots of the Wizard Tower, Oil Cauldron, Dragon Roost and Ballista go in docs/shots/012/. Same CPU
## painting as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/012"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: the three tower cards side by side (a real offer has one Tower card)
	_level_up(["corner_wizard", "corner_cauldron", "corner_roost"])
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("corner_wizard")
	await _shot("01-tower-cards")
	# 02: the Ballista among the new spaces after a win
	var w := _won_fight()
	w.offer = ["L", "A", "C"]
	main.screen._rebuild_buttons()
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("L")
	await _shot("02-ballista-card")
	# 03: in a fight with all four built, the monster on fire
	var c := _fight_run(5, "Brute", 1)
	var b: Board = main.run.board
	b.build_tower(b.id_at(6), "wizard")
	b.build_tower(b.id_at(12), "cauldron")
	b.build_tower(b.id_at(18), "roost")
	b.set_space(b.id_at(9), "L")
	b.player_id = b.id_at(5)
	c.burn = 2
	c.event_id = b.id_at(2)
	c.run.charge = 2
	c.phase = "pick"
	c.dice = [4, 1]
	c.rerolled = true
	main.refresh()
	await _shot("03-fight")
	quit(0)
