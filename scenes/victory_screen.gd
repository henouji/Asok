extends Control
## Shown after the Warden falls: the knight, a gold banner, confetti, the run's numbers.
var main
var run: RunState
var t := 0.0

func _ready() -> void:
	Sfx.play("victory")
	UI.button(self, "Play again", Rect2(400, 600, 220, 66), func(): main.start_run(""))
	UI.button(self, "Main menu", Rect2(660, 600, 220, 66), func(): main.show_start())

func refresh() -> void:
	queue_redraw()

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	UI.sky(self)
	_confetti()
	# banner
	var br := Rect2(290, 40, 700, 150)
	UI.panel(self, br, UI.GOLD, 28)
	UI.text_c(self, "VICTORY", Vector2(640, 100), 88, Color.WHITE, 6, UI.EDGE)
	UI.text_c(self, "The Warden is beaten. The keep is safe.", Vector2(640, 222), 28, UI.TEXT, 3, Color("#fffdf6"))
	# three gold stars
	for k in 3:
		UI.star(self, Vector2(560 + k * 80, 270), 32 if k == 1 else 26, UI.EDGE)
		UI.star(self, Vector2(560 + k * 80, 270), 27 if k == 1 else 21, UI.GOLD)
	# knight
	var kr := Rect2(150, 320, 200, 200)
	UI.panel(self, kr)
	Pnt.image(self, UI.portrait(72), kr.get_center() - Vector2(36, 34))
	UI.text_c(self, "The Knight", Vector2(250, 548), 24, UI.TEXT)
	# stats
	var pr := Rect2(420, 310, 460, 260)
	UI.panel(self, pr)
	var rows := [["Fights won", str(run.fights_won)], ["Level reached", str(run.level)],
		["HP left", "%d / %d" % [run.hp, run.max_hp]], ["Turns taken", str(run.turns)]]
	for i in rows.size():
		var y := 345 + i * 56
		UI.text(self, rows[i][0], Vector2(450, y), 28, UI.TEXT)
		var v: String = rows[i][1]
		UI.text(self, v, Vector2(850 - UI.text_w(v, 30, UI.bold()), y - 2), 30, UI.GOLD_INK)
	UI.text_c(self, "Seed %d" % run.seed_value, Vector2(1060, 440), 22, UI.DIM)

## Paper bits falling; fixed positions from the index so it needs no state.
func _confetti() -> void:
	var cols := [UI.COL_A, UI.COL_D, UI.COL_C, UI.GOLD, UI.GOOD]
	for i in 60:
		var x := fmod(i * 211.0, 1280.0)
		var y := fmod(i * 97.0 + t * (50.0 + (i % 5) * 18.0), 760.0) - 20.0
		var ang := t * (1.0 + (i % 3)) + i
		var c: Vector2 = Vector2(x + sin(t + i) * 14.0, y)
		var d := Vector2(cos(ang), sin(ang)) * 7.0
		Pnt.line(self, c - d, c + d, cols[i % cols.size()], 6.0)
