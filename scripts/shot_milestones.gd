extends SceneTree
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://scripts/shot_milestones.gd
## Real shots (they need a display, not --headless) of the Catapult, Frost Tower, Storm Spire and Portal and of
## the Unlocks panel, in docs/shots/025/.

const DIR := "res://docs/shots/025"
var main

func _init() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _shot(name: String, sec: float = 0.5) -> void:
	await create_timer(sec).timeout
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [DIR, name])
	print("saved ", name)

func _fight(towers: Array, traps: Dictionary, at: int) -> Combat:
	main.start_run("5")
	main.run._start_fight("Brute")
	var c: Combat = main.run.combat
	var b: Board = main.run.board
	for k in 3:
		b.build_tower(b.id_at(6 + 6 * k), towers[k])
	for i in traps:
		c.hazards[b.id_at(i)] = Enemies.new_hazard(traps[i])
	b.player_id = b.id_at(at)
	c.event_id = b.id_at(3)
	c.enemy_hp = 60
	c.enemy_max = 60
	return c

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for id in ["tower_frost", "tower_storm"]:
		Unlocks.grant(id)
	main.show_start()
	await _shot("01-menu", 1.0)
	main.screen.add_child(UnlocksPanel.new())
	await _shot("02-unlocks")
	# 03: the cards, three at a time to see them all
	var c := _fight(["empty", "empty", "empty"], {}, 0)
	c.phase = "reward"
	c.banked = 1
	c.offer = ["corner_catapult", "corner_frost", "corner_storm"]
	main.refresh()
	await _shot("03-cards", 1.5)
	c.offer = ["upgrade", "swap", "corner_portal"]
	main.screen._rebuild_buttons()
	main.screen._on_card_hover("corner_portal")
	await _shot("04-portal-card", 1.0)
	# 05, 06: in a fight
	c = _fight(["catapult", "storm", "frost"], {5: "spikes", 9: "big_spikes", 11: "wall", 13: "rot", 20: "spikes"}, 4)
	c.frozen = 1
	c.phase = "pick"
	c.dice = [2, 5]
	c.rerolled = true
	main.refresh()
	main.screen._settle()
	await _shot("05-fight", 1.5)
	c = _fight(["frost", "portal", "storm"], {9: "spikes", 13: "spikes"}, 10)
	c.phase = "pick"
	c.dice = [2]
	main.refresh()
	main.screen._settle()
	main.screen.hover = 12
	await _shot("06-portal", 1.5)
	# 07: a milestone met by the winning hit
	Unlocks._have = {}
	c = _fight(["empty", "empty", "empty"], {}, 0)
	c.enemy_hp = 1
	c.phase = "pick"
	c.dice = [1]
	main.refresh()
	main.screen._settle()
	c.play(c.options()[0])
	main.refresh()
	for k in 600:
		await process_frame
		if main.screen.floaters.any(func(f): return "unlocked" in f["s"]):
			break
	await _shot("07-unlocked", 0.3)
	quit()
