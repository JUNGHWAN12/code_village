class_name MapThings
extends RefCounted
## What only some levels have on their maps: Marta's basket beside the flag, and the note that says where the
## goal is. StageLayout keeps the places free.

## On the ground, under everything that stands. Stage puts it in the village.
var note := Note.new()

var _stage: Stage
var _basket: BoardParts.Toy  # null on most levels
var _goal: Vector2


func _init(stage: Stage) -> void:
	_stage = stage


## Before the stage makes the plan for the new map.
func show_level(world: GridWorld, level: int) -> void:
	if _basket != null:
		_basket.free()
		_basket = null
	_goal = world.goal
	var number := Levels.number(level)
	if number in StageLayout.BASKETS:
		_basket = BoardParts.Toy.new("basket", _goal + StageLayout.BASKET, StageLayout.TILE_TOP)
	note.noted = number == StageLayout.NOTED
	show_note()


## After every new plan.
func lay_out() -> void:
	if _basket != null:
		if _basket.get_parent() == null:
			_stage._add_toy(_basket)
		_basket.stand(_stage.plan)
		_basket.lie_on(_stage._lawn)
	note.plan = _stage.plan
	note.goal = _goal
	note.queue_redraw()


## The basket goes down to the lawn beside the goal when a robot comes, like the flag goes to the back.
func make_way() -> void:
	if _basket == null:
		return
	var home := StageLayout.point(_stage.plan, _goal + StageLayout.BASKET)
	var aside := StageLayout.point(_stage.plan, _goal + StageLayout.BASKET_ASIDE, 0.0)
	_basket.move(home.lerp(aside, _stage.crowding(StageLayout.point(_stage.plan, _goal))))


func show_note() -> void:
	note.visible = note.noted and _stage.goal_note


## "여기가 목표예요" with an arrow to the ring, in pencil where the paper shows through the grass.
class Note:
	extends Node2D

	const TEXT := "여기가 목표예요"
	const TEXT_SIZE := 17
	const UNDER := Paper.PAPER
	const UNDER_WIDTH := 9.0  # around the letters and the arrow
	const LINE := 2.0
	const HEAD := 8.0  # length of the arrow's head

	var noted: bool = false  # this level has the note
	var plan: Dictionary
	var goal: Vector2

	func text_box() -> Rect2:
		var room: Rect2 = plan["note"]
		var font := Paper.font("body")
		var size := font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE)
		return Rect2(room.end.x - size.x - UNDER_WIDTH / 2.0, room.position.y + UNDER_WIDTH / 2.0, size.x, size.y)

	## From the words to the ring, stopping at the edge of the board.
	func arrow() -> PackedVector2Array:
		var words := text_box()
		var from := Vector2(words.position.x + 0.2 * words.size.x, words.end.y + 3.0)
		var to: Vector2 = StageLayout.point(plan, goal) + StageLayout.NOTE_TIP * plan["cell"]
		var out := PackedVector2Array()
		for i in 13:
			out.append(from.bezier_interpolate(Vector2(from.x, lerpf(from.y, to.y, 0.6)), Vector2(lerpf(from.x, to.x, 0.4), to.y), to, i / 12.0))
		return out

	## All of it.
	func box() -> Rect2:
		var out := text_box()
		for point in arrow():
			out = out.expand(point)
		return out.grow(UNDER_WIDTH / 2.0)

	func _draw() -> void:
		if plan.is_empty() or not plan["note"].has_area():
			return
		var line := arrow()
		var tip := line[-1]
		var back := tip.direction_to(line[-3])
		var head := PackedVector2Array([tip + back.rotated(0.6) * HEAD, tip, tip + back.rotated(-0.6) * HEAD])
		var font := Paper.font("body")
		var words := text_box()
		var base := words.position + Vector2(0, font.get_ascent(TEXT_SIZE))
		draw_string_outline(font, base, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, int(UNDER_WIDTH), UNDER)
		for part: PackedVector2Array in [line, head]:
			draw_polyline(part, UNDER, UNDER_WIDTH * 0.7, true)
		draw_string(font, base, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Paper.PENCIL)
		for part: PackedVector2Array in [line, head]:
			draw_polyline(part, Paper.PENCIL, LINE, true)
