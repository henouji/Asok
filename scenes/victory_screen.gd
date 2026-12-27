extends Control
## Shown after the Warden falls: the player on the podium, confetti, the run's numbers.
var main
var run: RunState
var t := 0.0

const STATS := Rect2(800, 220, 400, 330)

func _ready() -> void:
	Sfx.play("victory")
	var d := Diorama.new()
	d.hero = run.hero
	d.kind = "podium"
	d.winter = run.world == "frozen"
	d.boss_name = Enemies.BOSSES[run.world]
	d.fit_rect = Rect2(60, 200, 700, 440)
	Daylight.view(self).add_child(d)
	UI.button(self, "Play again", Rect2(800, 584, 190, 66), func(): main.new_run(self))
	ToyTheme.plain(UI.button(self, "Main menu", Rect2(1010, 584, 190, 66), func(): main.show_start()))

func refresh() -> void:
	queue_redraw()

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	_confetti()
	UI.text_c(self, "VICTORY", Vector2(640, 78), 96, UI.GOLD, 8, UI.EDGE)
	for k in 6:   # three gold stars on each side
		var x := (290.0 + (k % 3) * 62.0) * (-1.0 if k < 3 else 1.0)
		var r := 26.0 - 5.0 * (k % 3)
		UI.star(self, Vector2(640 + x, 80), r + 5.0, UI.EDGE)
		UI.star(self, Vector2(640 + x, 80), r, UI.GOLD)
	UI.text_c(self, "The %s is beaten. The keep is safe." % Enemies.BOSSES[run.world], Vector2(640, 158), 28, UI.TEXT, 3, Color("#fffdf6"))
	UI.panel(self, STATS)
	var rows := [["Fights won", str(run.fights_won)], ["Level reached", str(run.level)],
		["HP left", "%d / %d" % [run.hp, run.max_hp]], ["Turns taken", str(run.turns)], ["Seed", str(run.seed_value)]]
	for i in rows.size():
		var y := STATS.position.y + 26 + i * 58
		UI.text(self, rows[i][0], Vector2(STATS.position.x + 26, y), 24, UI.TEXT)
		var v: String = rows[i][1]
		UI.text(self, v, Vector2(STATS.end.x - 26 - UI.text_w(v, 26, UI.bold()), y - 2), 26, UI.GOLD_INK)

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
