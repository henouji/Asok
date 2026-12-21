extends Control
var main
var run: RunState

func _ready() -> void:
	UI.button(self, "Continue", Rect2(540, 430, 200, 60), func():
		run.continue_after_rest()
		main.refresh())

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	Pnt.rect(self, Rect2(Vector2.ZERO, Vector2(1280, 720)), UI.BG)
	UI.text_c(self, "REST", Vector2(640, 160), 56, UI.GOOD)
	UI.text_c(self, run.message, Vector2(640, 280), 28)
	UI.text_c(self, "HP %d / %d" % [run.hp, run.max_hp], Vector2(640, 340), 24, UI.DIM)
	UI.text_c(self, "Seed %d" % run.seed_value, Vector2(640, 660), 16, UI.DIM)
