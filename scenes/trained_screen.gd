extends Control
## After the practice game: what a real run adds, and on to one.
var main
var run: RunState

const LINES := [
	["go", "The path forks. You see every monster before you choose."],
	["elite", "A gold slab is an Elite: harder, but it also pays a tower."],
	["skull", "If you fall, the run is over. Your ring starts fresh each time."],
	["crown", "The Warden waits at the end. Beat it to win."],
]

func _ready() -> void:
	Sfx.play("victory")
	if SaveFile.exists():   # a new run would end the saved one: that is asked at the main menu
		UI.button(self, "Main menu", Rect2(530, 610, 220, 66), main.show_start)
	else:
		UI.button(self, "Start a run", Rect2(410, 610, 220, 66), main.start_run.bind(""))
		ToyTheme.plain(UI.button(self, "Main menu", Rect2(650, 610, 220, 66), main.show_start))

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	UI.sky(self)
	UI.text_c(self, "YOU'RE READY!", Vector2(640, 90), 80, UI.GOLD, 6, UI.EDGE)
	UI.text_c(self, "In a real run:", Vector2(640, 176), 28, UI.TEXT, 3, Color("#fffdf6"))
	var pr := Rect2(270, 220, 740, 340)
	UI.panel(self, pr)
	for k in LINES.size():
		var y := pr.position.y + 34 + k * 72
		Glyph.draw(self, LINES[k][0], Vector2(pr.position.x + 62, y + 28), 48)
		UI.text(self, LINES[k][1], Vector2(pr.position.x + 108, y + 13), 21, UI.TEXT)
