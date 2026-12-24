class_name PaperSheet
extends Control
## A sheet of paper lying over the screen for a while. Esc or a press beside it takes it away.

signal opened
signal closed

const EDGE := 12.0  # free paper around what is on the sheet

## Pressing this does not close the sheet: the button that opened it does it itself.
var opener: Control
## When set, only a click here counts as a press beside the sheet. It goes no further.
var beside: Control

var _paper := paper_box()


## The paper and the shadow of a sheet, also for papers that are not one.
static func paper_box() -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = Paper.PAPER
	out.set_corner_radius_all(4)
	out.shadow_color = Color(Paper.INK, 0.28)
	out.shadow_size = 14
	out.shadow_offset = Vector2(2, 4)
	return out


func _init() -> void:
	visible = false


func open() -> void:
	if get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling != self and sibling is PaperSheet and sibling.visible:
				sibling.dismiss()
	show()
	opened.emit()


## Another sheet takes its place without choosing an action on this one.
func dismiss() -> void:
	close()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _draw() -> void:
	draw_style_box(_paper, Rect2(Vector2.ZERO, size))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = make_input_local(event).position
		var on_opener := opener != null and opener.is_visible_in_tree() \
				and Rect2(Vector2.ZERO, opener.size).has_point(opener.make_input_local(event).position)
		if not Rect2(Vector2.ZERO, size).has_point(at) and not on_opener:
			if beside != null:
				if not beside.is_visible_in_tree() or not Rect2(Vector2.ZERO, beside.size).has_point(beside.make_input_local(event).position):
					return
				get_viewport().set_input_as_handled()
			close()
