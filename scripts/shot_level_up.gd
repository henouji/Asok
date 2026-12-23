extends "res://scripts/shot_win_pick.gd"
## godot --headless --path . --script res://scripts/shot_level_up.gd
## Shots for the level-up cards (Upgrade, Rearrange, Tower) go in docs/shots/010/. Same CPU painting
## as shot_screens.gd.

func _init() -> void:
	super()
	DIR = "res://docs/shots/010"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 01: the three cards
	_level_up(["upgrade", "swap", "corner_forge"])
	main.screen.reward_t = 1.0
	main.screen._on_card_hover("swap")
	await _shot("01-cards")
	# 02: Swap, the first space
	var b: Board = main.run.board
	main.screen._on_card("swap")
	main.screen.fly_t = 9.0
	await _shot("02-swap-first")
	# 03: Swap, the second: gold where it makes a set
	main.screen.swap_first = b.id_at(1)
	main.screen._rebuild_buttons()
	main.screen._update_frames()
	await _shot("03-swap-second")
	# 04: no empty corner left: a Forge replaces a Shrine
	_level_up(["upgrade", "expand", "corner_forge"], ["shrine", "forge", "shrine"])
	main.screen._on_card("corner_forge")
	main.screen.fly_t = 9.0
	await _shot("04-replace-tower")
	quit(0)

func _level_up(cards: Array, towers: Array = []) -> void:
	var c := _won_fight()
	var b: Board = main.run.board
	for piece in towers:
		b.build_tower(b.empty_corner_ids()[0], piece)
	c.skip_win_pick()
	main.run.finish_fight()
	c.offer = cards
	main.refresh()
