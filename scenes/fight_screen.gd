extends Control
## Fight: the 3D voxel rampart (Board3D, in a SubViewport) with the toy HUD drawn over it.
## The rules are instant; after every action the screen plays combat.events back in order
## (marching, hits, builds...), then shows the state as it is. Click or Space during playback
## runs the rest 4x faster. Input is taken again the moment playback ends.

var main
var run: RunState
var c: Combat
var vpc: SubViewportContainer
var vp: SubViewport
var b3: Board3D
var dyn: Array = []
var chosen := ""                # reward picked, waiting for a space
var last_key := ""
var playing := false
var speed := 1.0
var hover := -1
var shown := {}                 # what the HUD shows (follows the events during playback)
var shown_intent := ""
var shown_target := -1
var cards_shown: Array = []
var floaters: Array = []
var flash := 0.0                # red edge flash when you are hit
var bar_trail := {"you": 1.0, "enemy": 1.0}
var bar_shake := {"you": 0.0, "enemy": 0.0}
var card_t := 9.0
var placed_id := -1             # entry just changed by a reward (gets a sparkle)

## Shots and the smoke test: no animation, events applied at once.
static var instant := false

const RIGHT := Rect2(994, 16, 270, 282)
const CARDS := Rect2(994, 312, 270, 300)
const ROLL := Rect2(24, 634, 200, 66)
const LOG := Rect2(246, 636, 724, 66)

func _ready() -> void:
	vpc = SubViewportContainer.new()
	vpc.stretch = true
	vpc.size = Vector2(1280, 720)
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vpc.show_behind_parent = true   # the 3D view goes under this screen's HUD drawing
	add_child(vpc)
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	vpc.add_child(vp)
	b3 = Board3D.new()
	b3.reduce_shake = Settings.reduce_shake
	b3.instant = instant
	vp.add_child(b3)
	c = run.combat
	if c != null:
		b3.set_enemy(c.enemy_name)
		b3.sync(c)
		_snap_shown()
	refresh()

func refresh() -> void:
	c = run.combat
	if c == null:
		return
	if c.phase != "reward" and c.phase != "forge":
		chosen = ""
	if not c.events.is_empty():
		if instant:
			_drain_instant()
		elif not playing:
			_play_events()
	if not playing:
		_settle()
	queue_redraw()

## Show the state as it is: 3D, HUD numbers, buttons.
func _settle() -> void:
	if c == null:
		return
	b3.sync(c)
	b3.idle()
	_snap_shown()
	_update_frames()
	_rebuild_buttons()
	if placed_id >= 0 and run.board.index_of(placed_id) >= 0:
		b3.burst(b3.space_top(run.board.index_of(placed_id)) + Vector3(0, 0.2, 0),
			[UI.GOLD, Color.WHITE, UI.GOOD], 14, 1.8)
	placed_id = -1

func _snap_shown() -> void:
	shown = {"hp": run.hp, "max_hp": run.max_hp, "block": run.block, "charge": run.charge,
		"enemy_hp": maxi(c.enemy_hp, 0), "banked": c.banked, "level": run.level}
	bar_trail["you"] = float(run.hp) / run.max_hp
	bar_trail["enemy"] = float(maxi(c.enemy_hp, 0)) / c.enemy_max
	shown_intent = c.intent_text()
	shown_target = c.target_id
	cards_shown = c.cards_this_turn.duplicate()

# ------------------------------------------------------------------ buttons

func _rebuild_buttons() -> void:
	var key := "%s|%s|%s|%d|%s" % [c.phase, str(c.offer), chosen, c.banked, playing]
	if key == last_key:
		return
	last_key = key
	for n in dyn:
		n.queue_free()
	dyn.clear()
	if playing:
		return
	match c.phase:
		"roll":
			dyn.append(UI.button(self, "Roll", ROLL, _on_roll))
		"won", "lost":
			var lab := "Continue"
			if c.phase == "won" and c.banked > 0 and not c.is_boss:
				lab = "Rewards (%d)" % c.banked
			dyn.append(UI.button(self, lab, ROLL, _on_continue))
		"reward":
			for i in c.offer.size():
				var r: String = c.offer[i]
				var b := UI.button(self, LevelUp.label(r), Rect2(CARDS.position.x, CARDS.position.y + 40 + i * 98, CARDS.size.x, 86), _on_card.bind(r))
				b.text = _card_title(r) + "\n" + _card_text(r)
				b.add_theme_font_size_override("font_size", 17)
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				var fill := UI.GOLD if r == chosen else UI.PANEL
				var sb := ToyTheme._box(fill)
				sb.content_margin_left = 54
				b.add_theme_stylebox_override("normal", sb)
				b.add_theme_stylebox_override("hover", ToyTheme._box(fill.lightened(0.3) if r != chosen else fill))
				b.set_meta("reward", r)
				dyn.append(b)

func _card_title(r: String) -> String:
	match r:
		"fill_A": return "Fill: Attack"
		"fill_D": return "Fill: Defend"
		"fill_C": return "Fill: Charge"
		"upgrade": return "Upgrade (+)"
		"expand": return "Expand"
		"demolish": return "Demolish"
		"corner_shrine": return "Corner: Shrine"
		"corner_forge": return "Corner: Forge"
	return LevelUp.label(r)

func _card_text(r: String) -> String:
	match r:
		"fill_A", "fill_D", "fill_C": return "Turn a plot into a space."
		"upgrade": return "A space gets its + tier."
		"expand": return "Add a new empty plot."
		"demolish": return "Remove a space or plot."
		"corner_shrine": return "Heals when passed / landed."
		"corner_forge": return "+Charge pass, upgrade land."
	return ""

func _on_roll() -> void:
	if playing or c.phase != "roll":
		return
	c.roll()
	main.refresh()

func _on_continue() -> void:
	if playing:
		return
	run.finish_fight()
	main.refresh()

func _on_card(r: String) -> void:
	if playing:
		return
	chosen = r
	last_key = ""
	_rebuild_buttons()
	_update_frames()
	queue_redraw()

# ------------------------------------------------------------------ targets and input

## board index where the move really stops (a Wall can stop it early) -> cheapest option
func _targets() -> Dictionary:
	var t := {}
	if c.phase == "pick" and not playing:
		for o in c.options():
			var land: int = c.preview(o["steps"])["landed"]
			var cur = t.get(land)
			if cur == null or o["cost"] < cur["cost"]:
				t[land] = o
	return t

func _place_targets() -> Array:
	if playing:
		return []
	if c.phase == "reward" and chosen != "":
		return LevelUp.targets(chosen, run.board, run.board.player_id)
	if c.phase == "forge":
		return LevelUp.targets("upgrade", run.board)
	return []

func _update_frames() -> void:
	var list: Array = []
	var t := _targets()
	for i in t:
		list.append({"i": i, "col": UI.GOLD if t[i]["cost"] == 0 else UI.NUDGE})
	var places := _place_targets()
	for id in places:
		list.append({"i": run.board.index_of(id), "col": UI.GOOD})
	b3.set_frames(list)
	# the camera: the whole ring when placing, else close on the knight and the dice targets
	b3.cam_overview = not places.is_empty() or c.phase in ["reward", "forge"]
	b3.cam_focus = []
	for i in t:
		b3.cam_focus.append(b3.space_top(i))

func screen_pos_of(i: int) -> Vector2:
	return b3.cam.project(b3.space_top(i))

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var h := -1 if playing else b3.pick_space(ev.position)
		if h != hover:
			hover = h
			b3.hover = h
			queue_redraw()
		return
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if playing:
		speed = 4.0
		return
	if c.phase == "pick":
		var k := b3.pick_die(ev.position)
		if k >= 0 and k < c.dice.size():
			for o in c.options():
				if o["die"] == k and o["nudge"] == 0:
					c.play(o)
					main.refresh()
					return
	var hit := b3.pick_space(ev.position)
	if hit < 0:
		return
	if c.phase == "pick":
		var t := _targets()
		if t.has(hit):
			c.play(t[hit])
			main.refresh()
	elif c.phase == "reward" and chosen != "":
		var id := run.board.id_at(hit)
		if c.choose_reward(chosen, id):
			placed_id = id if run.board.index_of(id) >= 0 else -1
			chosen = ""
			if c.phase == "won" and c.banked == 0:
				run.finish_fight()   # last reward picked: on to the map
			main.refresh()
	elif c.phase == "forge":
		if c.choose_forge(run.board.id_at(hit)):
			placed_id = run.board.id_at(hit)
			main.refresh()

func _unhandled_input(ev: InputEvent) -> void:
	if playing and ev is InputEventKey and ev.pressed and ev.keycode == KEY_SPACE:
		speed = 4.0
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ playback

func _drain_instant() -> void:
	for e in c.events:
		_apply(e)
	c.events.clear()

## The HUD numbers an event changes (the same for animated and instant playback).
func _apply(e: Dictionary) -> void:
	match e["t"]:
		"hit_enemy":
			shown["enemy_hp"] = maxi(e["hp"], 0)
		"hit_player":
			shown["hp"] = e["hp"]
			shown["block"] = e["block"]
		"heal":
			shown["hp"] = e["hp"]
		"block":
			shown["block"] = e["total"]
		"charge":
			shown["charge"] = e["total"]
		"level_banked":
			shown["banked"] = e["banked"]
			shown["level"] = e["level"]
			shown["max_hp"] = e["max_hp"]
			shown["hp"] = e["hp"]
		"intent":
			shown_intent = e["text"]
			shown_target = e["target"]
		"card":
			cards_shown.append(e["card"])
			if not instant:
				card_t = 0.0
		"roll":
			cards_shown = []

func _play_events() -> void:
	playing = true
	speed = 1.0
	hover = -1
	b3.hover = -1
	b3.set_frames([])
	b3.cam_focus = []          # the camera follows the knight
	b3.cam_overview = false
	_rebuild_buttons()
	while c != null and not c.events.is_empty():
		var e: Dictionary = c.events.pop_front()
		_apply(e)
		await _play_one(e)
		if not is_inside_tree():
			return
	playing = false
	speed = 1.0
	if is_inside_tree():
		_settle()
		queue_redraw()

var _cannon_at := -1   # the Attack space whose cannon fires at the next hit on the enemy

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec / speed).timeout

## Hit freeze: a short stop on impact (off with Reduce shake).
func _freeze() -> void:
	if not Settings.reduce_shake:
		await get_tree().create_timer(0.06).timeout

func _idx(e: Dictionary) -> int:
	if e.has("id") and run.board.index_of(e["id"]) >= 0:
		return run.board.index_of(e["id"])
	return e.get("at", e.get("to", 0))

func _play_one(e: Dictionary) -> void:
	var s := speed
	match e["t"]:
		"roll":
			var d := b3.throw_dice(e["dice"], c.turns, s)
			b3.set_frames([])
			await _wait(d)
		"move":
			b3.show_dice([])
		"double_step":
			b3.show_dice(e["dice"])
			_float_at(b3.knight_head(), "Double Step!", UI.GOLD_INK, 22)
			await _wait(0.4)
		"step":
			var i := _idx(e)
			if e.get("back", false):
				b3.slide_knight(i, 0.16, s)
				await _wait(0.17)
			else:
				b3.hop_knight(i, 0.25, s)
				await _wait(0.26)
		"teleport":
			b3.poof_knight(_idx(e), s)
			await _wait(0.4)
		"pass":
			await _play_pass(e)
		"land":
			await _play_land(e)
		"hit_enemy":
			b3.set_frames([])
			var big: bool = e["src"] == "attack"
			if e["src"] in ["attack", "attack_up"] and _cannon_at >= 0:
				var fly := b3.fire_cannon(_cannon_at, big, speed)
				_cannon_at = -1
				if fly > 0.0:
					b3.shake(2.0)
					await _wait(fly)
			await _freeze()
			b3.flinch_enemy(big, speed)
			b3.shake(9.0 if big else 4.0)
			bar_shake["enemy"] = 1.0
			_float_at(b3.enemy_head() + Vector3(0, 0.1, 0), "-%d" % e["dmg"], UI.HURT, 54 if big else 36, true)
			await _wait(0.38 if big else 0.22)
		"hit_player":
			if e["dmg"] <= 0 and e["blocked"] <= 0:
				return
			var land: bool = e.get("land", false)
			if e["dmg"] > 0:
				await _freeze()
				b3.hurt_knight(land, speed)
				b3.shake(10.0 if land else 5.0)
				flash = 1.0 if land else 0.6
				bar_shake["you"] = 1.0
				_float_at(b3.knight_head(), "-%d" % e["dmg"], UI.HURT, 50 if land else 36, true)
			if e["blocked"] > 0:
				_float_at(b3.knight_head() + Vector3(0, 0.35, 0), "%d blocked" % e["blocked"], UI.BLOCK_INK, 20)
			await _wait(0.4 if land else 0.24)
		"heal":
			_float_at(b3.knight_head(), "+%d HP" % e["n"], UI.GOOD_INK, 26)
			await _wait(0.2)
		"block":
			if e["n"] > 0:
				_float_at(b3.knight_head(), "+%d Block" % e["n"], UI.BLOCK_INK, 26)
				await _wait(0.2)
		"charge":
			if e.get("why", "") != "attack":
				_float_at(b3.knight_head() + Vector3(0, 0.2, 0), ("+%d Charge" if e["n"] > 0 else "%d Charge") % e["n"], UI.CHARGE_INK, 22)
				await _wait(0.15)
		"level_banked":
			b3.wave_flag()
			_float_at(b3.knight_head() + Vector3(0, 0.3, 0), "+1 level", UI.GOLD_INK, 30)
			await _wait(0.45)
		"wall_stop":
			_float_at(b3.hazard_top(e["id"]), "Wall: stop!", UI.TEXT, 24)
			b3.shake(4.0)
			await _wait(0.25)
		"wall_break":
			b3.remove_hazard(e["id"], true)
			b3.shake(6.0)
			await _wait(0.3)
		"rot":
			_float_at(b3.knight_head(), "Rot: Charge lost", UI.CHARGE_INK, 22)
			await _wait(0.3)
		"ooze":
			_float_at(b3.knight_head(), "Ooze: no nudge", UI.NUDGE_INK, 22)
			await _wait(0.3)
		"enemy":
			if e.get("frenzy", false):
				_float_at(b3.enemy_head(), "Frenzy!", UI.HURT_INK, 26)
			b3.windup_enemy(false, s)
			await _wait(0.28)
		"windup":
			b3.windup_enemy(true, s)
			_float_at(b3.enemy_head(), "Wind-up!", UI.TEXT, 26)
			await _wait(0.45)
		"build":
			b3.windup_enemy(false, s)
			b3.fly_cubes(e["id"], s)
			await _wait(0.42)
			b3.add_hazard(e["id"], e["hazard"], 0, true, speed)
			b3.hz[e["id"]]["label"] = Enemies.hazard_label({"kind": e["hazard"], "pass": e["pass"], "land": e["land"]})
			b3.shake(3.0)
			await _wait(0.4)
		"strengthen":
			b3.windup_enemy(false, s)
			b3.fly_cubes(e["id"], s)
			await _wait(0.42)
			b3.strengthen_hazard(e["id"], b3._level_of({"kind": e["hazard"], "land": e["land"]}), speed)
			if b3.hz.has(e["id"]):
				b3.hz[e["id"]]["label"] = Enemies.hazard_label({"kind": e["hazard"], "pass": e["pass"], "land": e["land"]})
			_float_at(b3.hazard_top(e["id"]), "Stronger!", UI.HURT_INK, 22)
			await _wait(0.4)
		"build_fail", "lock_fizzle":
			_float_at(b3.enemy_head(), "Nothing to do", UI.DIM, 22)
			await _wait(0.3)
		"shove":
			b3.windup_enemy(false, s)
			_float_at(b3.knight_head(), "Shoved!", UI.HURT_INK, 26)
			b3.shake(4.0)
			await _wait(0.2)
		"lock":
			b3.add_lock(e["id"], true, s)
			await _wait(0.35)
		"unlock":
			b3.remove_lock(e["id"])
		"event_move":
			b3.set_banner(e["id"], true, s)
			await _wait(0.3)
		"intent":
			b3.set_intent(e["target"])
		"card":
			await _wait(0.75)
		"sweep":
			for id in e["ids"]:
				b3.remove_hazard(id, true)
			await _wait(0.3)
		"win":
			await _freeze()
			b3.break_enemy()
			b3.shake(12.0)
			_float_at(b3.enemy_head(), "Victory!", UI.GOLD_INK, 46)
			await _wait(1.0)
		"death":
			b3.topple_knight(s)
			_float_at(b3.knight_head(), "You fell...", UI.HURT_INK, 36)
			await _wait(1.0)
		"clear":
			for id in b3.hz.keys():
				b3.remove_hazard(id, true)
			for id in b3.locks.keys():
				b3.remove_lock(id)
			b3.set_banner(-1, false)
			b3.set_intent(-1)
			await _wait(0.2)

func _play_pass(e: Dictionary) -> void:
	match e["what"]:
		"spikes", "big_spikes":
			b3.jab_hazard(e["id"], speed)
		"attack_up":
			_float_at(b3.space_top(_idx(e)) + Vector3(0, 0.6, 0), "Attack+", UI.HURT_INK, 20)
			_cannon_at = _idx(e)
		"defend_up":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [UI.COL_D, Color.WHITE], 6, 1.2)
		"charge_up":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [UI.COL_C, Color.WHITE], 6, 1.2)
		"shrine":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [Color("#8ff0d0"), Color.WHITE], 8, 1.2)
		"forge":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [Color("#ff8a2a"), Color("#ffd45e")], 8, 1.2)

func _play_land(e: Dictionary) -> void:
	var w: String = e["what"]
	match w:
		"A":
			b3.lunge_knight(speed)
			_cannon_at = _idx(e)
			await _wait(0.12)
		"D", "C", "start", "shrine", "forge":
			b3.stomp_knight(speed)
			var col: Color = {"D": UI.COL_D, "C": UI.COL_C, "start": UI.GOLD, "shrine": Color("#8ff0d0"), "forge": Color("#ff8a2a")}[w]
			b3.burst(b3.knight.position + Vector3(0, 0.3, 0), [col, Color.WHITE], 8, 1.3)
			await _wait(0.1)
		"empty", "P":
			_float_at(b3.knight_head(), "nothing here", UI.DIM, 20)
			await _wait(0.2)
		"locked":
			_float_at(b3.knight_head(), "Locked!", UI.DIM, 22)
			await _wait(0.25)
		"event":
			_float_at(b3.knight_head() + Vector3(0, 0.2, 0), "Event card!", UI.GOLD_INK, 26)
			b3.wave_flag()
			await _wait(0.2)
		_:
			b3.stomp_knight(speed)
			if b3.hz.has(e["id"]):
				b3.jab_hazard(e["id"], speed)
			await _wait(0.08)

# ------------------------------------------------------------------ floaters and frame updates

func _float_at(w: Vector3, s: String, col: Color, size: int, big: bool = false) -> void:
	if instant:
		return
	floaters.append({"w": w, "s": s, "col": col, "size": size, "big": big, "t": 0.0,
		"life": 1.15 if big else 1.0, "dx": randf_range(-12, 12)})

func _process(dt: float) -> void:
	var keep: Array = []
	for f in floaters:
		f["t"] += dt
		if f["t"] < f["life"]:
			keep.append(f)
	floaters = keep
	flash = maxf(0.0, flash - dt * 2.5)
	for k in ["you", "enemy"]:
		bar_shake[k] = maxf(0.0, bar_shake[k] - dt * 3.0)
	if c != null:
		var you := float(shown.get("hp", run.hp)) / maxf(shown.get("max_hp", run.max_hp), 1)
		var en := float(shown.get("enemy_hp", c.enemy_hp)) / maxf(c.enemy_max, 1)
		bar_trail["you"] = maxf(you, bar_trail["you"] - dt * 0.5) if bar_shake["you"] < 0.5 else bar_trail["you"]
		bar_trail["enemy"] = maxf(en, bar_trail["enemy"] - dt * 0.5) if bar_shake["enemy"] < 0.5 else bar_trail["enemy"]
		if you > bar_trail["you"]: bar_trail["you"] = you
		if en > bar_trail["enemy"]: bar_trail["enemy"] = en
	card_t += dt
	queue_redraw()

# ------------------------------------------------------------------ HUD

func _draw() -> void:
	c = run.combat
	if c == null or b3 == null or b3.lay.is_empty():
		return
	var cam := b3.cam
	_taken.clear()
	_draw_board_tags(cam)
	_draw_enemy_hud(cam)
	_draw_target_labels(cam)
	_draw_floaters(cam)
	_draw_player_panel()
	_draw_cards()
	_draw_hint()
	_draw_log()
	if flash > 0.0:
		var col := Color(0.85, 0.1, 0.1, 0.45 * flash)
		for r in [Rect2(0, 0, 1280, 18), Rect2(0, 702, 1280, 18), Rect2(0, 18, 18, 684), Rect2(1262, 18, 18, 684)]:
			Pnt.rect(self, r, col)

func _hz_numbers(h: Dictionary) -> String:
	match h["kind"]:
		"wall": return "Wall: stop" if h["land"] == 0 else "Wall %d" % h["land"]
		"ooze": return "Ooze: no nudge" if h["land"] == 0 else "Ooze %d/%d" % [h["pass"], h["land"]]
		"rot": return "Rot 0/%d" % h["land"] if h["pass"] == 0 else "Rot %d/%d" % [h["pass"], h["land"]]
	return "%d/%d" % [h["pass"], h["land"]]

func _draw_board_tags(cam: IsoCam) -> void:
	# what each Attack / Defend / Charge space does, on a small tag at its front edge
	var ch: int = shown.get("charge", run.charge)
	for i in run.board.size():
		var e: Dictionary = run.board.entries[i]
		if e["corner"] or not e["type"] in ["A", "D", "C"]:
			continue
		var txt := ""
		var ink := UI.TEXT
		match e["type"]:
			"A":
				var dmg: int = (Balance.ATTACK_UP_BASE if e["up"] else Balance.ATTACK_BASE) + Balance.ATTACK_PER_CHARGE * ch
				txt = "%d dmg" % dmg + ("  pass %d" % Balance.ATTACK_UP_PASS_DAMAGE if e["up"] else "")
				ink = UI.HURT_INK
			"D":
				txt = "+%d Block" % (Balance.DEFEND_UP_BLOCK if e["up"] else Balance.DEFEND_BLOCK) \
					+ ("  pass +%d" % Balance.DEFEND_UP_PASS_BLOCK if e["up"] else "")
				ink = UI.BLOCK_INK
			"C":
				txt = "+%d Charge" % (Balance.CHARGE_UP_GAIN if e["up"] else Balance.CHARGE_GAIN) \
					+ ("  pass +%d" % Balance.CHARGE_UP_PASS_GAIN if e["up"] else "")
				ink = UI.CHARGE_INK
		var at := cam.project(b3.space_top(i) + Vector3(0, 0, 0.36))
		if b3.icons.has(i) and is_instance_valid(b3.icons[i]):   # just under its icon
			at = cam.project((b3.icons[i] as Node3D).global_position) + Vector2(0, 16)
		_badge_free(at, Vector2.DOWN, txt, ink, Color("#fffdf6") if not e["up"] else Color("#fff1c2"), 13)
	# hazard numbers (pass / land damage) on a small tag over each hazard
	for id in b3.hz:
		if run.board.index_of(id) < 0:
			continue
		var txt := ""
		if not playing and c.hazards.has(id):
			txt = _hz_numbers(c.hazards[id])
		elif b3.hz[id].has("label"):
			txt = b3.hz[id]["label"]
		elif c.hazards.has(id):
			txt = _hz_numbers(c.hazards[id])
		if txt != "":
			_badge_free(cam.project(b3.hazard_top(id)), Vector2.UP, txt, UI.HURT_INK, UI.PANEL, 15)
	for id in b3.locks:
		var i := run.board.index_of(id)
		if i >= 0 and c.lock.has(id):
			_badge_free(cam.project(b3.space_top(i) + Vector3(0, 0.55, 0)), Vector2.UP, "Locked %d" % c.lock[id], UI.DIM, UI.PANEL, 14)
	# corner names on hover
	if hover >= 0 and hover < run.board.size() and not playing:
		var e: Dictionary = run.board.entries[hover]
		var txt := _space_name(hover)
		if txt != "":
			UI.badge(self, cam.project(b3.space_top(hover) + Vector3(0, 0.9 if e["corner"] else 0.35, 0)), txt, UI.TEXT, Color("#fffdf6"), 16)

## Board badges drawn this frame, so later ones can keep clear of them.
var _taken: Array[Rect2] = []

## A badge that slides along `dir` until it no longer overlaps one drawn before it.
func _badge_free(center: Vector2, dir: Vector2, txt: String, ink: Color, fill: Color, size: int) -> void:
	var sz := Vector2(UI.text_w(txt, size) + 18, size + 12.0)
	var step := dir.normalized() * 5.0 if dir != Vector2.ZERO else Vector2(0, -5)
	for k in 12:   # at most 60 px, so a badge stays near its space
		var r := Rect2(center - sz / 2.0, sz).grow(2)
		var hit := false
		for t in _taken:
			if t.intersects(r):
				hit = true
				break
		if not hit:
			break
		center += step
	_taken.append(UI.badge(self, center, txt, ink, fill, size))

func _space_name(i: int) -> String:
	var e: Dictionary = run.board.entries[i]
	if e["corner"]:
		match e["type"]:
			"start": return "Start: pass = level up, land = level + heal 20%"
			"empty": return "Empty corner"
			"shrine": return "Shrine: pass heal 2, land heal 25%"
			"forge": return "Forge: pass +1 Charge, land = upgrade"
	match e["type"]:
		"A": return "Attack" + ("+  (pass: 2 damage)" if e["up"] else "") + ("  primed" if run.board.primed(i) else "")
		"D": return "Defend" + ("+  (pass: +2 Block)" if e["up"] else "")
		"C": return "Charge" + ("+  (pass: +1 Charge)" if e["up"] else "")
		"P": return "Empty plot" if not c.hazards.has(e["id"]) else ""
	return ""

func _draw_enemy_hud(cam: IsoCam) -> void:
	var alive: bool = b3.enemy_alive or playing
	if not alive and c.phase in ["won", "reward"]:
		return
	var head := cam.project(b3.enemy_head())
	var fr: Rect2 = Board3D.FIT_RECT
	head = Vector2(clampf(head.x, fr.position.x + 120, fr.end.x - 120), clampf(head.y, fr.position.y + 74, fr.end.y - 60))
	var col := b3.enemy_colour()
	var sh: float = sin(Time.get_ticks_msec() * 0.06) * 6.0 * bar_shake["enemy"]
	var top := head.y - 70
	var hp: int = shown.get("enemy_hp", c.enemy_hp)
	var nm := c.enemy_name.to_upper() + (" (BOSS)" if c.is_boss else "")
	UI.pill(self, Rect2(head.x - 115 + sh, top, 230, 32), float(hp) / c.enemy_max, col,
		"%s  %d / %d" % [nm, hp, c.enemy_max], bar_trail["enemy"])
	if c.phase in ["won", "lost", "reward"] and not playing:
		return
	# intent: icon + short words, joined to the pulsing frame on the target plot (the dashed
	# line goes under the badge)
	var ic := Vector2(head.x, top + 52)
	if shown_target >= 0 and run.board.index_of(shown_target) >= 0:
		var to := cam.project(b3.space_top(run.board.index_of(shown_target)))
		_dashed(ic, to, col.darkened(0.25), 4.0)
		Pnt.circle(self, to, 6, col.darkened(0.25))
	_intent_badge(ic, col)

func _intent_badge(center: Vector2, col: Color) -> Rect2:
	var txt := shown_intent
	var size := 17
	var w := UI.text_w(txt, size) + 54
	var h := 34.0
	var r := Rect2(center - Vector2(w, h) / 2.0, Vector2(w, h))
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	Pnt.rrect(self, Rect2(r.position + Vector2(0, 4), r.size), h / 2.0, Color(0.1, 0.12, 0.25, 0.22))
	Pnt.rrect(self, r.grow(2.0 * pulse), h / 2.0 + 2, col.darkened(0.2))
	Pnt.rrect(self, r.grow(-3), h / 2.0 - 3, Color("#fffdf6"))
	_intent_icon(Vector2(r.position.x + 22, center.y), col)
	UI.text(self, txt, Vector2(r.position.x + 40, center.y - UI.bold().get_height(size) / 2.0), size, UI.TEXT)
	return r

func _intent_icon(c0: Vector2, col: Color) -> void:
	var mv := c.intent()
	var kind: String = mv[0] if mv[0] != "build" else mv[1]
	if c.target_id >= 0 and c.hazards.has(c.target_id):
		kind = c.hazards[c.target_id]["kind"]
	match kind:
		"spikes", "big_spikes":
			for k in 3:
				var x := c0.x - 9 + k * 9
				Pnt.poly(self, PackedVector2Array([Vector2(x - 4, c0.y + 8), Vector2(x, c0.y - 9), Vector2(x + 4, c0.y + 8)]), Color("#6e7584") if kind == "spikes" else Color("#b23a30"))
		"rot":
			Pnt.circle(self, c0 + Vector2(0, 3), 9, Color("#5f8a2c"))
			Pnt.circle(self, c0 + Vector2(-3, -4), 5, Color("#d64a3a"))
		"ooze":
			Pnt.circle(self, c0 + Vector2(0, 2), 10, Color("#7a2fb0"))
			Pnt.circle(self, c0 + Vector2(3, -2), 4, Color("#e0b8ff"))
		"wall":
			Pnt.rect(self, Rect2(c0 - Vector2(9, 10), Vector2(18, 20)), Color("#9a6a36"))
			Pnt.rect(self, Rect2(c0 - Vector2(9, 2), Vector2(18, 4)), Color("#5e3f22"))
		"shove":
			Pnt.poly(self, PackedVector2Array([c0 + Vector2(-10, 0), c0 + Vector2(0, -9), c0 + Vector2(0, -4), c0 + Vector2(9, -4), c0 + Vector2(9, 4), c0 + Vector2(0, 4), c0 + Vector2(0, 9)]), col.darkened(0.3))
		"lock":
			Pnt.arc(self, c0 + Vector2(0, -4), 6, PI, TAU, 12, Color("#7d8391"), 3.0)
			Pnt.rect(self, Rect2(c0 + Vector2(-8, -3), Vector2(16, 13)), Color("#e5b42c"))
		_:
			Pnt.circle(self, c0, 10, col.darkened(0.2))
			UI.text_c(self, "!", c0, 16, Color.WHITE)

func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var n := int(a.distance_to(b) / 14.0)
	for k in n:
		if k % 2 == 0:
			Pnt.line(self, a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), col, w)

func _draw_target_labels(cam: IsoCam) -> void:
	if playing:
		return
	var t := _targets()
	for i in t:
		var o: Dictionary = t[i]
		var pv := c.preview(o["steps"])
		# one line per target, pushed out of the ring so neighbours don't pile up
		var txt := ("-%d HP" % pv["total"]) if pv["total"] > 0 else "safe"
		if pv["wall"]:
			txt = "Wall: stop, " + txt
		if o["cost"] > 0:
			txt += " · -1 Charge"
		var ink: Color = UI.HURT_INK if pv["total"] > 0 else UI.GOOD_INK
		var p := cam.project(b3.space_top(i))
		var out := (p - cam.project(b3.lay["center"] + Vector3(0, BoardLayout.TOP, 0))).normalized()
		_badge_free(p + out * 46 + Vector2(0, -6), out, txt, ink, UI.PANEL if o["cost"] == 0 else Color("#dff3ff"), 15)
	# the number on each die, under it
	if c.phase == "pick":
		for k in c.dice.size():
			if k < b3.dice.size() and b3.dice[k].visible:
				UI.badge(self, b3.die_screen(k) + Vector2(0, 30), str(c.dice[k]), UI.TEXT, Color("#fffdf6"), 15)

func _draw_floaters(cam: IsoCam) -> void:
	for f in floaters:
		var t: float = f["t"]
		var p := cam.project(f["w"])
		var a := clampf((f["life"] - t) / 0.3, 0.0, 1.0)
		var size: int = f["size"]
		if f["big"]:
			var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - t / 0.12) if t < 0.12 else 1.0 + 0.35 * maxf(0.0, 1.0 - (t - 0.12) / 0.15)
			size = int(size * (pop if t > 0.12 else lerpf(0.4, 1.35, t / 0.12)))
			p += Vector2(f["dx"] * t, -60.0 * t + 140.0 * t * t)
		else:
			p += Vector2(0, -50.0 * t)
		var col: Color = f["col"]
		if f["big"]:
			UI.text_c(self, f["s"], p, size, Color(col, a), 3, Color(UI.EDGE, a))
		else:
			UI.text_c(self, f["s"], p, size, Color(col, a), 3, Color(1.0, 0.99, 0.96, a))

func _draw_player_panel() -> void:
	UI.panel(self, RIGHT)
	var x := RIGHT.position.x + 18
	var y := RIGHT.position.y + 14
	UI.text(self, "YOU", Vector2(x, y), 24, UI.TEXT)
	UI.badge(self, Vector2(RIGHT.end.x - 62, y + 15), "Level %d" % shown.get("level", run.level), UI.TEXT, Color("#e9f6ff"), 16)
	var sh: float = sin(Time.get_ticks_msec() * 0.06) * 6.0 * bar_shake["you"]
	var hp: int = shown.get("hp", run.hp)
	var mx: int = shown.get("max_hp", run.max_hp)
	UI.pill(self, Rect2(x + sh, y + 42, RIGHT.size.x - 36, 34), float(hp) / mx, UI.COL_A, "HP %d / %d" % [hp, mx], bar_trail["you"])
	UI.shield(self, Vector2(x + 18, y + 112), shown.get("block", run.block))
	UI.text(self, "Block", Vector2(x + 42, y + 100), 18, UI.BLOCK_INK)
	UI.text(self, "Charge", Vector2(x + 112, y + 100), 18, UI.CHARGE_INK)
	UI.pips(self, Vector2(x + 112, y + 124), shown.get("charge", run.charge), Balance.CHARGE_CAP)
	var bk: int = shown.get("banked", c.banked)
	UI.badge(self, Vector2(x + 80, y + 182), "Levels banked: %d" % bk, UI.GOLD_INK if bk > 0 else UI.DIM, Color("#fff1c2") if bk > 0 else UI.PANEL, 16)
	var flags := ""
	if c.no_nudge and c.phase == "pick":
		flags = "Ooze: no nudge this turn"
	elif c.ooze_next:
		flags = "Ooze: no nudge next turn"
	elif c.double_next:
		flags = "Double Step next turn"
	if flags != "":
		UI.text(self, flags, Vector2(x, y + 204), 15, UI.NUDGE_INK)
	UI.text(self, "Turn %d  ·  Fights won %d  ·  Seed %d" % [c.turns + 1, run.fights_won, run.seed_value], Vector2(x, y + 232), 13, UI.DIM)

func _draw_cards() -> void:
	if c.phase == "reward" and not playing:
		UI.text(self, "LEVEL REWARD  (%d left)" % c.banked, Vector2(CARDS.position.x + 6, CARDS.position.y + 6), 18, UI.TEXT, 2, Color("#fffdf6"))
		for b in dyn:
			if b.has_meta("reward"):
				_reward_icon(b.position + Vector2(28, b.size.y / 2.0), b.get_meta("reward"))
		return
	if cards_shown.is_empty():
		return
	var r := Rect2(CARDS.position, Vector2(CARDS.size.x, 40 + 76 * cards_shown.size()))
	UI.panel(self, r, Color("#fff1c2"))
	UI.text(self, "EVENT CARD" + ("S" if cards_shown.size() > 1 else ""), r.position + Vector2(18, 10), 17, UI.GOLD_INK)
	for k in cards_shown.size():
		var card: String = cards_shown[k]
		var cr := Rect2(r.position + Vector2(12, 38 + 76 * k), Vector2(r.size.x - 24, 68))
		var flip := 1.0
		if k == cards_shown.size() - 1 and card_t < 0.35:
			flip = card_t / 0.35   # the newest card flips up
		var fw := cr.size.x * maxf(flip, 0.05)
		var fr := Rect2(Vector2(cr.get_center().x - fw / 2.0, cr.position.y), Vector2(fw, cr.size.y))
		Pnt.rrect(self, fr, 12, UI.EDGE)
		Pnt.rrect(self, fr.grow(-2), 10, Color("#fffdf6") if flip > 0.5 else UI.GOLD)
		if flip > 0.5:
			UI.text(self, EventCards.title(card), cr.position + Vector2(12, 6), 18, UI.TEXT)
			UI.wrapped(self, EventCards.text(card), Rect2(cr.position + Vector2(12, 32), Vector2(cr.size.x - 20, 34)), 14, UI.DIM)

func _reward_icon(c0: Vector2, r: String) -> void:
	var col := UI.GOOD
	match r:
		"fill_A": col = UI.COL_A
		"fill_D": col = UI.COL_D
		"fill_C": col = UI.COL_C
		"upgrade": col = UI.GOLD
		"demolish": col = Color("#8d877c")
		"expand": col = Color("#c8c0ae")
		"corner_shrine": col = Color("#8ff0d0")
		"corner_forge": col = Color("#ff8a2a")
	var top := PackedVector2Array([c0 + Vector2(0, -14), c0 + Vector2(18, -4), c0 + Vector2(0, 6), c0 + Vector2(-18, -4)])
	Pnt.poly(self, PackedVector2Array([c0 + Vector2(-18, -4), c0 + Vector2(0, 6), c0 + Vector2(0, 16), c0 + Vector2(-18, 6)]), col.darkened(0.25))
	Pnt.poly(self, PackedVector2Array([c0 + Vector2(0, 6), c0 + Vector2(18, -4), c0 + Vector2(18, 6), c0 + Vector2(0, 16)]), col.darkened(0.45))
	Pnt.poly(self, top, col)
	if r == "upgrade":
		UI.text_c(self, "+", c0 + Vector2(0, -5), 18, UI.TEXT)

func _hint() -> String:
	if playing:
		return "Click or press Space to speed up."
	match c.phase:
		"roll": return "Your turn: roll the dice."
		"pick":
			if c.double_now:
				return "Double Step: " + ("move by one die, then the other." if c.dice.size() == 2 else "now move by the other die.")
			return "Click a die or a glowing space. Blue = nudged by 1 (-1 Charge)."
		"reward": return "Pick a reward card on the right." if chosen == "" else _place_hint()
		"forge": return "Forge: click a green space to upgrade it."
		"won": return "Victory!" + (" Pick your rewards." if c.banked > 0 and not c.is_boss else "")
		"lost": return "You fell."
	return ""

func _place_hint() -> String:
	match chosen:
		"demolish": return "Click a green space or plot to demolish it."
		"upgrade": return "Click a green space to upgrade it (+)."
		"expand": return "Click a green space: a new plot goes right after it."
		"corner_shrine", "corner_forge": return "Click a green empty corner to build it."
	return "Click a green plot to fill it."

func _draw_hint() -> void:
	var s := _hint()
	if s == "":
		return
	var size := 17
	while size > 12 and UI.text_w(s, size) + 34 > 560:
		size -= 1
	var r := Rect2(16, 12, UI.text_w(s, size) + 34, 40)
	UI.panel(self, r, Color("#fffdf6"), 20)
	UI.text(self, s, Vector2(r.position.x + 16, r.get_center().y - UI.bold().get_height(size) / 2.0), size, UI.TEXT)

## The log as a speech-bubble strip at the bottom.
func _draw_log() -> void:
	UI.panel(self, LOG, Color("#fffdf6"), 22)
	var tail := PackedVector2Array([LOG.position + Vector2(-14, 44), LOG.position + Vector2(4, 26), LOG.position + Vector2(4, 52)])
	Pnt.poly(self, tail, UI.EDGE)
	Pnt.poly(self, PackedVector2Array([tail[0] + Vector2(5, 0), tail[1] + Vector2(1, 4), tail[2] + Vector2(1, -3)]), Color("#fffdf6"))
	var txt: String = c.log
	var size := 16
	while size > 12 and UI.font().get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, LOG.size.x - 36, size).y > LOG.size.y - 12:
		size -= 1
	UI.wrapped(self, txt, Rect2(LOG.position + Vector2(18, 8), LOG.size - Vector2(36, 12)), size, UI.TEXT)
