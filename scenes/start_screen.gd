extends Control
var main
var field: LineEdit

func _ready() -> void:
	field = LineEdit.new()
	field.placeholder_text = "blank = random"
	field.text = main.last_seed_text
	field.position = Vector2(540, 360)
	field.size = Vector2(200, 44)
	field.add_theme_font_size_override("font_size", 22)
	field.text_submitted.connect(func(_t): _go())
	add_child(field)
	UI.button(self, "Start", Rect2(540, 430, 200, 56), _go)

func _go() -> void:
	main.start_run(field.text)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), UI.BG)
	UI.text_c(self, "ASOK", Vector2(640, 130), 72)
	UI.text_c(self, "your board is your deck", Vector2(640, 200), 24, UI.DIM)
	UI.wrapped(self, "Roll two dice, pick one, and move around the ring. The space you land on is your action. Every lap past Start is a level up: add, upgrade or remove spaces. Beat the Warden.",
		Rect2(340, 235, 600, 90), 18, UI.TEXT)
	UI.text_c(self, "Seed (number)", Vector2(640, 345), 16, UI.DIM)
