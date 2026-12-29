extends Control
## Fight: the 3D voxel rampart (Board3D, in a SubViewport) with the toy HUD drawn over it.
## The rules are instant; after every action the screen plays combat.events back in order
## (marching, hits, builds...), then shows the state as it is. Click or Space during playback
## runs the rest 4x faster. Input is taken again the moment playback ends.

var main
var run: RunState
var c: Combat
var vp: SubViewport
var b3: Board3D
var dyn: Array = []
var chosen := ""                # reward picked, waiting for a space
var swap_first := -1            # Swap: the first space picked, waiting for the second (-1 = none)
var last_key := ""
var fresh := {}                 # traps the enemy built in this playback: they show their numbers
var choice_t := 0.0             # time since the choice buttons came up
var throwing := false           # the witch is choosing where her keg goes
var playing := false
var speed := 1.0
var hover := -1
var shown := {}                 # what the HUD shows (follows the events during playback)
var shown_intent := ""           # in glyphs
var shown_intent_words := ""
var intent_rect := Rect2()
var shown_target := -1
var cards_shown: Array = []
var floaters: Array = []
var flash := 0.0                # red edge flash when you are hit
var bar_trail := {"you": 1.0, "enemy": 1.0}
var bar_shake := {"you": 0.0, "enemy": 0.0}
var card_t := 9.0               # time since the newest event card was drawn (slide in, tuck away)
var card_peek := 0.0            # the tucked cards slide out while the mouse is over them
var placed_id := -1             # entry just changed by a reward (gets a sparkle)
var hover_die := -1
var hover_card := ""            # reward card under the mouse (its spaces light up on the board)
var reward_t := 0.0             # time since the reward cards appeared (they pop in)
var fly_card := ""              # the picked card, flying to the board
var fly_t := 9.0
var fly_from := Rect2()
var mouse := Vector2(-100, -100)
var blk_anim := 0.0             # the Block layer's size in HP (grows in, shrinks away)
var keg_drop: Array = [9.0, 9.0, 9.0, 9.0]   # time since a keg dropped into each slot
var keg_kept := 9.0             # time since a primed Attack kept a keg
var puffs: Array = []           # {p: screen point, t}
var rolling: Array = []         # kegs rolling into a cannon: {k: slot, i: board index, t, delay}

## Shots and the smoke test: no animation, events applied at once.
static var instant := false

## The top strip holds two plates: the hero's on the left and the enemy's on the right.

const HERO := Rect2(16, 12, 720, 94)
const FOE := Rect2(752, 12, 512, 94)
const FOE_FACE := Rect2(764, 22, 80, 74)
const FOE_BAR := Rect2(860, 22, 290, 38)
## The buttons sit in the bottom right corner, beside the ring: its near corner is at the bottom middle.
const ROLL := Rect2(1090, 626, 174, 82)
const THROW := Rect2(1132, 546, 132, 66)   # the witch's, above the others
## After the roll: a big button per result, the last one in the corner, and Reroll to the left of a single one.
const CHOICE := Vector2(228, 82)
const CHOICE_GAP := 16.0
const REROLL := Rect2(914, 634, 106, 66)
const CHOICE_DEAF := 0.25   # a click meant to speed up the roll must not take the move
const RULE_W := 380.0
const INTENT_PX := [27, 19]   # text size of the lines in the bubble over the monster
const FACE := Rect2(28, 22, 80, 74)
const BAR := Rect2(124, 22, 480, 38)
const KEG_X := 146.0            # centre of the first keg slot (row 2 of the plate)
const KEG_Y := 84.0
const KEG_STEP := 42.0
const TOKEN_X := 346.0          # centre of the first reroll token (row 2 of the plate)
const TOKEN_STEP := 38.0
## The right side stays clear for the board; reward cards and event cards come in over it.
const CARDS := Rect2(994, 160, 270, 330)
const EVENTS := Rect2(994, 150, 270, 0)
const CARD_TAB := 44.0          # how much of a tucked event card stays on screen
const REWARD_FIT := Rect2(16, 176, 1248, 288)  # the board's open area while reward cards show
## Level reward cards: a centred row under the board, big and dimmed-in.
const RCARD := Vector2(270, 200)
const RCARD_GAP := 28.0
const RCARD_Y := 470.0
const RHEAD_Y := 142.0   # the headline, between the plates and the board
const SKIP := Rect2(1108, 534, 140, 66)   # right of the cards, after a win only

func _ready() -> void:
	vp = Daylight.view(self, Winter.SKY if run.world == "frozen" else Daylight.SKY)
	b3 = Board3D.new()
	b3.reduce_shake = Settings.reduce_shake
	b3.instant = instant
	b3.hero = run.hero
	b3.winter = run.world == "frozen"
	vp.add_child(b3)
	c = run.combat
	if c != null:
		b3.set_enemy(c.enemy_name)
		b3.sync(c)
		_snap_shown()
		blk_anim = float(run.block)
	refresh()

func refresh() -> void:
	c = run.combat
	if c == null:
		return
	if not _picking() and c.phase != "forge":
		chosen = ""
		swap_first = -1
	throwing = throwing and c.can_throw()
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
	shown = {"hp": run.hp, "max_hp": run.max_hp, "block": run.block, "charge": run.charge, "tokens": run.tokens,
		"enemy_hp": maxi(c.enemy_hp, 0), "banked": c.banked, "level": run.level, "banner": c.banner_ready,
		"burn": c.burn, "frozen": c.frozen}
	bar_trail["you"] = float(run.hp) / run.max_hp
	bar_trail["enemy"] = float(maxi(c.enemy_hp, 0)) / c.enemy_max
	if instant:
		blk_anim = float(run.block)
	shown_intent = c.intent_glyphs()
	shown_intent_words = c.intent_text()
	shown_target = c.target_id
	cards_shown = c.cards_this_turn.duplicate()

# ------------------------------------------------------------------ buttons

func _rebuild_buttons() -> void:
	var picks := _choices()
	var key := "%s|%s|%s|%d|%d|%s|%s|%s|%s|%s" % [c.phase, str(c.offer), chosen, swap_first, c.banked, playing, c.can_reroll(), c.can_throw(), throwing,
		str(picks.map(func(p): return [p["i"], p["number"], _move_gain(p["o"]), _move_cost(p["o"])]))]
	if key == last_key:
		return
	last_key = key
	for n in dyn:
		n.queue_free()
	dyn.clear()
	if playing:
		return
	if c.can_throw():
		var tb := UI.button(self, "{back}" if throwing else "{throw}  -%d{keg}" % Balance.KEG_COST, THROW, _on_throw,
			"Keep it (T)" if throwing else "Throw a keg onto the wall for %d Charge (T). It blows up when you walk over it" % Balance.KEG_COST)
		tb.add_theme_font_size_override("font_size", 26)
		ToyTheme.plain(tb)
		dyn.append(tb)
	match "" if throwing else c.phase:   # first the keg, then the dice
		"roll":
			var rb := UI.button(self, "{die}", ROLL, _on_roll, "Roll")
			rb.add_theme_font_size_override("font_size", 42)
			dyn.append(rb)
		"pick":
			choice_t = 0.0
			for k in picks.size():
				dyn.append(_choice_button(picks[k], _choice_rect(k, picks.size())))
			if c.can_reroll():
				var rr := UI.button(self, "{reroll} -1{token}", REROLL, _on_reroll, "Reroll for 1 token, then use either die")
				rr.add_theme_font_size_override("font_size", 24)
				ToyTheme.plain(rr)
				dyn.append(rr)
		"won", "lost":
			var lab := "{go}"
			var tip := "Continue"
			if c.phase == "won" and not c.is_boss:
				lab = "{chest}%d" % (c.rewards_left() + 1)   # the new space, an Elite's tower, the banked levels
				tip = "Rewards"
			var cb := UI.button(self, lab, ROLL, _on_continue, tip)
			cb.add_theme_font_size_override("font_size", 34)
			dyn.append(cb)
		"win_pick", "reward":
			if c.phase == "win_pick" or c.tower_due:
				var pay := c.phase == "win_pick" and run.tokens < Balance.TOKEN_CAP
				dyn.append(UI.button(self, "Skip  +%d{token}" % Balance.SKIP_TOKENS if pay else "Skip", SKIP, _on_skip,
					"Take nothing" + (" and get a reroll token" if pay else "")))
			if swap_first >= 0:
				dyn.append(UI.button(self, "Undo pick", SKIP, _on_swap_cancel))
			if chosen == "":
				for i in c.offer.size():
					var r: String = c.offer[i]
					# an invisible button over each card: the card itself is drawn in _draw_cards
					var b := Button.new()
					b.flat = true
					b.focus_mode = Control.FOCUS_NONE
					var none := StyleBoxEmpty.new()
					for sn in ["normal", "hover", "pressed", "focus", "disabled"]:
						b.add_theme_stylebox_override(sn, none)
					var rc := _rcard_rect(i)
					b.position = rc.position
					b.size = rc.size
					b.pressed.connect(_on_card.bind(r))
					b.mouse_entered.connect(_on_card_hover.bind(r))
					b.mouse_exited.connect(_on_card_hover.bind(""))
					b.set_meta("reward", r)
					add_child(b)
					dyn.append(b)

## The results of the roll, without nudges: [{o (the option), i (where it lands), number}]. The Frost
## Wolf's wind is part of the number ("3+1"). Two dice that
## land on the same space are one choice.
func _choices() -> Array:
	var out: Array = []
	if c.phase != "pick" or playing or throwing:
		return out
	for o in c.options():
		if o["nudge"] != 0:
			continue
		var land: int = c.preview(o["steps"])["landed"]
		if not out.any(func(p): return p["i"] == land):
			out.append({"o": o, "i": land, "number": str(c.dice[o["die"]]) + ("+%d" % c.wind if c.wind > 0 else "")})
	return out

func _choice_rect(k: int, n: int) -> Rect2:
	var total := n * CHOICE.x + (n - 1) * CHOICE_GAP
	return Rect2(Vector2(ROLL.end.x - total + k * (CHOICE.x + CHOICE_GAP), ROLL.position.y), CHOICE)

func _choice_button(p: Dictionary, at: Rect2) -> ChoiceButton:
	var b := ChoiceButton.new()
	b.number = p["number"]
	b.gain = _move_gain(p["o"])
	b.cost = _move_cost(p["o"])
	b.cost_ink = UI.HURT_INK if _move_hurt(p["o"]) > 0 else UI.GOOD_INK
	b.position = at.position
	b.size = at.size
	b.set_meta("i", p["i"])
	b.pressed.connect(_on_choice.bind(p["o"]))
	b.mouse_entered.connect(_on_choice_hover.bind(p["o"]["die"], p["i"]))
	b.mouse_exited.connect(_on_choice_hover.bind(-1, -1))
	add_child(b)
	return b

## The space a choice leads to lights up on the board.
func _on_choice_hover(die: int, land: int) -> void:
	if playing:
		return
	hover_die = die
	hover = -1
	b3.hover = land
	_update_frames()
	queue_redraw()

func _on_choice(o: Dictionary) -> void:
	if playing or c.phase != "pick" or (choice_t < CHOICE_DEAF and not instant):
		return
	c.play(o)
	main.refresh()

## Cards on offer: the new space after a win, or the level-up rewards.
func _picking() -> bool:
	return c.phase in ["win_pick", "reward"]

## Ids the card r can go on.
func _card_targets(r: String) -> Array:
	if c.phase == "win_pick":
		return WinPick.targets(run.board)
	if r == "swap" and swap_first >= 0:
		return LevelUp.swap_partners(run.board, swap_first)
	return LevelUp.targets(r, run.board, run.board.player_id)

func _card_title(r: String) -> String:
	if _is_win_card(r):
		return WinPick.label(r)
	match r:
		"upgrade": return "Upgrade (+)"
		"swap": return "Swap"
		"expand": return "Expand"
		"demolish": return "Demolish"
		"corner_shrine": return "Tower: Shrine"
		"corner_forge": return "Tower: Forge"
		"corner_battery": return "Tower: Battery"
		"corner_banner": return "Tower: Banner"
		"corner_wizard": return "Wizard Tower"
		"corner_cauldron": return "Oil Cauldron"
		"corner_roost": return "Dragon Roost"
		"corner_catapult": return "Catapult"
		"corner_frost": return "Frost Tower"
		"corner_storm": return "Storm Spire"
		"corner_portal": return "Portal"
	return LevelUp.label(r)

## Win cards are space types ("A", "D+"); level-up rewards have longer names.
static func _is_win_card(r: String) -> bool:
	return WinPick.type_of(r) in Board.FILLABLE

static func _win_card_text(r: String) -> String:
	var up := WinPick.is_up(r)
	match WinPick.type_of(r):
		"A":
			var s := "Land: %d damage, +%d per Charge." % [Balance.ATTACK_UP_BASE if up else Balance.ATTACK_BASE, Balance.ATTACK_PER_CHARGE]
			return s + (" Pass: %d." % Balance.ATTACK_UP_PASS_DAMAGE if up else "")
		"D":
			return "Land: +%d Block. Half stays after a move." % (Balance.DEFEND_UP_BLOCK if up else Balance.DEFEND_BLOCK) \
				+ (" Pass: +%d." % Balance.DEFEND_UP_PASS_BLOCK if up else "")
		"C":
			return "Land: +%d Charge." % (Balance.CHARGE_UP_GAIN if up else Balance.CHARGE_GAIN) \
				+ (" Pass: +%d." % Balance.CHARGE_UP_PASS_GAIN if up else "")
		"R": return "Pass: 3 damage. Land: 8."
		"X": return "Upgrades both neighbours (+)."
		"K": return "Land: all Charge, 10 each."
		"H": return "Pass: heal 1. Land: heal 5."
		"L": return "Land: %d damage per space moved." % Balance.BALLISTA_PER_SPACE
	return ""

static func card_text(r: String) -> String:
	if _is_win_card(r):
		return _win_card_text(r)
	match r:
		"upgrade": return "A space gets stronger. Any but an Amplifier."
		"swap": return "Two spaces trade places."
		"expand": return "Add a new empty plot."
		"demolish": return "Remove a space or plot."
		"recruit_archer": return "An Attack becomes an Archer. Pass: %d damage. Land: %d." % [
			Balance.ARCHER_PASS_DAMAGE, Balance.ARCHER_LAND_DAMAGE]
		"recruit_cannon": return "An Attack becomes a Cannon. Land: all Charge, %d each." % Balance.CANNON_PER_CHARGE
		"corner_shrine": return "Pass: heal %d. Land: heal %d%%." % [Balance.SHRINE_PASS_HEAL, Balance.SHRINE_LAND_HEAL_PCT]
		"corner_forge": return "Pass: +%d Charge. Land: +%d Charge and an upgrade." % [Balance.FORGE_PASS_CHARGE, Balance.FORGE_LAND_CHARGE]
		"corner_battery": return "Pass: guns before hit for %d. Land: both sides hit for %d." % [
			Balance.BATTERY_PASS_DAMAGE, Balance.BATTERY_LAND_DAMAGE]
		"corner_banner": return "Pass: +%d Block. Land: next space x2. Sets need only %d." % [
			Balance.BANNER_PASS_BLOCK, Balance.BANNER_SET_SIZE]
		"corner_wizard": return "Pass: %d damage. Land: %d. Same again per Charge you hold." % [
			Balance.WIZARD_PASS_DAMAGE, Balance.WIZARD_LAND_DAMAGE]
		"corner_cauldron": return "Pass: %d damage. Land: fire, %d a turn for %d turns." % [
			Balance.CAULDRON_PASS_DAMAGE, Balance.BURN_DAMAGE, Balance.BURN_TURNS]
		"corner_roost": return "Land: %d damage, once per fight." % Balance.ROOST_LAND_DAMAGE
		"corner_catapult": return "Pass: hurls back 1 trap for %d. Land: all beside it." % Balance.CATAPULT_DAMAGE
		"corner_frost": return "Pass: %d damage. Land: the monster loses %d turns." % [Balance.FROST_PASS_DAMAGE, Balance.FROST_TURNS]
		"corner_storm": return "Per trap on the ring. Pass: %d damage. Land: %d." % [Balance.STORM_PASS_DAMAGE, Balance.STORM_LAND_DAMAGE]
		"corner_portal": return "Land: jump to the corner across the ring and use it."
	return ""

func _on_roll() -> void:
	if playing or c.phase != "roll":
		return
	c.roll()
	main.refresh()

func _on_reroll() -> void:
	if playing or not c.can_reroll():
		return
	c.reroll()
	main.refresh()

## The witch picks a place for her keg, or keeps it after all.
func _on_throw() -> void:
	if playing or not c.can_throw():
		return
	throwing = not throwing
	_rebuild_buttons()
	_update_frames()
	queue_redraw()

func _on_continue() -> void:
	if playing:
		return
	run.finish_fight()
	main.refresh()

func _on_skip() -> void:
	if playing or not _picking():
		return
	if c.phase == "win_pick":
		c.skip_win_pick()
	elif c.tower_due:
		c.skip_tower()
	else:
		return
	_after_win_pick()

## On to the banked level-ups (their cards pop in afresh), or to the map.
func _after_win_pick() -> void:
	chosen = ""
	hover_card = ""
	reward_t = 0.0
	run.finish_fight()
	main.refresh()

## Takes back the first space of a Swap; the card stays picked.
func _on_swap_cancel() -> void:
	swap_first = -1
	_rebuild_buttons()
	_update_frames()
	queue_redraw()

func _rcard_rect(i: int) -> Rect2:
	var n := maxi(c.offer.size(), 1)
	var total := n * RCARD.x + (n - 1) * RCARD_GAP
	return Rect2(Vector2(640.0 - total / 2.0 + i * (RCARD.x + RCARD_GAP), RCARD_Y), RCARD)

func _on_card_hover(r: String) -> void:
	if hover_card == r:
		return
	hover_card = r
	_update_frames()
	queue_redraw()

func _on_card(r: String) -> void:
	if playing:
		return
	Sfx.play("card")
	var i: int = c.offer.find(r)
	if i >= 0:
		fly_card = r
		fly_from = _rcard_rect(i)
		fly_t = 0.0
	hover_card = ""
	chosen = r
	last_key = ""
	_rebuild_buttons()
	_update_frames()
	queue_redraw()

# ------------------------------------------------------------------ targets and input

## board index where the move really stops (a Wall can stop it early) -> cheapest option
func _targets() -> Dictionary:
	var t := {}
	if c.phase == "pick" and not playing and not throwing:
		for o in c.options():
			var land: int = c.preview(o["steps"])["landed"]
			var cur = t.get(land)
			if cur == null or o["cost"] < cur["cost"]:
				t[land] = o
	return t

func _place_targets() -> Array:
	if playing:
		return []
	if _picking() and chosen != "":
		return _card_targets(chosen)
	if c.phase == "forge":
		return LevelUp.targets("upgrade", run.board)
	return []

## What card r does to the sets of three if it goes on entry id: {gained, lost}, see Board.set_change.
func _card_set_change(r: String, id: int) -> Dictionary:
	if r == "swap":   # known once the first space is picked
		return run.board.swap_change(swap_first, id)
	if LevelUp.TOWERS.has(r):
		return run.board.tower_change(id, LevelUp.TOWERS[r])
	var type := ""
	if r == "demolish":
		type = "P"
	elif _is_win_card(r):
		type = WinPick.type_of(r)
	return run.board.set_change(id, type) if type != "" else {"gained": [], "lost": []}

## Places are green; gold where the card completes a set.
func _place_colour(r: String, id: int) -> Color:
	return UI.GOLD if not _card_set_change(r, id)["gained"].is_empty() else UI.GOOD

const KEG_COL := Color("#ff8a2a")

func _update_frames() -> void:
	var list: Array = []
	var t := _targets()
	for i in t:
		if hover_die < 0 or i == b3.hover:   # the mouse is on a die or its button: only where that one lands
			list.append({"i": i, "col": UI.GOLD if t[i]["cost"] == 0 else UI.NUDGE})
	if throwing and not playing:
		for id in c.keg_targets():
			list.append({"i": run.board.index_of(id), "col": KEG_COL})
	var places := _place_targets()
	for id in places:
		list.append({"i": run.board.index_of(id), "col": _place_colour(chosen, id)})
	if swap_first >= 0:
		list.append({"i": run.board.index_of(swap_first), "col": UI.NUDGE})
	if _picking() and chosen == "" and hover_card != "" and not playing:
		for id in _card_targets(hover_card):
			list.append({"i": run.board.index_of(id), "col": _place_colour(hover_card, id)})
	b3.set_frames(list)
	b3.set_fit_rect(REWARD_FIT if _picking() and chosen == "" else Board3D.FIT_RECT)

func screen_pos_of(i: int) -> Vector2:
	return b3.cam.project(b3.space_top(i))

## Camera control: drag with the right (or middle) button to pan, the wheel to zoom, R to reset.
## Works during playback too.
func _camera_input(ev: InputEvent) -> bool:
	if ev is InputEventMouseMotion and ev.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		b3.pan_by(ev.relative)
		return true
	if ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				b3.zoom_by(0.9)
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				b3.zoom_by(1.1)
				return true
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				return true
	return false

## Fingers on the screen: two pinch to zoom in and move the view, and one drags it while it is zoomed in.
## Pinched back out, the view is as it was.
var fingers := {}            # index -> where it is
var finger_from := Vector2.ZERO
var gesture := false         # these fingers move the view, so letting go is not a tap
const DRAG_FROM := 24.0      # a finger that moves less than this is a tap

## A finger that comes up over the pause menu or another app isn't seen here.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		fingers.clear()

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if not ev.pressed:
			fingers.erase(ev.index)
			if fingers.size() < 2 and b3.user_zoom >= 1.0:
				b3.reset_view()
			return
		if fingers.is_empty():
			finger_from = ev.position
		gesture = not fingers.is_empty()
		fingers[ev.index] = ev.position
	elif ev is InputEventScreenDrag and fingers.has(ev.index):
		var was: Vector2 = fingers[ev.index]
		if fingers.size() == 2:
			var other: Vector2 = fingers[fingers.keys().filter(func(k): return k != ev.index)[0]]
			var k := b3.cam.scale() / b3.view_goal().scale()   # the camera may still be on its way
			var before := b3.user_zoom
			b3.zoom_by(maxf(was.distance_to(other), 1.0) / maxf(ev.position.distance_to(other), 1.0))
			# what was between the fingers stays between them
			var mid := size / 2.0
			b3.pan_by((((ev.position + other) / 2.0 - mid) * b3.user_zoom / before - ((was + other) / 2.0 - mid)) * k)
		elif fingers.size() == 1 and b3.user_zoom < 1.0 and (gesture or ev.position.distance_to(finger_from) > DRAG_FROM):
			gesture = true
			b3.pan_by(ev.position - was)
		fingers[ev.index] = ev.position

func _gui_input(ev: InputEvent) -> void:
	if Touch.is_tap(ev):   # a tap counts when the finger comes up, so that a pinch can't make a move
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and not gesture:
			_press(ev.position, true)
		return
	if _camera_input(ev):
		return
	if ev is InputEventMouseMotion:
		mouse = ev.position
		var h := -1 if playing else b3.pick_space(ev.position)
		var hd := b3.pick_die(ev.position) if not playing and not throwing and c != null and c.phase == "pick" else -1
		if hd >= 0:
			h = -1   # the die wins over the space under it
		if h != hover or hd != hover_die:
			hover = h
			var frames := hd != hover_die
			hover_die = hd
			b3.hover = h if hd < 0 else c.preview(c.dice[hd] + c.wind)["landed"]
			if frames:
				_update_frames()
			queue_redraw()
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_press(ev.position, false)

func _press(at: Vector2, tap: bool) -> void:
	mouse = at   # a tap has no hover before it
	queue_redraw()
	if UI.HELP.has_point(mouse):
		return
	if playing:
		speed = 4.0
		return
	if throwing:
		var on := b3.pick_space(at)
		if on >= 0 and c.throw_keg(run.board.id_at(on)):
			throwing = false
			main.refresh()
		return
	if c.phase == "pick":
		var k := b3.pick_die(at)
		if k >= 0 and k < c.dice.size():
			for o in c.options():
				if o["die"] == k and o["nudge"] == 0:
					Sfx.play("click")
					c.play(o)
					main.refresh()
					return
	var hit := b3.pick_space(at)
	var first := false
	if tap:   # a finger can't hover: the first tap shows what a space does
		first = hit != hover
		hover = hit
		b3.hover = hit
	if hit < 0:
		return
	if c.phase == "pick":
		var t := _targets()
		if t.has(hit) and not (first and t[hit]["cost"] > 0):   # a nudge's price shows before it is paid
			Sfx.play("click")
			c.play(t[hit])
			main.refresh()
	elif c.phase == "win_pick" and chosen != "":
		var id := run.board.id_at(hit)
		if c.choose_win_card(chosen, id):
			Sfx.play("place")
			placed_id = id
			_after_win_pick()
	elif c.phase == "reward" and chosen != "":
		var id := run.board.id_at(hit)
		if chosen == "swap" and swap_first < 0:   # the first of the two
			if id in _place_targets():
				Sfx.play("click")
				swap_first = id
				_rebuild_buttons()
				_update_frames()
				queue_redraw()
			return
		if id == swap_first:   # clicked again: take it back
			Sfx.play("undo")
			_on_swap_cancel()
			return
		var done := c.choose_reward(chosen, swap_first, id) if chosen == "swap" else c.choose_reward(chosen, id)
		if done:
			Sfx.play({"upgrade": "hammer", "demolish": "trap_break"}.get(chosen, "place"))
			placed_id = id if run.board.index_of(id) >= 0 else -1
			chosen = ""
			swap_first = -1
			if c.phase == "won" and c.banked == 0:
				run.finish_fight()   # last reward picked: on to the map
			main.refresh()
	elif c.phase == "forge":
		if c.choose_forge(run.board.id_at(hit)):
			Sfx.play("hammer")
			placed_id = run.board.id_at(hit)
			main.refresh()

func _unhandled_input(ev: InputEvent) -> void:
	if throwing and ev.is_action_pressed("ui_cancel"):
		_on_throw()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var pan := {KEY_LEFT: Vector2(60, 0), KEY_A: Vector2(60, 0), KEY_RIGHT: Vector2(-60, 0), KEY_D: Vector2(-60, 0),
			KEY_UP: Vector2(0, 60), KEY_W: Vector2(0, 60), KEY_DOWN: Vector2(0, -60), KEY_S: Vector2(0, -60)}
		if pan.has(ev.keycode):
			b3.pan_by(pan[ev.keycode])
			get_viewport().set_input_as_handled()
			return
		match ev.keycode:
			KEY_R:
				b3.reset_view()
			KEY_T:
				_on_throw()
			KEY_EQUAL, KEY_KP_ADD:
				b3.zoom_by(0.9)
			KEY_MINUS, KEY_KP_SUBTRACT:
				b3.zoom_by(1.1)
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
			if e["src"] == "attack" and e.get("charge_used", 0) > 0:
				# the kegs go into the cannon; a primed Attack keeps one lit
				shown["charge"] = mini(e["charge_used"], Balance.PRIMED_KEEP) if e.get("primed", false) else 0
		"hit_player":
			shown["hp"] = e["hp"]
			shown["block"] = e["block"]
		"heal":
			shown["hp"] = e["hp"]
		"block":
			shown["block"] = e["total"]
		"charge":
			var old: int = shown.get("charge", 0)
			var now: int = e["total"]
			if not instant:
				if now > old:   # a keg drops into each new slot
					for k in range(old, mini(now, keg_drop.size())):
						keg_drop[k] = 0.0
				elif now < old and e.get("why", "") != "attack":   # spent: the kegs puff away
					for k in range(now, old):
						_puff(_keg_pos(k))
			shown["charge"] = now
		"tokens":
			shown["tokens"] = e["total"]
		"level_banked":
			shown["banked"] = e["banked"]
			shown["level"] = e["level"]
			shown["max_hp"] = e["max_hp"]
			shown["hp"] = e["hp"]
		"intent":
			shown_intent = e["glyphs"]
			shown_intent_words = e["text"]
			shown_target = e["target"]
		"banner":
			shown["banner"] = e["on"]
		"burn":
			shown["burn"] = e["n"]
		"freeze", "frozen":
			shown["frozen"] = e["n"]
		"clear":
			shown["banner"] = false
			shown["burn"] = 0
			shown["frozen"] = 0
		"card":
			cards_shown.append(e["card"])
			if not instant:
				card_t = 0.0
		"roll":
			if not e.get("reroll", false):
				cards_shown = []
				card_peek = 0.0

func _play_events() -> void:
	playing = true
	fresh.clear()
	speed = 1.0
	hover = -1
	hover_die = -1
	b3.hover = -1
	b3.set_frames([])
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

## The timers stop while the game is paused.
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec / speed, false).timeout

## Hit freeze: a short stop on impact (off with Reduce shake).
func _freeze() -> void:
	if not Settings.reduce_shake:
		await get_tree().create_timer(0.06, false).timeout

func _idx(e: Dictionary) -> int:
	if e.has("id") and run.board.index_of(e["id"]) >= 0:
		return run.board.index_of(e["id"])
	return e.get("at", e.get("to", 0))

func _play_one(e: Dictionary) -> void:
	var s := speed
	match e["t"]:
		"roll":
			Sfx.play("dice")
			var d := b3.throw_dice(e["dice"], c.turns, s, 1 if e.get("reroll", false) else 0)
			b3.set_frames([])
			await _wait(d)
		"move":
			b3.show_dice([])
		"double_step":
			Sfx.play("set")
			b3.show_dice(e["dice"])
			_float_at(b3.knight_head(), "{die}{die}", UI.GOLD_INK, 26)
			await _wait(0.4)
		"step":
			var i := _idx(e)
			if e.get("back", false) or e.get("slide", false):
				Sfx.play("slide")
				b3.slide_knight(i, 0.16, s)
				await _wait(0.17)
			else:
				b3.hop_knight(i, 0.25, s)
				await _wait(0.26)
				Sfx.play("step")
		"teleport":
			Sfx.play("poof")
			b3.poof_knight(_idx(e), s)
			await _wait(0.4)
		"pass":
			await _play_pass(e)
		"land":
			await _play_land(e)
		"hit_enemy":
			b3.set_frames([])
			if e["src"] == "battery":   # a quick volley, gun after gun
				s = speed * 2.0
				_cannon_at = _idx(e)
			elif e["src"] == "ballista" or e["src"] == "attack" and e.get("again", false):
				_cannon_at = _idx(e)
			var big: bool = e["src"] in ["attack", "cannon", "ballista", "dragon", "keg"] or e["src"] in ["wizard", "storm"] and e.get("land", false)
			var used: int = e.get("charge_used", 0) if big else 0
			var kept: int = mini(used, Balance.PRIMED_KEEP) if e.get("primed", false) else 0
			if e["src"] in ["attack", "attack_up", "battery", "ballista"] and _cannon_at >= 0:
				if used > kept:   # the lit kegs empty with a puff and roll into the cannon
					for k in range(kept, used):
						_puff(_keg_pos(k))
						rolling.append({"k": k, "i": _cannon_at, "t": 0.0, "delay": 0.07 * (k - kept)})
					Sfx.play("fuse")
					await _wait(0.4 + 0.07 * (used - kept - 1))
				if kept > 0:
					keg_kept = 0.0
				var fly := b3.fire_cannon(_cannon_at, big, s, used)
				_cannon_at = -1
				if fly > 0.0:
					Sfx.play("ballista" if e["src"] == "ballista" else ("cannon_big" if big else "cannon"))
					b3.shake(2.0 + 1.5 * used)
					await _wait(fly * speed / s)
			elif TOWER_COL.has(TOWER_SRC.get(e["src"], "")):   # a spell, a splash of oil or a breath of fire
				Sfx.play({"wizard": "magic", "cauldron": "oil", "dragon": "dragon", "catapult": "ballista", "frost": "freeze", "storm": "thunder"}[e["src"]])
				for id in e.get("traps", []):   # the traps feed the Storm Spire
					b3.burst(b3.space_top(run.board.index_of(id)) + Vector3(0, 0.3, 0), [TOWER_COL["storm"], Color.WHITE], 5, 1.4)
				await _wait(b3.throw_from(b3.space_top(_idx(e)) + Vector3(0, 1.3, 0), TOWER_COL[TOWER_SRC[e["src"]]], big, speed))
			elif e["src"] == "keg":
				await _wait(b3.throw_from(b3.space_top(_idx(e)) + Vector3(0, 0.4, 0), KEG_COL, true, speed))
			elif e["src"] == "burn":
				Sfx.play("fire")
				b3.burst(b3.enemy_mid(), FIRE, 12, 1.4)
			elif e["src"] == "archer":
				Sfx.play("arrow")
			elif e["src"] == "cannon":
				Sfx.play("cannon_big")
			Sfx.play("impact_big" if big else "impact")
			await _freeze()
			b3.flinch_enemy(big, speed)
			b3.shake((9.0 if big else 4.0) + 2.0 * used)
			bar_shake["enemy"] = 1.0
			var txt := ("{fire}-%d" if e["src"] == "burn" else "-%d") % e["dmg"]
			if used > 0:   # the damage as its parts: the cannon + the kegs
				var kegs: int = used * (Balance.CANNON_PER_CHARGE if e["src"] == "cannon" else Balance.ATTACK_PER_CHARGE)
				if kegs < e["dmg"]:
					txt = "%d + %d" % [e["dmg"] - kegs, kegs]
			_float_at(b3.enemy_head() + Vector3(0, 0.1, 0), txt, UI.HURT, (54 if big else 36) + 4 * used, true)
			await _wait((0.38 if big else 0.22) * speed / s)
		"hit_player":
			if e["dmg"] <= 0 and e["blocked"] <= 0:
				return
			var land: bool = e.get("land", false)
			if e["dmg"] > 0:
				Sfx.play("hurt_big" if land else "hurt")
				await _freeze()
				b3.hurt_knight(land, speed)
				b3.shake(10.0 if land else 5.0)
				flash = 1.0 if land else 0.6
				bar_shake["you"] = 1.0
				_float_at(b3.knight_head(), "-%d" % e["dmg"], UI.HURT, 50 if land else 36, true)
			if e["blocked"] > 0:
				Sfx.play("blocked")
				_float_at(b3.knight_head() + Vector3(0, 0.35, 0), "-%d{shield}" % e["blocked"], UI.BLOCK_INK, 24)
			await _wait(0.4 if land else 0.24)
		"set":
			Sfx.play("set")
			var names: Array = e["families"].map(func(f): return SET_GLYPH[f])
			_float_at(b3.space_top(_idx(e)) + Vector3(0, 0.6, 0), "{set}" + "".join(names), UI.GOLD_INK, 28)
			b3.burst(b3.knight.position + Vector3(0, 0.3, 0), [UI.GOLD, BoardLayout.space_colour(e["families"][0])], 8, 1.3)
			await _wait(0.2)
		"banner":
			Sfx.play("banner")
			_float_at(b3.knight_head() + Vector3(0, 0.3, 0), "{banner}x2", UI.GOLD_INK, 30)
			await _wait(0.3)
		"burn":
			Sfx.play("oil")
			await _wait(b3.throw_from(b3.space_top(_idx(e)) + Vector3(0, 1.3, 0), TOWER_COL["cauldron"], true, speed))
			Sfx.play("fire")
			b3.burst(b3.enemy_mid(), FIRE, 16, 1.6)
			_float_at(b3.enemy_head() + Vector3(0, 0.1, 0), "{fire}%d" % e["n"], UI.HURT_INK, 34)
			await _wait(0.3)
		"freeze":
			Sfx.play("freeze")
			await _wait(b3.throw_from(b3.space_top(_idx(e)) + Vector3(0, 1.3, 0), TOWER_COL["frost"], true, speed))
			b3.set_frozen(true)
			b3.burst(b3.enemy_mid(), [TOWER_COL["frost"], Color.WHITE], 16, 1.6)
			_float_at(b3.enemy_head() + Vector3(0, 0.1, 0), "{ice}%d" % e["n"], UI.BLOCK_INK, 34)
			await _wait(0.3)
		"frozen":
			Sfx.play("freeze")
			b3.flinch_enemy(false, s)
			_float_at(b3.enemy_head(), "{ice}{no}", UI.BLOCK_INK, 32)
			await _wait(0.4)
			b3.set_frozen(e["n"] > 0)
		"throw":
			Sfx.play("trap_break")
			b3.remove_hazard(e["id"], true)
			await _wait(0.12)
		"milestone":
			var m: Dictionary = Unlocks.LIST[e["id"]]
			Sfx.play("level_up")
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [UI.GOLD, Color.WHITE], 16, 1.8)
			_float_at(b3.knight_head() + Vector3(0, 0.35, 0), "{tower}%s unlocked!" % m["name"], UI.GOLD_INK, 32)
			await _wait(1.0)
		"heal":
			Sfx.play("heal")
			_float_at(b3.knight_head(), "+%d{heart}" % e["n"], UI.GOOD_INK, 26)
			await _wait(0.2)
		"block":
			if e["n"] > 0:
				Sfx.play("shield")
				_float_at(b3.knight_head(), "+%d{shield}" % e["n"], UI.BLOCK_INK, 26)
				await _wait(0.2)
		"keg":
			Sfx.play("fuse")
			await _wait(b3.add_keg(e["id"], true, s))
			Sfx.play("keg")
			await _wait(0.15)
		"boom":
			Sfx.play("cannon_big")
			b3.remove_keg(e["id"], true)
			if e["trap"] != "":
				b3.remove_hazard(e["id"], true)
			b3.shake(6.0)
			await _wait(0.12)
		"keg_tick":
			if e["kegs"].size() > 0:
				b3.grow_kegs(s)
				await _wait(0.2)
		"charge":
			if e.get("why", "") == "throw":   # the keg itself is on its way
				return
			if e["n"] > 0:
				Sfx.play("keg")
			elif not e.get("why", "") in ["attack", "cannon"]:   # spent on something other than a shot
				Sfx.play("fizzle")
			if e.get("why", "") != "attack":
				_float_at(b3.knight_head() + Vector3(0, 0.2, 0), ("+%d{keg}" if e["n"] > 0 else "%d{keg}") % e["n"], UI.CHARGE_INK, 22)
				await _wait(0.15)
		"tokens":
			if e["n"] > 0:   # spending one shows on the plate
				Sfx.play("token")
				_float_at(b3.knight_head() + Vector3(0, 0.2, 0), "+%d{token}" % e["n"], UI.GOLD_INK, 26)
				await _wait(0.2)
		"level_banked":
			Sfx.play("level_up")
			b3.wave_flag()
			_float_at(b3.knight_head() + Vector3(0, 0.3, 0), "+1{star}", UI.GOLD_INK, 30)
			await _wait(0.45)
		"wall_stop":
			Sfx.play("wall_stop")
			_float_at(b3.hazard_top(e["id"]), "{stop}", UI.TEXT, 30)
			b3.shake(4.0)
			await _wait(0.25)
		"trap_break":
			Sfx.play("trap_break")
			b3.remove_hazard(e["id"], true)
			b3.shake(6.0 if e["hazard"] == "wall" else 3.0)
			await _wait(0.3)
		"stagger":
			Sfx.play("stagger")
			b3.flinch_enemy(true, s)
			_float_at(b3.enemy_head(), "{big_spikes}{no}", UI.GOOD_INK, 32)
			await _wait(0.45)
		"rot":
			Sfx.play("curse")
			_float_at(b3.knight_head(), "{rot}{nokeg}", UI.CHARGE_INK, 26)
			await _wait(0.3)
		"ooze":
			Sfx.play("goo")
			_float_at(b3.knight_head(), "{ooze}{nonudge}", UI.NUDGE_INK, 26)
			await _wait(0.3)
		"enemy":
			Sfx.play("growl")
			if e.get("frenzy", false):
				_float_at(b3.enemy_head(), "Frenzy!", UI.HURT_INK, 26)
			b3.windup_enemy(false, s)
			await _wait(0.28)
		"rest":
			_float_at(b3.enemy_head(), "{dots}", UI.TEXT, 30)
			await _wait(0.4)
		"howl":
			Sfx.play("windup")
			b3.windup_enemy(true, s)
			_float_at(b3.knight_head(), "{wind}+%d" % e["n"], UI.NUDGE_INK, 30)
			await _wait(0.5)
		"breath":
			Sfx.play("windup")
			b3.windup_enemy(true, s)
			for id in e["ids"]:
				b3.fly_cubes(id, s)
			await _wait(0.42)
			Sfx.play("trap_build")
			b3.set_board(run.board, true)
			b3.shake(6.0)
			await _wait(0.4)
		"thaw":
			Sfx.play("unlock")
			b3.set_board(run.board, true)
			await _wait(0.2)
		"windup":
			Sfx.play("windup")
			b3.windup_enemy(true, s)
			_float_at(b3.enemy_head(), "{dots}", UI.TEXT, 30)
			await _wait(0.45)
		"build":
			b3.windup_enemy(false, s)
			b3.fly_cubes(e["id"], s)
			await _wait(0.42)
			Sfx.play("goo" if e["hazard"] == "ooze" else "trap_build")
			b3.add_hazard(e["id"], e["hazard"], 0, true, speed)
			fresh[e["id"]] = Enemies.hazard_glyphs({"kind": e["hazard"], "pass": e["pass"], "land": e["land"], "slide": e.get("slide", 0)})
			b3.shake(3.0)
			await _wait(0.4)
		"strengthen":
			b3.windup_enemy(false, s)
			b3.fly_cubes(e["id"], s)
			await _wait(0.42)
			Sfx.play("trap_build")
			b3.strengthen_hazard(e["id"], e["level"], speed)
			if b3.hz.has(e["id"]):
				fresh[e["id"]] = Enemies.hazard_glyphs({"kind": e["hazard"], "pass": e["pass"], "land": e["land"]})
			_float_at(b3.hazard_top(e["id"]), "{%s}+" % e["hazard"], UI.HURT_INK, 26)
			await _wait(0.4)
		"build_fail", "lock_fizzle":
			Sfx.play("fizzle")
			_float_at(b3.enemy_head(), "{no}", UI.DIM, 26)
			await _wait(0.3)
		"shove":
			Sfx.play("shove")
			b3.windup_enemy(false, s)
			_float_at(b3.knight_head(), "{shove}", UI.HURT_INK, 32)
			b3.shake(4.0)
			await _wait(0.2)
		"lock":
			Sfx.play("lock")
			b3.add_lock(e["id"], true, s)
			await _wait(0.35)
		"unlock":
			Sfx.play("unlock")
			b3.remove_lock(e["id"])
		"jam":
			Sfx.play("bolt")
			b3.windup_enemy(false, s)
			b3.set_board(run.board, true)
			_float_at(b3.space_top(_idx(e)) + Vector3(0, 0.6, 0), "{nobolt}", UI.HURT_INK, 30)
			await _wait(0.35)
		"unjam":
			Sfx.play("unlock")
			b3.set_board(run.board, true)
			_float_at(b3.space_top(run.board.index_of(e["id"])) + Vector3(0, 0.6, 0), "{bolt}", UI.GOLD_INK, 28)
		"event_move":
			b3.set_banner(e["id"], true, s)
			await _wait(0.3)
		"intent":
			b3.set_intent(e["target"])
		"card":
			Sfx.play("card")
			await _wait(0.75)
		"sweep":
			Sfx.play("trap_break")
			for id in e["ids"]:
				b3.remove_hazard(id, true)
			await _wait(0.3)
		"win":
			await _freeze()
			Sfx.play("enemy_fall")
			Music.play("")   # room for the win's tune
			b3.break_enemy()
			b3.shake(12.0)
			_float_at(b3.enemy_head(), "Victory!", UI.GOLD_INK, 46)
			await _wait(0.35)
			Sfx.play("win")
			await _wait(0.65)
			Music.play(Music.for_run(run))
		"death":
			Sfx.play("knight_fall")
			Music.play("")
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

const TOWER_COL := {"battery": Color("#6b7284"), "banner": Color("#b5369c"), "wizard": Color("#7a5cf0"),
	"cauldron": Color("#ff9a2e"), "roost": Color("#d8432f"),
	"catapult": Color("#8a5a33"), "frost": Color("#6fd0f5"), "storm": Color("#ffe45e"), "portal": Color("#b14cf0")}
const TOWER_SRC := {"wizard": "wizard", "cauldron": "cauldron", "dragon": "roost", "catapult": "catapult",
	"frost": "frost", "storm": "storm"}   # damage source -> its tower
const FIRE := [Color("#ff8a2a"), Color("#ffd45e"), Color("#e0523f")]

func _play_pass(e: Dictionary) -> void:
	match e["what"]:
		"crack":
			Sfx.play("trap_break")
			b3.jab_hazard(e["id"], speed)
		"spikes", "big_spikes":
			Sfx.play("spikes")
			b3.jab_hazard(e["id"], speed)
		"attack_up":
			_float_at(b3.space_top(_idx(e)) + Vector3(0, 0.6, 0), "{hit}", UI.HURT_INK, 24)
			_cannon_at = _idx(e)
		"defend_up":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [UI.COL_D, Color.WHITE], 6, 1.2)
		"charge_up":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [UI.COL_C, Color.WHITE], 6, 1.2)
		"archer":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [BoardLayout.space_colour("R"), Color.WHITE], 6, 1.2)
		"kitchen":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [BoardLayout.space_colour("H"), Color.WHITE], 6, 1.2)
		"shrine":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [Color("#8ff0d0"), Color.WHITE], 8, 1.2)
		"forge":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [Color("#ff8a2a"), Color("#ffd45e")], 8, 1.2)
		"battery", "banner", "wizard", "cauldron", "catapult", "frost", "storm":
			b3.burst(b3.knight.position + Vector3(0, 0.5, 0), [TOWER_COL[e["what"]], Color.WHITE], 8, 1.2)

func _play_land(e: Dictionary) -> void:
	var w: String = e["what"]
	match w:
		"A":
			b3.lunge_knight(speed)
			_cannon_at = _idx(e)
			await _wait(0.12)
		"D", "C", "R", "X", "K", "H", "L", "start", "shrine", "forge", "battery", "banner", "wizard", "cauldron", "roost", "catapult", "frost", "storm", "portal":
			b3.stomp_knight(speed)
			if w == "forge":
				Sfx.play("hammer")
			var col: Color = TOWER_COL[w] if TOWER_COL.has(w) else {"D": UI.COL_D, "C": UI.COL_C, "start": UI.GOLD, "shrine": Color("#8ff0d0"), "forge": Color("#ff8a2a"),
				"L": BoardLayout.space_colour("L"), "R": BoardLayout.space_colour("R"), "X": BoardLayout.space_colour("X"), "K": BoardLayout.space_colour("K"),
				"H": BoardLayout.space_colour("H")}[w]
			b3.burst(b3.knight.position + Vector3(0, 0.3, 0), [col, Color.WHITE], 8, 1.3)
			await _wait(0.1)
		"empty", "P":
			_float_at(b3.knight_head(), "{plot}", UI.DIM, 24)
			await _wait(0.2)
		"locked":
			_float_at(b3.knight_head(), "{lock}", UI.DIM, 28)
			await _wait(0.25)
		"event":
			_float_at(b3.knight_head() + Vector3(0, 0.2, 0), "{card}", UI.GOLD_INK, 32)
			b3.wave_flag()
			await _wait(0.2)
		_:
			b3.stomp_knight(speed)
			if b3.hz.has(e["id"]):
				if w in ["spikes", "big_spikes"]:
					Sfx.play("spikes")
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
	if c != null and _picking() and not playing:
		reward_t += dt
		if chosen == "" or fly_t < 0.5:
			queue_redraw()
	else:
		reward_t = 0.0
	if fly_t < 9.0:
		fly_t += dt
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
	choice_t += dt
	for b in dyn:
		if b is ChoiceButton:
			b.lit = b.get_meta("i") == b3.hover
	var over := not cards_shown.is_empty() and (_cards_rect().has_point(mouse) or _tab_rect().has_point(mouse))
	card_peek = move_toward(card_peek, 1.0 if over else 0.0, dt * 5.0)
	var goal_blk := float(shown.get("block", run.block))
	blk_anim = move_toward(blk_anim, goal_blk, dt * maxf(12.0, absf(goal_blk - blk_anim) * 5.0))
	for k in keg_drop.size():
		keg_drop[k] += dt
	keg_kept += dt
	var kp: Array = []
	for pf in puffs:
		pf["t"] += dt
		if pf["t"] < 0.5:
			kp.append(pf)
	puffs = kp
	var kr: Array = []
	for r in rolling:
		r["t"] += dt * speed
		if r["t"] < r["delay"] + 0.4:
			kr.append(r)
	rolling = kr
	queue_redraw()

# ------------------------------------------------------------------ HUD

func _draw() -> void:
	c = run.combat
	if c == null or b3 == null or b3.lay.is_empty():
		return
	var cam := b3.cam
	_taken.clear()
	_draw_enemy_hud(cam)
	_keep_dice_clear(cam)
	_draw_board_tags(cam)
	_draw_target_labels(cam)
	_draw_hover_name(cam)
	_draw_floaters(cam)
	_draw_cards()
	_draw_plate()
	_draw_foe_plate(b3.enemy_colour())
	_draw_rolling(cam)
	_draw_tip()
	_draw_help()
	if flash > 0.0:
		var col := Color(0.85, 0.1, 0.1, 0.45 * flash)
		for r in [Rect2(0, 0, 1280, 18), Rect2(0, 702, 1280, 18), Rect2(0, 18, 18, 684), Rect2(1262, 18, 18, 684)]:
			Pnt.rect(self, r, col)

func _draw_board_tags(cam: IsoCam) -> void:
	# The board stays free of tags: the dice's buttons say what a move brings. A tag shows what the space
	# under the mouse does, unless the dice reach it (see _draw_target_labels), and what was just built.
	var ch: int = shown.get("charge", run.charge)
	if hover >= 0 and hover < run.board.size() and not playing and not _targets().has(hover):
		_draw_space_tag(cam, hover, ch)
	_draw_set_tags(cam)
	for id in fresh if playing else {}:
		var i := run.board.index_of(id)
		if i >= 0 and b3.hz.has(id):
			_wall_badge(cam, i, i, true, fresh[id], UI.HURT_INK, UI.PANEL, 16)

## What space i does with `ch` Charge, on a small tag on the courtyard side of the wall.
func _draw_space_tag(cam: IsoCam, i: int, ch: int) -> void:
	var e: Dictionary = run.board.entries[i]
	if c.lock.has(e["id"]):
		_court_badge(cam, i, "{lock}%d" % c.lock[e["id"]], UI.DIM, UI.PANEL)
		return
	if c.hazards.has(e["id"]) or c.kegs.has(e["id"]):   # the name says it all
		return
	match e["type"]:   # what these towers do changes during the fight
		"wizard":
			_court_badge(cam, i, "%d{hit}  {pass}%d" % [Combat.wizard_damage(ch, true),
				Combat.wizard_damage(ch, false)], UI.HURT_INK, Color("#fffdf6"))
		"cauldron":
			_court_badge(cam, i, "%d{fire}%d{turn}  {pass}%d" % [Balance.BURN_DAMAGE, Balance.BURN_TURNS,
				Balance.CAULDRON_PASS_DAMAGE], UI.HURT_INK, Color("#fffdf6"))
		"roost":
			_court_badge(cam, i, "{no}" if c.roosts_used.has(e["id"]) else "%d{hit}" % Balance.ROOST_LAND_DAMAGE,
				UI.HURT_INK, Color("#fffdf6"))
		"catapult":
			_court_badge(cam, i, "%d{hit}  {pass}%d" % [c.catapult_traps(i, true).size() * Balance.CATAPULT_DAMAGE,
				c.catapult_traps(i, false).size() * Balance.CATAPULT_DAMAGE], UI.HURT_INK, Color("#fffdf6"))
		"frost":
			_court_badge(cam, i, "%d{ice}  {pass}%d" % [Balance.FROST_TURNS, Balance.FROST_PASS_DAMAGE],
				UI.BLOCK_INK, Color("#fffdf6"))
		"storm":
			_court_badge(cam, i, "%d{hit}  {pass}%d" % [Combat.storm_damage(c.hazards.size(), true),
				Combat.storm_damage(c.hazards.size(), false)], UI.HURT_INK, Color("#fffdf6"))
		"portal":
			_court_badge(cam, i, "{portal}{go}", UI.CHARGE_INK, Color("#fffdf6"))
	if e["type"] == "battery":   # its damage changes with the guns beside it
		_court_badge(cam, i, "%d{hit}  {pass}%d" % [c.battery_shots(i, true) * Balance.BATTERY_LAND_DAMAGE,
			c.battery_shots(i, false) * Balance.BATTERY_PASS_DAMAGE], UI.HURT_INK, Color("#fffdf6"))
	if e["corner"] or not e["type"] in Board.FILLABLE:
		return
	var twice := " x2" if c.works_twice(i) else ""   # after a Banner
	var up := run.board.up_at(i)
	var txt := ""
	var ink := UI.TEXT
	match e["type"]:
		"A":
			var dmg: int = (Balance.ATTACK_UP_BASE if up else Balance.ATTACK_BASE) + Balance.ATTACK_PER_CHARGE * c.attack_charge(ch)
			txt = "%d{hit}" % dmg + twice + ("  {pass}%d" % Balance.ATTACK_UP_PASS_DAMAGE if up else "")
			ink = UI.HURT_INK
		"D":
			txt = "+%d{shield}" % (Balance.DEFEND_UP_BLOCK if up else Balance.DEFEND_BLOCK) + twice \
				+ ("  {pass}%d" % Balance.DEFEND_UP_PASS_BLOCK if up else "")
			ink = UI.BLOCK_INK
		"C":
			txt = "+%d{keg}" % (Balance.CHARGE_UP_GAIN if up else Balance.CHARGE_GAIN) + twice \
				+ ("  {pass}%d" % Balance.CHARGE_UP_PASS_GAIN if up else "")
			ink = UI.CHARGE_INK
		"R":
			txt = "%d{hit}%s  {pass}%d" % [Combat.archer_damage(up, true), twice, Combat.archer_damage(up, false)]
			ink = UI.GOOD_INK
		"K":
			txt = "%d{hit}" % Combat.cannon_damage(ch, up) + twice if ch > 0 or up else "{nokeg}"
			ink = UI.HURT_INK
		"L":
			txt = "%d{hit}/{space}" % Combat.ballista_damage(1, up)
			ink = UI.HURT_INK
		"H":
			txt = "+%d{heart}%s  {pass}%d" % [Combat.kitchen_heal(up, true), twice, Combat.kitchen_heal(up, false)]
			ink = UI.GOOD_INK
		"X":
			txt = "{nobolt}" if run.board.jam.has(e["id"]) else "{plus}{space}{plus}"
			ink = UI.HURT_INK if run.board.jam.has(e["id"]) else UI.GOLD_INK
	var bonus := _set_glyphs(i)
	if bonus != "":
		txt += "  {set}" + bonus
	_court_badge(cam, i, txt, ink, Color("#fffdf6") if not up else Color("#fff1c2"))

## The name of the space under the mouse, over everything else on the board.
func _draw_hover_name(cam: IsoCam) -> void:
	if hover >= 0 and hover < run.board.size() and not playing:
		var e: Dictionary = run.board.entries[hover]
		var txt := _space_name(hover)
		if txt != "":
			UI.badge(self, cam.project(b3.space_top(hover) + Vector3(0, 0.9 if e["corner"] else 0.35, 0)), txt, UI.TEXT, Color("#fffdf6"), 16)

const SET_GLYPH := {"A": "{hit}", "D": "{shield}", "C": "{keg}"}

## The bonus for landing on space i as part of a set, e.g. "+3 dmg" ("" if it is in none).
func _set_text(i: int) -> String:
	var out: Array = []
	for f in run.board.sets_at(i):
		match f:
			"A": out.append("+%d dmg" % Balance.SET_ATTACK_DAMAGE)
			"D": out.append("+%d Block, and blocked damage hits back" % Balance.SET_DEFEND_BLOCK)
			"C": out.append("+%d Charge, and you can hold %d" % [Balance.SET_CHARGE_GAIN, run.board.charge_cap()])
	return " ".join(out)

## The same in glyphs, for the tags on the board.
func _set_glyphs(i: int) -> String:
	var out := ""
	for f in run.board.sets_at(i):
		out += "+%d%s" % [{"A": Balance.SET_ATTACK_DAMAGE, "D": Balance.SET_DEFEND_BLOCK, "C": Balance.SET_CHARGE_GAIN}[f], SET_GLYPH[f]]
	return out

## While a card is picked or under the mouse: where it would complete a set, or break one. Places
## next to each other that say the same share one tag, outside the wall, so the tags cover neither
## the places nor each other.
func _draw_set_tags(cam: IsoCam) -> void:
	var r := chosen if chosen != "" else hover_card
	if playing or not _picking() or r == "":
		return
	for tag in _set_tag_runs(r):
		_wall_badge(cam, tag["from"], tag["to"], true, tag["txt"], UI.GOLD_INK if tag["gain"] else UI.HURT_INK,
			Color("#fff1c2") if tag["gain"] else UI.PANEL, 17)

## A small badge on the courtyard side of space i, or outside the wall if there is no room there.
func _court_badge(cam: IsoCam, i: int, txt: String, ink: Color, fill: Color) -> void:
	if not _wall_badge(cam, i, i, false, txt, ink, fill, 16):
		_wall_badge(cam, i, i, true, txt, ink, fill, 16)

## A badge beside the wall at spaces from..to (one side), so it does not cover the spaces: outside
## the wall, or on the courtyard side. Its near corner touches the edge of the wall. Draws nothing and
## returns false if the courtyard has no room there (the dice are in the way).
func _wall_badge(cam: IsoCam, from: int, to: int, outside: bool, txt: String, ink: Color, fill: Color, size: int) -> bool:
	var cell: Dictionary = b3.lay["cells"][from]
	var mid: Vector3 = (cell["pos"] + b3.lay["cells"][to]["pos"]) / 2.0 + Vector3(0, BoardLayout.TOP, 0)
	var dir := -BoardLayout.inward(cell["side"])
	if cell["corner"]:   # past the tower, away from the courtyard
		dir = ((mid - b3.lay["center"]) * Vector3(1, 0, 1)).sign()
	if not outside:
		dir = -dir
	var away := (cam.project(mid + dir) - cam.project(mid)).normalized().snappedf(0.05)
	var lift := 0.375 if away.y < 0 else 0.0   # behind the wall: clear of the parapet and the icons
	var sz := Vector2(UI.text_w(txt, size) + 18, size + 12.0)
	var edge := cam.project(mid + dir * (0.6 if outside else 0.5) + Vector3(0, lift, 0))
	var at := edge + away.sign() * sz / 2.0
	if not outside and not _is_free(at, sz):
		at += away * 15.0
		if not _is_free(at, sz):
			return false
	_badge_free(at, away, txt, ink, fill, size)
	return true

## The tags for card r: [{txt, gain, from, to}], from..to = board indices of neighbours on one side.
func _set_tag_runs(r: String) -> Array:
	var at := {}   # board index -> [[txt, gain]]
	for id in _card_targets(r):
		var ch := _card_set_change(r, id)
		var tags: Array = []
		for f in ch["gained"]:
			tags.append(["{set}" + SET_GLYPH[f], true])
		for f in ch["lost"]:
			tags.append(["{noset}" + SET_GLYPH[f], false])
		at[run.board.index_of(id)] = tags
	var out: Array = []
	var open := {}   # txt -> its run that ended on the space before
	for i in run.board.size():
		var now := {}
		for tag in at.get(i, []):
			if open.has(tag[0]) and not run.board.entries[i]["corner"]:
				now[tag[0]] = open[tag[0]]
				now[tag[0]]["to"] = i
			else:
				now[tag[0]] = {"txt": tag[0], "gain": tag[1], "from": i, "to": i}
				out.append(now[tag[0]])
		open = now
	return out

## Board badges drawn this frame, so later ones can keep clear of them.
var _taken: Array[Rect2] = []

func _is_free(center: Vector2, sz: Vector2) -> bool:
	var r := Rect2(center - sz / 2.0, sz).grow(2)
	for t in _taken:
		if t.intersects(r):
			return false
	return true

## A badge that slides along `dir` until it no longer overlaps one drawn before it.
func _badge_free(center: Vector2, dir: Vector2, txt: String, ink: Color, fill: Color, size: int) -> void:
	var sz := Vector2(UI.text_w(txt, size) + 18, size + 12.0)
	var step := dir.normalized() * 5.0 if dir != Vector2.ZERO else Vector2(0, -5)
	for k in 12:   # at most 60 px, so a badge stays near its space
		if _is_free(center, sz):
			break
		center += step
	_taken.append(UI.badge(self, center, txt, ink, fill, size))

func _space_name(i: int) -> String:
	var e: Dictionary = run.board.entries[i]
	if c.kegs.has(e["id"]):
		return "Keg: %d damage when you walk over it, +%d a turn%s" % [c.kegs[e["id"]], Balance.KEG_GROW,
			", and it clears the trap" if c.hazards.has(e["id"]) else ""]
	if e["corner"]:
		match e["type"]:
			"start": return "Start: pass = level up +%d reroll token, land = level + heal %d%% +%d tokens" % [
				Balance.START_PASS_TOKENS, Balance.START_LAND_HEAL_PCT, Balance.START_LAND_TOKENS]
			"empty": return "Empty corner"
			"shrine": return "Shrine: pass heal %d, land heal %d%%" % [Balance.SHRINE_PASS_HEAL, Balance.SHRINE_LAND_HEAL_PCT]
			"forge": return "Forge: pass +%d Charge, land = +%d Charge and an upgrade" % [Balance.FORGE_PASS_CHARGE, Balance.FORGE_LAND_CHARGE]
			"battery": return "Battery: guns fire. Pass: side before, %d each. Land: both sides, %d each" % [
				Balance.BATTERY_PASS_DAMAGE, Balance.BATTERY_LAND_DAMAGE]
			"banner": return "Banner: pass +%d Block, land = next space works twice. Sets need %d beside it" % [
				Balance.BANNER_PASS_BLOCK, Balance.BANNER_SET_SIZE]
			"wizard": return "Wizard Tower: pass %d damage, land %d, and the same again per Charge. Keeps the Charge" % [
				Balance.WIZARD_PASS_DAMAGE, Balance.WIZARD_LAND_DAMAGE]
			"cauldron": return "Oil Cauldron: pass %d damage, land = the monster burns for %d a turn, %d turns" % [
				Balance.CAULDRON_PASS_DAMAGE, Balance.BURN_DAMAGE, Balance.BURN_TURNS]
			"roost": return "Dragon Roost: land %d damage, once per fight" % Balance.ROOST_LAND_DAMAGE \
				+ ("  USED" if c.roosts_used.has(e["id"]) else "")
			"catapult": return "Catapult: throws traps at the monster, %d damage each. Pass: the next one ahead, land: all on both sides" % Balance.CATAPULT_DAMAGE
			"frost": return "Frost Tower: pass %d damage, land = the monster loses %d turns" % [Balance.FROST_PASS_DAMAGE, Balance.FROST_TURNS]
			"storm": return "Storm Spire: pass %d damage per trap on the ring, land %d per trap" % [
				Balance.STORM_PASS_DAMAGE, Balance.STORM_LAND_DAMAGE]
			"portal": return "Portal: land = jump to the corner across the ring (%s) and use it" % run.board.corner_data(run.board.opposite_corner(i))["name"]
	if c.hazards.has(e["id"]) and e["type"] != "P":
		return _plain_name(i) + "  ·  " + Enemies.hazard_words(c.hazards[e["id"]])
	var nm := _plain_name(i)
	var bonus := _set_text(i)
	return nm + ("  ·  set: " + bonus if bonus != "" else "")

func _plain_name(i: int) -> String:
	var id: int = run.board.entries[i]["id"]
	var thaw := "" if run.board.ice.has(id) or not run.board.frost.has(id) else " (%d turns)" % run.board.frost[id]
	return ("Icy%s: you slide on to the next space  ·  " % thaw if run.board.is_icy(i) else "") + _what_name(i)

func _what_name(i: int) -> String:
	var e: Dictionary = run.board.entries[i]
	var up := run.board.up_at(i)
	var plus := "+" if up else ""
	match e["type"]:
		"A": return "Attack" + ("+  (pass: 2 damage)" if run.board.up_at(i) else "") + ("  primed" if run.board.primed(i) and run.hero != "witch" else "")
		"D": return "Defend" + ("+  (pass: +2 Block)" if run.board.up_at(i) else "")
		"C": return "Charge" + ("+  (pass: +1 Charge)" if run.board.up_at(i) else "")
		"R": return "Archer%s: pass %d damage, land %d" % [plus, Combat.archer_damage(up, false), Combat.archer_damage(up, true)]
		"K": return "Cannon%s: land = %s%d damage per Charge" % [plus, "%d damage, +" % Balance.CANNON_UP_BASE if up else "", Balance.CANNON_PER_CHARGE]
		"L": return "Ballista%s: land = %d damage per space moved" % [plus, Combat.ballista_damage(1, up)]
		"H": return "Field Kitchen%s: pass heal %d, land heal %d" % [plus, Combat.kitchen_heal(up, false), Combat.kitchen_heal(up, true)]
		"X": return "Amplifier: neighbours are upgraded (+)" + ("  JAMMED %d" % run.board.jam[e["id"]] if run.board.jam.has(e["id"]) else "")
		"P": return Enemies.hazard_words(c.hazards[e["id"]]) if c.hazards.has(e["id"]) else "Empty plot"
	return ""

func _draw_enemy_hud(cam: IsoCam) -> void:
	var alive: bool = b3.enemy_alive or playing
	intent_rect = Rect2()
	if not alive and (c.phase == "won" or _picking()):
		return
	var head := cam.project(b3.enemy_head())
	var fr: Rect2 = b3.fit_rect
	head = Vector2(clampf(head.x, fr.position.x + 120, fr.end.x - 120), clampf(head.y, fr.position.y + 74, fr.end.y - 60))
	var col := b3.enemy_colour()
	var top := head.y - 70
	if (c.phase in ["won", "lost"] or _picking()) and not playing:
		return
	# intent: glyphs and numbers, joined to the pulsing frame on the target plot (the dashed
	# line goes under the badge)
	var ic := Vector2(head.x, top + 52)
	if shown_target >= 0 and run.board.index_of(shown_target) >= 0:
		for id in ([shown_target] if playing else c.target_ids()):   # a Frost Dragon points at a whole side
			var to := cam.project(b3.space_top(run.board.index_of(id)))
			_dashed(ic, to, col.darkened(0.25), 4.0)
			Pnt.circle(self, to, 6, col.darkened(0.25))
	intent_rect = _intent_badge(ic + Vector2(0, 17), col)
	_taken.append(intent_rect)

## The enemy's plate, top right: HP bar with its numbers, then the name (and BOSS) under it.
func _draw_foe_plate(col: Color) -> void:
	UI.panel(self, FOE, UI.PANEL, 22)
	var sh: float = sin(Time.get_ticks_msec() * 0.06) * 6.0 * bar_shake["enemy"]
	var hp: int = shown.get("enemy_hp", c.enemy_hp)
	# the monster's face, on a backdrop in its own colour
	Pnt.rrect(self, FOE_FACE, 16, UI.EDGE)
	Pnt.rrect(self, FOE_FACE.grow(-3), 13, col.lightened(0.75))
	Pnt.image(self, UI.enemy_portrait(c.enemy_name, col, 72), FOE_FACE.get_center() - Vector2(36, 34))
	UI.pill(self, Rect2(FOE_BAR.position + Vector2(sh, 0), FOE_BAR.size), float(hp) / c.enemy_max, col, "", bar_trail["enemy"])
	var ty := FOE_BAR.get_center().y - UI.bold().get_height(30) / 2.0
	var nums := "%d/%d" % [hp, c.enemy_max]
	var ns := 30
	while ns > 18 and UI.text_w(nums, ns) > FOE.end.x - FOE_BAR.end.x - 26:
		ns -= 1
	UI.text_c(self, nums, Vector2(FOE_BAR.end.x + 14 + UI.text_w(nums, ns) / 2.0, ty + UI.bold().get_height(30) / 2.0), ns, UI.TEXT)
	var nm := ("ELITE " if c.is_elite else "") + c.enemy_name.to_upper()
	UI.text(self, nm, Vector2(FOE_BAR.position.x + 6, KEG_Y - 11), 18, col.darkened(0.35))
	if c.is_boss or c.is_elite:
		UI.text(self, "{crown}" if c.is_boss else "{elite}", Vector2(FOE_BAR.position.x + 14 + UI.text_w(nm, 18), KEG_Y - 14), 22)
	if shown.get("burn", 0) > 0 or shown.get("frozen", 0) > 0:   # fire damage before each of its next moves, and turns it loses
		var fire := ""
		if shown.get("frozen", 0) > 0:
			fire = "%d{ice}  " % shown["frozen"]
		if shown.get("burn", 0) > 0:
			fire += "%d{fire} %d{turn}" % [Balance.BURN_DAMAGE, shown["burn"]]
		fire = fire.strip_edges()
		UI.text(self, fire, Vector2(FOE.end.x - 18 - UI.text_w(fire, 20), KEG_Y - 13), 20, UI.HURT_INK)

## The bubble with the monster's next move, its lower edge at `foot`. A second line is smaller.
func _intent_badge(foot: Vector2, col: Color) -> Rect2:
	var lines := shown_intent.split("\n")
	var w := 0.0
	for k in lines.size():
		w = maxf(w, UI.text_w(lines[k], INTENT_PX[k]))
	var h := 46.0 + 26.0 * (lines.size() - 1)
	var r := Rect2(foot - Vector2(w / 2.0 + 18, h), Vector2(w + 36, h))
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	Pnt.rrect(self, Rect2(r.position + Vector2(0, 4), r.size), 23, Color(0.1, 0.12, 0.25, 0.22))
	Pnt.rrect(self, r.grow(2.0 * pulse), 25, col.darkened(0.2))
	Pnt.rrect(self, r.grow(-3), 20, Color("#fffdf6"))
	for k in lines.size():
		UI.text_c(self, lines[k], Vector2(foot.x, r.position.y + 23 + 29 * k), INTENT_PX[k], UI.TEXT)
	return r

func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var n := int(a.distance_to(b) / 14.0)
	for k in n:
		if k % 2 == 0:
			Pnt.line(self, a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), col, w)

## Where the dice lead: the die's number at each space it lands on, big, as on its button. A space a
## nudge reaches (blue) says what it brings and costs once the mouse is on it.
func _draw_target_labels(cam: IsoCam) -> void:
	var free := {}
	for p in _choices():
		free[p["i"]] = true
		if hover_die < 0 or b3.hover == p["i"]:
			_wall_badge(cam, p["i"], p["i"], true, p["number"], UI.TEXT, UI.GOLD, 24)
	var t := _targets()
	if t.has(hover) and not free.has(hover):
		var o: Dictionary = t[hover]
		_wall_badge(cam, hover, hover, true, "%s   %s   -%d{keg}" % [_move_gain(o), _move_cost(o), o["cost"]],
			UI.HURT_INK if _move_hurt(o) > 0 else UI.GOOD_INK, Color("#dff3ff"), 18)

## HP the move o costs, with the trap a Shover then pushes you onto.
func _move_hurt(o: Dictionary) -> int:
	return c.preview(o["steps"])["total"] + c.forecast(o)["shove"]

func _move_cost(o: Dictionary) -> String:
	var hurt := _move_hurt(o)
	return ("{stop} " if c.preview(o["steps"])["wall"] else "") + ("-%d{heart}" % hurt if hurt > 0 else "{ok}")

## What the move o brings, in glyphs: all its damage, a lap, and what the space it lands on gives.
func _move_gain(o: Dictionary) -> String:
	var b := run.board
	var pv := c.preview(o["steps"])
	var out: Array[String] = []
	var dealt: int = c.forecast(o)["dealt"]
	if dealt > 0:
		out.append("%d{hit}" % dealt)
	if (pv["passed"] + [pv["landed"]]).any(func(i): return b.entry(i)["type"] == "start"):
		out.append("+1{star}")
	var land := _landing_gain(pv["landed"])
	if land != "":
		out.append(land)
	return "{plot}" if out.is_empty() else "  ".join(out)

## What landing on space i gives besides damage ("" = nothing).
func _landing_gain(i: int) -> String:
	var b := run.board
	var e: Dictionary = b.entry(i)
	if e["id"] == c.event_id:
		return "{card}"
	if c.lock.has(e["id"]):
		return "{lock}"
	if c.hazards.has(e["id"]) and c.hazards[e["id"]]["kind"] == "ooze":
		return "{ooze}{nonudge}"
	if e["type"] == "portal":
		var to := b.entry(b.exit_of(i))
		return "{portal}" + ("" if to["type"] == "portal" else _landing_gain(b.exit_of(i)))
	var up := b.up_at(i)
	var times := 2 if c.works_twice(i) else 1
	var sets := b.sets_at(i)
	match e["type"]:
		"D": return "+%d{shield}" % (times * (Balance.DEFEND_UP_BLOCK if up else Balance.DEFEND_BLOCK)
			+ (Balance.SET_DEFEND_BLOCK if "D" in sets else 0))
		"C": return "+%d{keg}" % (times * (Balance.CHARGE_UP_GAIN if up else Balance.CHARGE_GAIN)
			+ (Balance.SET_CHARGE_GAIN if "C" in sets else 0))
		"H": return "+%d{heart}" % (times * Combat.kitchen_heal(up, true))
		"start": return "+%d%%{heart}" % Balance.START_LAND_HEAL_PCT
		"shrine": return "+%d%%{heart}" % Balance.SHRINE_LAND_HEAL_PCT
		"forge": return "+%d{keg} {plus}" % Balance.FORGE_LAND_CHARGE
		"banner": return "{banner}x2"
		"cauldron": return "%d{fire}%d{turn}" % [Balance.BURN_DAMAGE, Balance.BURN_TURNS]
		"frost": return "%d{ice}" % Balance.FROST_TURNS
	return ""

## The board's badges keep clear of the dice.
func _keep_dice_clear(cam: IsoCam) -> void:
	if not playing and c.phase == "pick":
		for k in mini(c.dice.size(), b3.dice.size()):
			if b3.dice[k].visible:
				var r := 0.5 * cam.scale() * Board3D.DIE_SCALE
				_taken.append(Rect2(b3.die_screen(k) - Vector2(r, r), Vector2(r, r) * 2.0))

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

# ------------------------------------------------------------------ the hero plate

func _keg_pos(k: int) -> Vector2:
	return Vector2(KEG_X + KEG_STEP * k, KEG_Y)

func _puff(p: Vector2) -> void:
	if not instant:
		puffs.append({"p": p, "t": 0.0})

## The move the mouse is on (a die or a target space), for the ghost preview, or {}.
func _ghost_option() -> Dictionary:
	if playing or c.phase != "pick":
		return {}
	if hover_die >= 0:
		for o in c.options():
			if o["die"] == hover_die and o["nudge"] == 0:
				return o
	var t := _targets()
	if t.has(hover):
		return t[hover]
	return {}

func _ghost(o: Dictionary) -> Dictionary:
	return c.forecast(o)

func _draw_plate() -> void:
	UI.panel(self, HERO, UI.PANEL, 22)
	var g := {}
	var go := _ghost_option()
	if not go.is_empty():
		g = _ghost(go)
	var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	# the knight's face, with the gold star for levels banked
	Pnt.rrect(self, FACE, 16, UI.EDGE)
	Pnt.rrect(self, FACE.grow(-3), 13, Color("#bfe6fb"))
	Pnt.rrect(self, Rect2(FACE.position + Vector2(3, FACE.size.y * 0.62), Vector2(FACE.size.x - 6, FACE.size.y * 0.38 - 3)), 12, Color("#9fd38a"))
	Pnt.image(self, UI.portrait(72, run.hero), FACE.get_center() - Vector2(36, 34))
	var bk: int = shown.get("banked", c.banked)
	if bk > 0:
		var sc := Vector2(FACE.end.x - 2, FACE.position.y + 8)
		UI.star(self, sc + Vector2(0, 3), 21, Color(0.1, 0.12, 0.25, 0.25))
		UI.star(self, sc, 21, UI.EDGE)
		UI.star(self, sc, 16.5, UI.GOLD)
		UI.text_c(self, str(bk), sc + Vector2(0, 2), 16, UI.TEXT)
	# row 1: the HP bar with the Block layer
	_draw_hp_bar(g, blink)
	# row 2: kegs, reroll tokens, flags
	_draw_kegs(g, blink)
	_draw_tokens(g, blink)
	var flags := ""
	if c.no_nudge and c.phase == "pick":
		flags = "{ooze}{nonudge}"
	elif c.ooze_next:
		flags = "{turn}{ooze}{nonudge}"
	elif c.double_next:
		flags = "{turn}{die}{die}"
	if shown.get("banner", false):   # the next space works twice
		flags = "{banner}x2  " + flags
	if flags != "":
		UI.text(self, flags, Vector2(HERO.end.x - 18 - UI.text_w(flags, 22), KEG_Y - 14), 22, UI.NUDGE_INK)

func _draw_hp_bar(g: Dictionary, blink: float) -> void:
	var hp: int = shown.get("hp", run.hp)
	var mx: int = shown.get("max_hp", run.max_hp)
	var sh: float = sin(Time.get_ticks_msec() * 0.06) * 6.0 * bar_shake["you"]
	var r := Rect2(BAR.position + Vector2(sh, 0), BAR.size)
	var rad := r.size.y / 2.0
	# Block: a blue outline around the whole bar (it grows in and shrinks away with blk_anim)
	var blk := clampf(blk_anim, 0.0, 1.0) if hp > 0 else 0.0
	var soaked: int = mini(g.get("soaked", 0), int(round(blk_anim)))
	var ring := r.grow(6.0 * blk)
	Pnt.rrect(self, Rect2(ring.position + Vector2(0, 4), ring.size), ring.size.y / 2.0, Color(0.1, 0.12, 0.25, 0.22))
	if blk > 0.0:
		Pnt.rrect(self, ring.grow(2), ring.size.y / 2.0 + 2, UI.EDGE)
		Pnt.rrect(self, ring, ring.size.y / 2.0, UI.COL_D)
		Pnt.rrect(self, Rect2(ring.position + Vector2(rad, 1.5), Vector2(ring.size.x - rad * 2, 3)), 2, Color("#7fa6e8"))
		if soaked > 0:   # ghost: the Block a hit would use up flashes
			Pnt.rrect(self, ring, ring.size.y / 2.0, Color(1, 1, 1, 0.25 + 0.55 * blink))
	Pnt.rrect(self, r, rad, UI.EDGE)
	var inner := r.grow(-4)
	var ir := inner.size.y / 2.0
	Pnt.rrect(self, inner, ir, Color("#4a4560"))
	var px := inner.size.x / maxf(mx, 1)
	var trail: float = bar_trail["you"]
	if trail * mx > hp:
		Pnt.rrect(self, Rect2(inner.position, Vector2(maxf(inner.size.x * clampf(trail, 0, 1), inner.size.y), inner.size.y)), ir, Color("#fffbe8"))
	var red_end := inner.position.x + px * clampi(hp, 0, mx)
	if hp > 0:
		var w := maxf(red_end - inner.position.x, inner.size.y)
		Pnt.rrect(self, Rect2(inner.position, Vector2(w, inner.size.y)), ir, UI.COL_A)
		Pnt.rrect(self, Rect2(inner.position + Vector2(ir * 0.6, 4), Vector2(maxf(w - ir * 1.2, 0), inner.size.y * 0.22)), 3, Color(1, 1, 1, 0.35))
	# ghost: the HP you'd lose flashes
	var ghp: int = g.get("hp", hp)
	if not g.is_empty() and ghp < hp:
		var x0 := inner.position.x + px * clampi(ghp, 0, mx)
		var chunk := Rect2(x0, inner.position.y, red_end - x0, inner.size.y)
		Pnt.rect(self, chunk, Color(1, 1, 1, 0.25 + 0.55 * blink))
		Pnt.rect(self, Rect2(x0 - 1, inner.position.y, 2, inner.size.y), UI.HURT_INK)
	# the Block amount, on a small shield badge at the bar's right end
	if blk > 0.0:
		var lab := "+%d" % shown.get("block", run.block)
		if g.get("block", run.block) != run.block:
			lab = "+%d → +%d" % [run.block, g["block"]]
		var lw := UI.text_w(lab, 18) + 34
		var br := Rect2(Vector2(r.end.x - lw - 10, r.position.y - 11), Vector2(lw, 26))
		Pnt.rrect(self, br.grow(2), 13 + 2, UI.EDGE)
		Pnt.rrect(self, br, 13, UI.COL_D)
		_small_shield(Vector2(br.position.x + 15, br.get_center().y))
		UI.text(self, lab, Vector2(br.position.x + 27, br.get_center().y - UI.bold().get_height(18) / 2.0), 18, Color.WHITE)
	# the numbers
	var tx := BAR.end.x + 14
	var ty := r.get_center().y - UI.bold().get_height(30) / 2.0
	if not g.is_empty() and ghp != hp:
		UI.text(self, "%d → %d" % [hp, maxi(ghp, 0)], Vector2(tx, ty), 30, UI.HURT_INK if ghp < hp else UI.GOOD_INK)
	else:
		UI.text(self, "%d/%d" % [hp, mx], Vector2(tx, ty), 30, UI.TEXT)

func _small_shield(c0: Vector2) -> void:
	var o := PackedVector2Array([c0 + Vector2(-9, -10), c0 + Vector2(9, -10), c0 + Vector2(9, 1), c0 + Vector2(0, 11), c0 + Vector2(-9, 1)])
	var i := PackedVector2Array([c0 + Vector2(-6, -7), c0 + Vector2(6, -7), c0 + Vector2(6, 0), c0 + Vector2(0, 7), c0 + Vector2(-6, 0)])
	Pnt.poly(self, o, UI.EDGE)
	Pnt.poly(self, i, Color("#dfe8f7"))

func _draw_kegs(g: Dictionary, blink: float) -> void:
	var have: int = shown.get("charge", run.charge)
	var want: int = g.get("charge", have)
	var slots := mini(maxi(run.board.charge_cap(), have), keg_drop.size())
	for k in slots:
		var p := _keg_pos(k)
		UI.keg(self, p, 1.0, 0.0, "empty")
		var flying := false
		for r in rolling:
			if r["k"] == k:
				flying = true
		if k >= have or flying:
			if not g.is_empty() and k >= have and k < want:   # ghost: a keg you'd gain blinks in
				UI.keg(self, p, 1.0, 0.0, "ghost", 0.3 + 0.7 * blink)
			continue
		var d: float = keg_drop[k]
		var at := p
		if d < 0.35:   # dropping into its slot, with a small bounce
			var t := d / 0.35
			at.y -= 46.0 * (1.0 - t) * (1.0 - t) - (8.0 * sin(t * PI) if t > 0.6 else 0.0)
		var alpha := 1.0
		if not g.is_empty() and k >= want:   # ghost: a keg you'd spend blinks
			alpha = 0.25 + 0.75 * blink
		UI.keg(self, at, 1.0, 0.0, "lit", alpha)
		if k == 0 and keg_kept < 0.8:   # a primed Attack kept this one
			var a := 1.0 - keg_kept / 0.8
			Pnt.arc(self, p, 22 + 10 * keg_kept, 0, TAU, 24, Color(UI.GOLD, a), 3.0)
			UI.text_c(self, "{ok}", p + Vector2(0, -34 - 20 * keg_kept), 15, Color(UI.GOLD_INK, a), 2, Color(1, 1, 1, a))
	for pf in puffs:
		var t: float = pf["t"] / 0.5
		for k in 5:
			var a := TAU * k / 5.0 + 0.4
			Pnt.circle(self, pf["p"] + Vector2(cos(a), sin(a) - 0.6) * (8 + 22 * t), 7 * (1.0 - t) + 2, Color(0.85, 0.82, 0.78, 0.8 * (1.0 - t)))

## The reroll tokens you hold, in a row of TOKEN_CAP slots; ghost: the ones a move would earn blink in.
func _draw_tokens(g: Dictionary, blink: float) -> void:
	var have: int = shown.get("tokens", run.tokens)
	var want: int = g.get("tokens", have)
	for k in Balance.TOKEN_CAP:
		var p := Vector2(TOKEN_X + TOKEN_STEP * k, KEG_Y)
		var alpha := 1.0
		if k >= have:
			alpha = 0.3 + 0.7 * blink if k < want else 0.0
		Pnt.circle(self, p, 14.5, Color(UI.EDGE, 0.3))
		Pnt.circle(self, p, 11.5, Color("#ede6d6"))
		if alpha > 0.0:
			Glyph.draw(self, "token", p, 36, alpha)

## Kegs rolling from the plate into the cannon that fires.
func _draw_rolling(cam: IsoCam) -> void:
	for r in rolling:
		var t: float = (r["t"] - r["delay"]) / 0.4
		if t < 0.0:
			continue
		var i: int = r["i"]
		var to: Vector2 = cam.project(b3.icons[i].global_position if b3.icons.has(i) and is_instance_valid(b3.icons[i]) else b3.space_top(i))
		var from := _keg_pos(r["k"])
		var p := from.lerp(to, t) + Vector2(0, -120.0 * sin(t * PI))
		UI.keg(self, p, 1.0 - 0.5 * t, t * TAU * 1.5, "lit")

func _charge_tip() -> String:
	if run.hero == "witch":
		return "Charge: throw a keg for %d, once a turn, or spend 1 to nudge a move. Attacks don't use it" % Balance.KEG_COST
	return "Charge: +%d damage each on your next Attack (now +%d), or spend 1 to nudge a move" % [
		Balance.ATTACK_PER_CHARGE, Balance.ATTACK_PER_CHARGE * run.charge]

## The whole rule of the monster's next move, in a panel under its bubble.
func _draw_intent_rule() -> void:
	var s := "Next: " + shown_intent_words
	var room := RULE_W - 36
	var f := UI.font()
	var h := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, room, 18).y
	var x := clampf(intent_rect.get_center().x - RULE_W / 2.0, 16, 1264 - RULE_W)
	var r := Rect2(x, intent_rect.end.y + 10, RULE_W, h + 24)
	UI.panel(self, r, Color("#fffdf6"), 16)
	UI.wrapped(self, s, Rect2(r.position + Vector2(18, 12), Vector2(room, h)), 18)

## The words for a part of the HUD under the mouse (or tapped), just below it.
func _draw_tip() -> void:
	if intent_rect.has_area() and intent_rect.grow(8).has_point(mouse):
		_draw_intent_rule()
		return
	var tips := [
		[Rect2(FACE.end.x - 24, FACE.position.y - 14, 44, 44), "Levels to spend after this fight" if shown.get("banked", 0) > 0 else ""],
		[BAR, "HP" + (", with %d Block. Half of what is left stays after each move" % shown["block"] if shown.get("block", 0) > 0 else "")],
		[Rect2(TOKEN_X - 16, KEG_Y - 18, TOKEN_STEP * Balance.TOKEN_CAP, 36), "Reroll tokens: spend 1 to roll a second die. Pass Start for %d, land on it for %d" % [Balance.START_PASS_TOKENS, Balance.START_LAND_TOKENS]],
		[Rect2(KEG_X - 18, KEG_Y - 18, KEG_STEP * run.board.charge_cap(), 36), _charge_tip()],
	]
	for t in tips:
		if t[1] != "" and t[0].has_point(mouse):
			var half := UI.text_w(t[1], 16) / 2.0 + 24
			UI.badge(self, Vector2(clampf(t[0].get_center().x, half, 1280 - half), t[0].end.y + 22), t[1], UI.TEXT, Color("#fffdf6"), 16)
			return

# ------------------------------------------------------------------ cards

## Where the event cards are now: they slide in from the right edge, then tuck away to a tab.
func _cards_open() -> float:
	var v := 1.0
	if card_t < 0.3:
		v = ease(card_t / 0.3, 0.4)
	elif card_t > 3.2:
		v = 1.0 - ease(clampf((card_t - 3.2) / 0.35, 0.0, 1.0), 2.0)
	return maxf(v, card_peek)

func _cards_rect() -> Rect2:
	var x := lerpf(1280.0 - CARD_TAB, EVENTS.position.x, _cards_open())
	return Rect2(x, EVENTS.position.y, EVENTS.size.x, 40 + 76 * cards_shown.size())

func _tab_rect() -> Rect2:
	return Rect2(1280.0 - CARD_TAB, EVENTS.position.y, CARD_TAB + 20, 100)

## The level reward: the scene dims, the cards pop in one after another along the bottom, the one
## under the mouse lifts (its spaces light up on the board), and the picked one flies to the board.
func _draw_reward_cards() -> void:
	if chosen == "":
		var dim := clampf(reward_t / 0.25, 0.0, 1.0)
		Pnt.rect(self, Rect2(0, 0, 1280, 720), Color(0.1, 0.12, 0.25, 0.16 * dim))
		var win := c.phase == "win_pick"
		var head := "FIGHT WON!" if win else "ELITE BEATEN!  {plus}{tower}" if c.tower_due else "LEVEL UP!" + ("  {star}%d" % c.banked if c.banked > 1 else "")
		UI.text_c(self, head, Vector2(640, RHEAD_Y), 34, Color.WHITE if win else UI.GOLD, 4, UI.EDGE)
		for i in c.offer.size():
			var r: String = c.offer[i]
			var pop := clampf((reward_t - 0.1 * i) / 0.32, 0.0, 1.0)
			if pop <= 0.0:
				continue
			var k := _back_out(pop)   # grows with a little overshoot
			var rc := _rcard_rect(i)
			var lift := 14.0 if r == hover_card else 0.0
			var grown := Rect2(rc.get_center() - rc.size * k / 2.0 - Vector2(0, lift), rc.size * k)
			_draw_reward_card(grown, r, r == hover_card, k)
	elif fly_t < 0.45:
		var u := ease(clampf(fly_t / 0.45, 0.0, 1.0), -2.0)
		var to := Rect2(Vector2(490, 330) - fly_from.size * 0.25, fly_from.size * 0.5)
		var rc := Rect2(fly_from.position.lerp(to.position, u), fly_from.size.lerp(to.size, u))
		_draw_reward_card(rc, fly_card, true, lerpf(1.0, 0.5, u), 1.0 - u * 0.35)

static func _back_out(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3) + c1 * pow(t - 1.0, 2)

func _draw_reward_card(rc: Rect2, r: String, lit: bool, k: float, alpha: float = 1.0) -> void:
	var fill := Color("#fff1c2") if lit else UI.PANEL
	UI.panel(self, rc, Color(fill, alpha), 20)
	var col := _reward_colour(r)
	# the picture stands on a field of its family's colour
	var line := rc.size.y * 0.47
	Pnt.rrect(self, Rect2(rc.position + Vector2(3, 3), Vector2(rc.size.x - 6, line + 17)), 17, Color(fill.lerp(col, 0.42 if lit else 0.3), alpha))
	Pnt.rect(self, Rect2(rc.position.x + 3, rc.position.y + line, rc.size.x - 6, 24), Color(fill, alpha))
	var icon_at := Vector2(rc.get_center().x, rc.position.y + rc.size.y * 0.27)
	_reward_icon(icon_at, r, k)
	UI.text_c(self, _card_title(r), Vector2(rc.get_center().x, rc.position.y + rc.size.y * 0.58), maxi(int(26 * k), 8), UI.TEXT)
	if k > 0.8:
		UI.wrapped(self, card_text(r), Rect2(rc.position.x + 16, rc.position.y + rc.size.y * 0.70, rc.size.x - 32, rc.size.y * 0.28), 17, UI.DIM)
	Pnt.rect(self, Rect2(rc.position.x + 3, rc.position.y + line, rc.size.x - 6, 4), Color(col, alpha))

func _draw_cards() -> void:
	if _picking() and not playing:
		_draw_reward_cards()
		return
	if cards_shown.is_empty():
		return
	var r := _cards_rect()
	if _cards_open() < 0.12:   # tucked away: a small gold tab at the right edge, with the count
		var tab := _tab_rect()
		UI.panel(self, tab, Color("#f6d26a"), 16)
		for k in mini(cards_shown.size(), 3):
			var cc := Vector2(tab.position.x + 22 + 3 * k, tab.position.y + 34 + 3 * k)
			Pnt.rrect(self, Rect2(cc - Vector2(11, 15), Vector2(22, 30)), 5, UI.EDGE)
			Pnt.rrect(self, Rect2(cc - Vector2(9, 13), Vector2(18, 26)), 4, Color("#fffdf6"))
		UI.text_c(self, "%d" % cards_shown.size(), Vector2(tab.position.x + 24, tab.position.y + 78), 18, UI.GOLD_INK)
		return
	UI.panel(self, r, Color("#fff1c2"))
	UI.text(self, "{card}" + ("%d" % cards_shown.size() if cards_shown.size() > 1 else ""), r.position + Vector2(16, 6), 21, UI.GOLD_INK)
	for k in cards_shown.size():
		var card: String = cards_shown[k]
		var cr := Rect2(r.position + Vector2(12, 38 + 76 * k), Vector2(r.size.x - 24, 68))
		var flip := 1.0
		if k == cards_shown.size() - 1 and card_t < 0.55:
			flip = clampf((card_t - 0.2) / 0.35, 0.0, 1.0)   # the newest card flips up once in
		var fw := cr.size.x * maxf(flip, 0.05)
		var fr := Rect2(Vector2(cr.get_center().x - fw / 2.0, cr.position.y), Vector2(fw, cr.size.y))
		Pnt.rrect(self, fr, 12, UI.EDGE)
		Pnt.rrect(self, fr.grow(-2), 10, Color("#fffdf6") if flip > 0.5 else UI.GOLD)
		if flip > 0.5:
			UI.text(self, EventCards.title(card), cr.position + Vector2(12, 6), 18, UI.TEXT)
			if cr.has_point(mouse):   # the words
				UI.wrapped(self, EventCards.text(card), Rect2(cr.position + Vector2(12, 32), Vector2(cr.size.x - 20, 34)), 14, UI.DIM)
			else:
				UI.text(self, EventCards.glyphs(card), cr.position + Vector2(12, 33), 21, UI.TEXT)

func _reward_colour(r: String) -> Color:
	var col := UI.GOOD
	if _is_win_card(r):
		return BoardLayout.space_colour(WinPick.type_of(r))
	match r:
		"upgrade": col = UI.GOLD
		"swap": col = UI.NUDGE
		"demolish": col = Color("#8d877c")
		"expand": col = Color("#c8c0ae")
		"corner_shrine": col = Color("#8ff0d0")
		"corner_forge": col = Color("#ff8a2a")
		_ when LevelUp.RECRUITS.has(r): col = BoardLayout.space_colour(LevelUp.RECRUITS[r])
		_ when TOWER_COL.has(LevelUp.TOWERS.get(r, "")): col = TOWER_COL[LevelUp.TOWERS[r]]
	return col

const CARD_MODEL := {"A": "cannon_siege", "D": "icon_shield", "C": "icon_crystal", "R": "icon_archer", "X": "icon_amp",
	"K": "mortar_siege", "H": "icon_pot", "corner_shrine": "tower_shrine", "corner_forge": "tower_forge",
	"corner_battery": "tower_battery", "corner_banner": "tower_banner", "corner_wizard": "tower_wizard",
	"corner_cauldron": "tower_cauldron", "corner_roost": "tower_roost",
	"corner_catapult": "tower_catapult", "corner_frost": "tower_frost", "corner_storm": "tower_storm", "corner_portal": "tower_portal", "L": "icon_ballista",
	"recruit_archer": "icon_archer", "recruit_cannon": "mortar_siege"}
const CARD_GLYPH := {"upgrade": "plus", "expand": "plot", "demolish": "no", "swap": "swap"}

## The picture on a card: the piece as it stands on the board, or a glyph. k = the card's scale.
func _reward_icon(c0: Vector2, r: String, k: float = 1.0) -> void:
	var key := r.trim_prefix("fill_").trim_suffix("+")
	if CARD_MODEL.has(key):
		var m: String = CARD_MODEL[key] + ("_up" if r.ends_with("+") else "")
		var px := Vector2(84, 84) * k
		Pnt.icon(self, UI.model_image(m, 168), Rect2(c0 - px / 2.0, px))
	elif CARD_GLYPH.has(key):
		Glyph.draw(self, CARD_GLYPH[key], c0, maxi(int(64 * k), 8))

func _hint() -> String:
	if playing:
		return "Click or press Space to speed up."
	if throwing:
		return "Click an orange space for the keg. Walk over it to blow it up: the longer it waits, the harder it hits."
	match c.phase:
		"roll": return "Your turn: roll the die."
		"pick":
			var pre := ""
			if c.double_now:
				pre = "Double Step, move %d of 2: " % (2 - c.legs_left)
			if c.rerolled:
				return pre + "Rerolled: use either die. Click its button, or a glowing space."
			if not c.can_reroll():
				return pre + "Click the button or the glowing space. No reroll tokens left: pass Start for one, land on it for %d." % Balance.START_LAND_TOKENS
			return pre + "Click the button or the glowing space, or reroll for 1 token. Blue = nudged by 1 (-1 Charge): point at it to see what it brings."
		"win_pick": return "Pick a card, or skip." if chosen == "" else _place_hint()
		"reward": return ("Pick a tower for beating the Elite, or skip." if c.tower_due else "Pick a reward card.") if chosen == "" else _place_hint()
		"forge": return "Forge: click a green space to upgrade it."
		"won": return "Victory!" + (" Pick your rewards." if not c.is_boss else "")
		"lost": return "You fell."
	return ""

func _place_hint() -> String:
	for id in _place_targets():
		if not _card_set_change(chosen, id)["gained"].is_empty():
			return _place_hint_base() + " Gold makes a set."
	return _place_hint_base()

func _place_hint_base() -> String:
	if c.phase == "win_pick" and WinPick.replaces(run.board):
		return "%d plots must stay empty: click a green space to replace it." % Balance.KEEP_PLOTS
	match chosen:
		"demolish": return "Click a green space or plot to demolish it."
		"upgrade": return "Click a green space to upgrade it (+)."
		_ when LevelUp.RECRUITS.has(chosen): return "Click a green Attack to turn it into %s." % ("an Archer" if chosen == "recruit_archer" else "a Cannon")
		"expand": return "Click a green space: a new plot goes right after it."
		"swap":
			if swap_first < 0:
				return "Swap: click the first space or plot."
			return "Click where it goes, or click it again to undo."
		_ when LevelUp.TOWERS.has(chosen):
			if run.board.empty_corner_ids().is_empty():
				return "Click a green tower to replace it."
			return "Click a green empty corner to build it."
	return "Click a green plot to fill it."

## The words live behind the "?": what to do now, what just happened, and how to move the view.
func _draw_help() -> void:
	var lines: Array = []
	if _hint() != "":
		lines.append(_hint())
	if c.log != "" and c.log != "Roll the die.":
		lines.append("Last: " + c.log)
	lines.append("View: right-drag to move, wheel to zoom, R to reset. Point at anything to see its name.")
	UI.help(self, mouse, lines)
