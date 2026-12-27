extends Control
## A Rest: the camp at dusk, and how much HP it gave back.
var main
var run: RunState

const BOX := Rect2(390, 566, 500, 124)

func _ready() -> void:
	Sfx.play("rest")
	var d := Diorama.new()
	d.hero = run.hero
	d.winter = run.world == "frozen"
	d.fit_rect = Rect2(200, 130, 880, 400)
	Daylight.view(self, Daylight.DUSK).add_child(d)
	UI.button(self, "Continue", Rect2(BOX.end.x + 24, BOX.position.y + 29, 200, 66), func():
		run.continue_after_rest()
		main.refresh())

func refresh() -> void:
	queue_redraw()

func _process(_dt: float) -> void:
	queue_redraw()   # the stars twinkle

func _draw() -> void:
	_stars()
	UI.text_c(self, "REST", Vector2(640, 78), 72, Color("#ffd98a"), 6, UI.EDGE)
	UI.panel(self, BOX)
	UI.text_c(self, run.message, Vector2(640, BOX.position.y + 36), 25, UI.TEXT)
	UI.pill(self, Rect2(480, BOX.position.y + 68, 320, 34), float(run.hp) / run.max_hp, UI.COL_A, "%d / %d" % [run.hp, run.max_hp])

## Stars in the upper corners, clear of the island and the title.
func _stars() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in 46:
		var p := Vector2(fmod(i * 311.0 + 40.0, 1280.0), fmod(i * 173.0, 330.0) + 8.0)
		if absf(p.x - 640.0) < 540.0 - p.y * 0.2 and p.y > 110.0 or absf(p.x - 640.0) < 130.0:
			continue
		var s := 2.0 + (i % 3)
		Pnt.rect(self, Rect2(p, Vector2(s, s)), Color(1.0, 0.97, 0.85, 0.55 + 0.4 * sin(t * (1.0 + i % 4) + i)))
