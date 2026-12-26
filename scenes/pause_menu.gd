class_name PauseMenu
extends Overlay
## Esc or the menu button during a run. The run is saved after every action, so leaving loses nothing.

var main

func _ready() -> void:
	title = "Paused"
	box = Rect2(470, 130, 340, 430)
	get_tree().paused = true
	closed.connect(func(): get_tree().paused = false)
	var x := box.position.x + 40
	UI.button(self, "Resume", Rect2(x, 226, 260, 60), close)
	ToyTheme.plain(UI.button(self, "How to play", Rect2(x, 300, 260, 60), func(): add_child(HowToPlay.new())))
	ToyTheme.plain(UI.button(self, "Options", Rect2(x, 374, 260, 60), main.open_options.bind(self)))
	ToyTheme.plain(UI.button(self, "Main menu", Rect2(x, 448, 260, 60), func():
		close()
		main.show_start(), "" if main.run.training else "Your run is saved"))
