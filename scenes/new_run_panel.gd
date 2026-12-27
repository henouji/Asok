class_name NewRunPanel
extends Overlay
## New run: who to play and where, once there is more than the Knight and the Rampart. It also warns when a saved run would be lost.
## Every choice is a row of cards; Start hands all of them to main.start_run().

const CARD := Vector2(260, 280)
const GAP := 24.0
const PLACE := Vector2(300, 112)   # the card of a world

var main
var seed_text := ""
var hero := "knight"
var world := "rampart"
var _heroes: Array = []
var _worlds: Array = []
var _worlds_y := 82.0   # below the top of the box

func _ready() -> void:
	title = "New run"
	_heroes = Heroes.available()
	hero = Settings.hero if Settings.hero in _heroes else "knight"
	var choose := _heroes.size() > 1
	_worlds = Worlds.available()
	world = Settings.world if Settings.world in _worlds else "rampart"
	var places := _worlds.size() > 1
	if choose:
		_worlds_y += CARD.y + 20.0
	var h := 180.0 + (PLACE.y + 20.0 if places else 0.0) + (CARD.y + 16.0 if choose else 0.0) + (44.0 if SaveFile.exists() else 0.0)
	var w := maxf(500.0, _heroes.size() * (CARD.x + GAP) + 60.0)
	w = maxf(w, _worlds.size() * (PLACE.x + GAP) + 60.0 if places else 0.0)
	box = Rect2(640.0 - w / 2.0, 360.0 - h / 2.0, w, h)
	if choose:
		for k in _heroes.size():
			_card_button(_card_rect(k), "hero", _heroes[k])
	if places:
		for k in _worlds.size():
			_card_button(_place_rect(k), "world", _worlds[k])
	var y := box.end.y - 84.0
	UI.button(self, "Start", Rect2(650, y, 200, 60), _start)
	ToyTheme.plain(UI.button(self, "Back", Rect2(430, y, 200, 60), close))

func _start() -> void:
	Settings.hero = hero
	Settings.world = world
	Settings.save()
	main.start_run(seed_text, hero, world)

func _card_rect(k: int) -> Rect2:
	var w := _heroes.size() * (CARD.x + GAP) - GAP
	return Rect2(Vector2(640.0 - w / 2.0 + k * (CARD.x + GAP), box.position.y + 82.0), CARD)

func _place_rect(k: int) -> Rect2:
	var w := _worlds.size() * (PLACE.x + GAP) - GAP
	return Rect2(Vector2(640.0 - w / 2.0 + k * (PLACE.x + GAP), box.position.y + _worlds_y), PLACE)

## The button of a card is invisible: _draw paints the card. Pressing it sets `what` ("hero" or "world") to id.
func _card_button(r: Rect2, what: String, id: String) -> void:
	var b := Button.new()
	b.flat = true
	b.position = r.position
	b.size = r.size
	b.set_meta(what, id)
	b.pressed.connect(func():
		Sfx.play("click")
		set(what, id)
		queue_redraw())
	add_child(b)

func _draw() -> void:
	super()
	if _heroes.size() > 1:
		for k in _heroes.size():
			_draw_card(_card_rect(k), _heroes[k])
	if _worlds.size() > 1:
		for k in _worlds.size():
			_draw_place(_place_rect(k), _worlds[k])
	if SaveFile.exists():
		UI.text_c(self, "The run you have going will be lost.", Vector2(640, box.end.y - 112), 20, UI.HURT_INK)

func _draw_card(r: Rect2, id: String) -> void:
	var d: Dictionary = Heroes.DATA[id]
	var on := id == hero
	if on:
		Pnt.rrect(self, r.grow(7), 24, UI.GOLD)
	UI.panel(self, r, Color("#fff1c2") if on else Color("#fffdf6"), 18)
	Pnt.image(self, UI.model_image(d["model"], 120), Vector2(r.get_center().x - 60, r.position.y + 10))
	UI.text_c(self, d["name"], Vector2(r.get_center().x, r.position.y + 146), 25, UI.TEXT)
	UI.text_c(self, "{heart}%d" % d["hp"], Vector2(r.get_center().x, r.position.y + 174), 20, UI.TEXT)
	UI.wrapped(self, d["text"], Rect2(r.position + Vector2(14, 190), Vector2(r.size.x - 28, 82)), 16, UI.TEXT)

func _draw_place(r: Rect2, id: String) -> void:
	var d: Dictionary = Worlds.DATA[id]
	var on := id == world
	if on:
		Pnt.rrect(self, r.grow(7), 24, UI.GOLD)
	UI.panel(self, r, Color("#fff1c2") if on else Color("#fffdf6"), 18)
	Pnt.image(self, UI.model_image(d["model"], 76), Vector2(r.position.x + 10, r.position.y + 16))
	UI.text(self, d["name"], r.position + Vector2(94, 12), 22, UI.TEXT)
	UI.wrapped(self, d["text"], Rect2(r.position + Vector2(94, 42), Vector2(r.size.x - 106, 66)), 15, UI.TEXT)
