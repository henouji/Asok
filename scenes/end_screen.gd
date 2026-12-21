extends Control
var main
var run: RunState

func _ready() -> void:
	UI.button(self, "Restart", Rect2(540, 520, 200, 60), func(): main.show_start())

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	Pnt.rect(self, Rect2(Vector2.ZERO, Vector2(1280, 720)), UI.BG)
	var won := run.phase == "victory"
	UI.text_c(self, "VICTORY" if won else "DEFEAT", Vector2(640, 140), 72, UI.GOOD if won else UI.COL_A)
	var sub := "The Warden is dead." if won else "Killed by %s." % run.death_enemy
	UI.text_c(self, sub, Vector2(640, 215), 26, UI.DIM)
	var lines := ["Fights won: %d" % run.fights_won, "Level reached: %d" % run.level,
		"Turns taken: %d" % run.turns, "Seed: %d" % run.seed_value]
	for i in lines.size():
		UI.text_c(self, lines[i], Vector2(640, 300 + i * 46), 30)
