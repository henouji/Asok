extends Control
var main
var run: RunState

func _ready() -> void:
	Sfx.play("rest")
	UI.button(self, "Continue", Rect2(530, 450, 220, 66), func():
		run.continue_after_rest()
		main.refresh())

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	UI.sky(self)
	UI.text_c(self, "REST", Vector2(640, 150), 72, UI.GOOD, 5, UI.EDGE)
	var pr := Rect2(390, 240, 500, 150)
	UI.panel(self, pr)
	UI.text_c(self, run.message, Vector2(640, 290), 26, UI.TEXT)
	UI.pill(self, Rect2(480, 330, 320, 34), float(run.hp) / run.max_hp, UI.COL_A, "HP %d / %d" % [run.hp, run.max_hp])
	UI.text_c(self, "Seed %d" % run.seed_value, Vector2(640, 670), 16, UI.DIM)
