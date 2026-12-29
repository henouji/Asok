class_name OptionsPanel
extends Overlay
## The player's options, opened from the main menu and the pause menu. Each change is saved at once.
## One row per option, ROW apart: label on the left, control on the right.

const ROW := 64.0
const PRIVACY := "https://github.com/henouji/asok/blob/main/PRIVACY.md"   # Google Play wants a link inside the game too

var main
var _y := 0.0

func _ready() -> void:
	title = "Options"
	box = Rect2(390, 148, 500, 200)   # grows with the rows
	_y = box.position.y + 100
	var sl := HSlider.new()
	sl.min_value = 0.5
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = Settings.brightness
	sl.value_changed.connect(func(v):
		Settings.brightness = v
		main.apply_brightness()
		Settings.save())
	row("Brightness", sl)
	var vol := HSlider.new()
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = Settings.sound_volume
	vol.value_changed.connect(func(v):
		Settings.sound_volume = v
		Sfx.apply_volume()
		Sfx.play("keg")   # so that you hear how loud it is
		Settings.save())
	row("Sound", vol)
	var mus := HSlider.new()
	mus.max_value = 1.0
	mus.step = 0.05
	mus.value = Settings.music_volume
	mus.value_changed.connect(func(v):
		Settings.music_volume = v
		Music.apply_volume()
		Settings.save())
	row("Music", mus)
	var shake := CheckBox.new()
	shake.button_pressed = Settings.reduce_shake
	shake.toggled.connect(func(on):
		Settings.reduce_shake = on
		main.apply_reduce_shake()
		Settings.save())
	row("Reduce shake", shake)
	shake.size.x = 0   # just the box
	var priv := Button.new()
	priv.text = "Privacy policy"
	priv.pressed.connect(func(): OS.shell_open(PRIVACY))
	ToyTheme.plain(priv)
	row("Your data", priv)
	box.size.y = _y - box.position.y + 100
	close_button("Done")

func row(label: String, control: Control) -> void:
	var lb := Label.new()
	lb.text = label
	lb.position = Vector2(box.position.x + 44, _y)
	lb.size = Vector2(170, 40)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_font_size_override("font_size", 22)
	add_child(lb)
	control.position = Vector2(box.position.x + 226, _y)
	control.size = Vector2(230, 40)
	add_child(control)
	_y += ROW
