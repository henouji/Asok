extends RefCounted
var t

## On a touch screen no help text asks for a click, a mouse or a key.
func test_words() -> bool:
	var re := RegEx.create_from_string("\"([^\"\\n]*\\b(?i:click|point at|right-drag)\\b[^\"\\n]*)\"")
	var bad := RegEx.create_from_string("(?i)\\b(click|point at|mouse|wheel|press|right-drag)\\b")
	var seen := 0
	Touch.used = true
	for f in ["fight_screen", "map_screen", "tutorial"]:
		for m in re.search_all(FileAccess.get_file_as_string("res://scenes/%s.gd" % f)):
			if m.get_string(1) != "click":   # the sound
				seen += 1
				t.check(bad.search(Touch.words(m.get_string(1))) == null, "%s: %s" % [f, Touch.words(m.get_string(1))])
	Touch.used = false
	t.check(seen > 20, "found the help texts (%d)" % seen)
	t.check(Touch.words("Click a space.") == "Click a space.", "with a mouse the words stay")
	return true

func test_mouse_or_finger() -> bool:
	Touch.note(InputEventScreenTouch.new())
	var mv := InputEventMouseMotion.new()
	mv.device = InputEvent.DEVICE_ID_EMULATION
	Touch.note(mv)
	t.check(Touch.used, "a tap's own mouse event is still a finger")
	mv = InputEventMouseMotion.new()
	Touch.note(mv)
	t.check(Touch.used and Touch.is_tap(mv), "in a browser a sliding finger moves the mouse too")
	Touch.note(InputEventMouseButton.new())
	t.check(not Touch.used and not Touch.is_tap(mv), "a click of a real mouse")
	return true
