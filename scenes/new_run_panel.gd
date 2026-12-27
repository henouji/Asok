class_name NewRunPanel
extends Overlay
## New run: who to play, once there is more than the Knight. It also warns when a saved run would be lost.
## Every choice is a row of cards; Start hands all of them to main.start_run().

const CARD := Vector2(260, 280)
const GAP := 24.0

var main
var seed_text := ""
var hero := "knight"
var _heroes: Array = []

func _ready() -> void:
	title = "New run"
	_heroes = Heroes.available()
	hero = Settings.hero if Settings.hero in _heroes else "knight"
	var choose := _heroes.size() > 1
	var h := 180.0 + (CARD.y + 16.0 if choose else 0.0) + (44.0 if SaveFile.exists() else 0.0)
	var w := maxf(500.0, _heroes.size() * (CARD.x + GAP) + 60.0)
	box = Rect2(640.0 - w / 2.0, 360.0 - h / 2.0, w, h)
	if choose:
		for k in _heroes.size():
			_card_button(k)
	var y := box.end.y - 84.0
	UI.button(self, "Start", Rect2(650, y, 200, 60), _start)
	ToyTheme.plain(UI.button(self, "Back", Rect2(430, y, 200, 60), close))

func _start() -> void:
	Settings.hero = hero
	Settings.save()
	main.start_run(seed_text, hero)

func _card_rect(k: int) -> Rect2:
	var w := _heroes.size() * (CARD.x + GAP) - GAP
	return Rect2(Vector2(640.0 - w / 2.0 + k * (CARD.x + GAP), box.position.y + 82.0), CARD)

## The button of a card is invisible: _draw paints the card.
func _card_button(k: int) -> void:
	var b := Button.new()
	b.flat = true
	b.position = _card_rect(k).position
	b.size = CARD
	b.set_meta("hero", _heroes[k])
	b.pressed.connect(func():
		Sfx.play("click")
		hero = _heroes[k]
		queue_redraw())
	add_child(b)

func _draw() -> void:
	super()
	if _heroes.size() > 1:
		for k in _heroes.size():
			_draw_card(_card_rect(k), _heroes[k])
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
