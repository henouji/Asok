class_name Touch
extends RefCounted
## What is different when the game is played with a finger. Godot also sends every tap as a mouse click
## (is_tap tells the two apart), so buttons need nothing special.

static var used := false   # the last thing the player used was a finger, not a mouse

const WORDS := [["Click or press Space", "Tap"], ["right-drag to move, wheel to zoom, R to reset", "pinch to zoom in, then drag to move"],
	["point at anything, or at the ?", "tap anything, or the ?"], ["Click", "Tap"], ["click", "tap"], ["Point at", "Tap"], ["point at", "tap"]]

## Every input event goes through here, from main.gd.
static func note(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or ev.device == InputEvent.DEVICE_ID_EMULATION:
		used = true
	elif ev is InputEventMouse and ev.device >= 0:   # below 0: made by Godot itself
		used = false

## A mouse event that a finger made. Godot also repeats the last mouse position by itself, which then is where a finger was.
static func is_tap(ev: InputEvent) -> bool:
	return ev.device == InputEvent.DEVICE_ID_EMULATION or ev is InputEventMouseMotion and used

## Help text for the hand in use: "Click a space" is "Tap a space" on a touch screen.
static func words(s: String) -> String:
	if used:
		for w in WORDS:
			s = s.replace(w[0], w[1])
	return s
