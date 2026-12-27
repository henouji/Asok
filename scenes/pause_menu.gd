class_name PauseMenu
extends Overlay
## Esc or the menu button during a run. The run is saved after every action, so leaving loses nothing.

var main

func _ready() -> void:
	title = "Paused"
	box = Rect2(470, 130, 340, 470)
	get_tree().paused = true
	closed.connect(func(): get_tree().paused = false)
	var x := box.position.x + 40
	UI.button(self, "Resume", Rect2(x, 226, 260, 60), close)
	ToyTheme.plain(UI.button(self, "How to play", Rect2(x, 300, 260, 60), func(): add_child(HowToPlay.new())))
	ToyTheme.plain(UI.button(self, "Options", Rect2(x, 374, 260, 60), main.open_options.bind(self)))
	ToyTheme.plain(UI.button(self, "Main menu", Rect2(x, 448, 260, 60), func():
		close()
		main.show_start(), "" if main.run.training else "Your run is saved"))

## The counters of the run, under the buttons.
func _draw() -> void:
	super()
	var r: RunState = main.run
	if r.training:
		return
	var lines := ["Level %d  ·  %d fight%s won" % [r.level, r.fights_won, "" if r.fights_won == 1 else "s"], "Seed %d" % r.seed_value]
	if r.combat != null and r.phase == "fight":
		lines[1] = "Turn %d  ·  " % (r.combat.turns + 1) + lines[1]
	for k in lines.size():
		UI.text_c(self, lines[k], Vector2(box.get_center().x, 540 + 26 * k), 18, UI.DIM)
