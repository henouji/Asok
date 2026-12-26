class_name Overlay
extends Control
## A panel over the whole screen, with a title and a button that closes it: options, how to play, the
## pause menu. What is behind it goes dim and gets no clicks. Esc closes the one on top. It keeps
## working while the game is paused.

signal closed

const VEIL := Color(0.1, 0.12, 0.25, 0.45)

var title := ""
var box := Rect2(390, 150, 500, 420)
var _focus_before := Control.FOCUS_BEHAVIOR_INHERITED

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED

## The keyboard works this panel only, not the buttons behind it.
func _enter_tree() -> void:
	get_viewport().gui_release_focus()
	_focus_before = get_parent().focus_behavior_recursive
	get_parent().focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

func _exit_tree() -> void:
	get_parent().focus_behavior_recursive = _focus_before

func close() -> void:
	closed.emit()
	queue_free()

## The gold button at the bottom of the panel.
func close_button(label: String) -> Button:
	return UI.button(self, label, Rect2(box.get_center().x - 110, box.end.y - 86, 220, 60), close)

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	else:
		start_keys(self, ev)

## The arrow keys work from the first press, without a highlight before that.
static func start_keys(on: Control, ev: InputEvent) -> void:
	var v := on.get_viewport()
	if v.gui_get_focus_owner() != null or not (ev.is_action_pressed("ui_down") or ev.is_action_pressed("ui_up")):
		return
	for ch in on.get_children():
		if ch is Button:
			v.set_input_as_handled()
			ch.grab_focus()
			return

func _draw() -> void:
	Pnt.rect(self, Rect2(0, 0, 1280, 720), VEIL)
	UI.panel(self, box, UI.PANEL, 24)
	UI.text_c(self, title, Vector2(box.get_center().x, box.position.y + 46), 40, UI.GOLD, 4, UI.EDGE)
