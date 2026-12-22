extends Control
var main
var run: RunState

func _ready() -> void:
	UI.button(self, "Restart", Rect2(530, 560, 220, 66), func(): main.show_start())

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	UI.sky(self)
	var won := run.phase == "victory"
	UI.text_c(self, "VICTORY" if won else "DEFEAT", Vector2(640, 120), 96, UI.GOLD if won else UI.COL_A, 6, UI.EDGE)
	var sub := "The Warden is beaten. The keep is safe." if won else "Killed by %s." % run.death_enemy
	UI.text_c(self, sub, Vector2(640, 205), 28, UI.TEXT, 3, Color("#fffdf6"))
	var pr := Rect2(440, 250, 400, 280)
	UI.panel(self, pr)
	var lines := ["Fights won: %d" % run.fights_won, "Level reached: %d" % run.level,
		"Turns taken: %d" % run.turns, "Seed: %d" % run.seed_value]
	for i in lines.size():
		UI.text_c(self, lines[i], Vector2(640, 300 + i * 58), 30, UI.TEXT)
