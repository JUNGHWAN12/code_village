class_name PressGuard
extends Node
## One press does one thing: the second press of a double-click and the repeats of a held key do nothing to
## what is on the screen only because of the first press. It must be the last one in the tree, to see every
## event before the others.

const HELD_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]  # these press buttons and also write

var _clicked: bool = false  # the last press was one of the mouse, so the second of a double-click can follow
var _opened: bool = false  # something new lies on the screen since the last press
var _uncovered: Array[Rect2] = []  # where something was taken away since the last press
var _held: Dictionary[Key, bool] = {}  # the keys that are down, true: their repeats do nothing


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_forget(false)
		_held.clear()


func _forget(clicked: bool) -> void:
	_clicked = clicked
	_opened = false
	_uncovered.clear()


func on_opened() -> void:
	_opened = _clicked
	_latch()


## `place` is what the sheet kept from being pressed.
func on_closed(place: Rect2) -> void:
	if _clicked:
		_uncovered.append(place)
	_latch()


func _latch() -> void:
	for key in _held:
		_held[key] = true


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_forget(false)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.double_click:
			_forget(true)
		elif _opened or _uncovered.any(func(place: Rect2) -> bool: return place.has_point(event.position)):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode in HELD_KEYS:
		if not event.pressed:
			_held.erase(event.keycode)
		elif not event.echo:
			_held[event.keycode] = event.ctrl_pressed  # Ctrl+Enter runs the program and never writes
		elif _held.get(event.keycode, false):
			get_viewport().set_input_as_handled()
