extends "res://scripts/shot_level_up.gd"
## godot --headless --path . --script res://scripts/shot_gun_upgrades.gd
## Shots of the Recruit cards and the upgraded guns go in docs/shots/018/. Same CPU painting as
## shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/018"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: both Recruit cards and the Upgrade side by side (a real offer has one of the three)
	_level_up(["recruit_archer", "recruit_cannon", "upgrade"])
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("recruit_archer")
	await _shot("01-recruit-cards")
	# 02: in a fight: Cannon+, Archer+, Ballista+ and Field Kitchen+ on the left, the plain ones on the right
	var c := _fight_run(5, "Brute", 1)
	var b: Board = main.run.board
	for k in 4:
		var type: String = ["K", "R", "L", "H"][k]
		b.set_space(b.id_at(7 + k), type, true)
		b.set_space(b.id_at(13 + k), type)
	b.player_id = b.id_at(5)
	c.event_id = b.id_at(2)
	c.run.charge = 0
	c.phase = "pick"
	c.dice = [2, 3]
	c.rerolled = true
	main.refresh()
	await _shot("02-fight")
	quit(0)
