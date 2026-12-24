class_name StageLayout
extends RefCounted
## Works out where everything of a level stands: the boards, the chapter's building, the villager,
## houses, trees and small things. Draws nothing. The same input always gives the same village.
##
## Two rules hold on every map: no picture covers the top of a path cell, and nothing in front covers the
## villager or the chapter's building. Things may stand in front of each other as houses and trees do in a
## village (HIDE says how much), but the ground they stand on never overlaps.
## Lengths inside are pixels of the screen; "c" in the comments is one cell.

const TILT := 0.766044  # screen height of one cell of ground
const LIFT := 0.642788  # screen height of one cell of height
const TILE_TOP := 0.145  # height of the boards, in cells

const BIGGEST_CELL := 104.0
const SMALLEST_CELL := 56.0
const FOLLOW_CELL := 64.0  # maps too wide for the screen: the view follows the robot
const PICTURE_CELL := 192.0  # pixels of the pictures for one cell

## Levels by the number players see: the code reads positions / the request speaks of fog.
const NUMBERED: Array[int] = [13, 21, 22, 23, 43, 45, 46]
const FOG_ON_GOALS: Array[int] = [9, 39]
const FOG_ON_PATH: Array[int] = [31]
const FLAG_ASIDE := Vector2(0.42, -0.33)  # in cells: where the flag makes way for a robot, at the back of the board
const NUMBERS_ROOM := 20.0  # kept free above and left of the path for the numbers
## Levels with Marta's basket. It stands on the lawn right beside the goal, which is at the right end of the path
## there. In cells from the middle of the goal.
const BASKETS: Array[int] = [1, 2]
const BASKET := Vector2(0.74, 0.36)
## The level with a note beside the flag, which says where the goal is.
const NOTED := 1
const NOTE_WIDTH := 136.0  # of the words, in pixels
const NOTE_ROOM := Rect2(0.52, -0.76, 0.18, 0.86)  # from the middle of the goal, in cells of the screen, words not counted
const NOTE_TIP := Vector2(0.6, -0.12)  # where the arrow ends

const ROOF_OVER := 34.0  # roofs and treetops may stand out above the lawn this far
const VILLAGER_NEAR := 2.5  # cells from the middle of the nearest board
const SIZES: Array[float] = [1.0, 0.9, 0.8, 0.7, 0.6]
const HOUSES: Array[String] = ["house_0", "house_1", "house_2", "house_3"]
const BIG_TREES: Array[String] = ["tree_0", "tree_3", "tree_1", "tree_3"]
const SMALL_TREES: Array[String] = ["tree_2", "tree_4"]
## How much of a picture may be hidden by the things in front of it.
const HIDE: Dictionary = {"building": 0.0, "villager": 0.0, "house": 0.2, "tree": 0.5, "small": 0.05}
## The doorstep, from the foot, in cells. A building that is not here has no road (ch10 is a stall).
const DOORS: Dictionary = {
	"ch01": Vector2(-0.41, 0.42), "ch03": Vector2(-0.53, 0.26),
	"house_0": Vector2(0.07, 0.48), "house_1": Vector2(-0.42, 0.42),
	"house_2": Vector2(-0.07, 0.43), "house_3": Vector2(-0.29, 0.44),
}

## Pictures that are not made yet: as big as the biggest one of their kind (ch03, ivan).
const PLANNED_BUILDING := {"foot": Vector2(303.7, 398.2), "box": Rect2(28, 28, 570, 463)}
const PLANNED_VILLAGER := {"foot": Vector2(97.7, 240.9), "box": Rect2(29, 28, 148, 248)}
const PLANNED: Dictionary = {
	"ch04": PLANNED_BUILDING, "ch05": PLANNED_BUILDING, "ch06": PLANNED_BUILDING,
	"ch07": PLANNED_BUILDING, "ch08": PLANNED_BUILDING, "ch09": PLANNED_BUILDING, "ch11": PLANNED_BUILDING,
	"ch12": PLANNED_BUILDING, "ch13": PLANNED_BUILDING, "ch14": PLANNED_BUILDING, "ch15": PLANNED_BUILDING,
	"boris": PLANNED_VILLAGER, "vera": PLANNED_VILLAGER, "toma": PLANNED_VILLAGER, "natasha": PLANNED_VILLAGER,
	"mikhail": PLANNED_VILLAGER, "petra": PLANNED_VILLAGER, "igor": PLANNED_VILLAGER, "anna": PLANNED_VILLAGER,
	"vlad": PLANNED_VILLAGER,
}


## One thing on the lawn.
class Thing:
	var name: String
	var kind: String  # a key of HIDE
	var foot: Vector2
	var size: float
	var box: Rect2  # the picture without its shadow
	var base: Rect2  # the ground it stands on
	var hidden: float = 0.0  # share of the box covered so far


var _cell: float
var _origin: Vector2  # the ground in the middle of cell (0, 0)
var _field: Rect2  # the lawn: the area, or wider than the screen when the view follows the robot
var _box: Rect2i
var _path: Array[Vector2i] = []
var _signs: Array[Vector2i] = []
var _goals: Array[Vector2i] = []
var _starts: Array[Vector2i] = []
var _flags: PackedVector2Array = []  # the feet of the flags, at rest and put aside
var _numbers: bool
var _number: int  # of the level
var _note: Rect2
var _keep: Array[Rect2] = []  # nothing may cover these
var _columns: Dictionary = {}  # column -> Vector2(top, bottom) of its path on screen
var _things: Array[Thing] = []
var _middles: PackedVector2Array = []  # where the things stand, for distances
var _big_middles: PackedVector2Array = []  # the same for houses, the building and the villager
var _roads: Array[PackedVector2Array] = []
var _road_dots: PackedVector2Array = []  # every third point of the roads
var _pond: Rect2
var _pictures: Dictionary = {}  # name -> its box around the foot, in cells
var _spots: Dictionary = {}  # "name size" -> places where the picture is on the lawn and off the path
var _rng := RandomNumberGenerator.new()


## {"cell": float, "origin": Vector2, "follow": bool, "box": Rect2i, "path": Array[Vector2i],
##  "props": [{"sprite": String, "at": Vector2, "size": float}],   back to front; "at" in cells, on the ground
##  "villager": Vector2 (in cells), "roads": Array[PackedVector2Array] (screen, from a door to the path),
##  "seed": int (for whatever else is up to chance in this village),
##  "note": Rect2 (screen, room for the note beside the flag, empty = none),
##  "numbers": bool, "fog": Array[Vector2i], "coast": PackedVector2Array (screen, closed),
##  "pond": Rect2 (screen, empty = none)}
## "path" has the cells with a board; a signpost stands on grass and is only kept free.
## With "follow" the screen positions are those of the view at the left end, and the lawn is wider than `area`.
static func plan(map_rows: Array, chapter: int, level: int, map: int, area: Rect2) -> Dictionary:
	return StageLayout.new()._plan(map_rows, chapter, level, map, area)


## The middle of a cell, on screen.
static func point(plan: Dictionary, cell: Vector2, height: float = TILE_TOP) -> Vector2:
	var size: float = plan["cell"]
	return plan["origin"] + Vector2(cell.x, cell.y * TILT - height * LIFT) * size


## A flag stands on the boards, which are higher than the lawn. What has its foot on the lawn below this row (in
## cells) is drawn in front of a flag at `cell`.
static func flag_line(cell: Vector2) -> float:
	return cell.y - TILE_TOP * LIFT / TILT


## "foot" and "box" of a picture in its own pixels (PICTURE_CELL to a cell), also for a planned one. {} = unknown.
static func size_of(name: String) -> Dictionary:
	var info := Sprites.info(name)
	if info.is_empty():
		return PLANNED.get(name, {})
	return {"foot": info["foot"], "box": info["box"]}


## The picture of the villager who speaks on a level: the CAST key in dialogue.gd.
static func villager_name(level: int) -> String:
	return Dialogue.LEVELS[level]["who"]


func _plan(map_rows: Array, chapter: int, level: int, map: int, area: Rect2) -> Dictionary:
	var seed_value := chapter * 10000 + level * 10 + map
	_rng.seed = seed_value
	_read(map_rows)
	var w := _box.size.x
	var h := _box.size.y
	_cell = minf(BIGGEST_CELL, minf(area.size.x / (w + 0.9), area.size.y / ((h + 0.45) * TILT + 1.3)))
	var follow := _cell < SMALLEST_CELL
	_field = area
	if follow:
		_cell = FOLLOW_CELL
		_field.size.x = maxf(area.size.x, (w + 0.9) * _cell)
	_number = Levels.number(level)
	_numbers = _number in NUMBERED
	_place_building("ch%02d" % (chapter + 1))
	_place_villager(villager_name(level))
	_place_pond(true)
	_place_houses()
	if not _pond.has_area():
		_place_pond(false)
	_place_lamps()
	_place_benches()
	_place_trees()
	_place_fences()
	_fill_gaps()
	return {
		"cell": _cell, "origin": _origin, "follow": follow, "box": _box, "path": _path,
		"props": _props(), "villager": _in_cells(_first("villager").foot), "roads": _roads,
		"numbers": _numbers, "fog": _fog(_number), "coast": _coast(), "pond": _pond,
		"note": _note,
		"seed": seed_value,
	}


func _read(map_rows: Array) -> void:
	for y in map_rows.size():
		var row: String = map_rows[y]
		for x in row.length():
			var letter := row[x]
			var cell := Vector2i(x, y)
			if letter == "#":
				continue
			_box = _box.merge(Rect2i(cell, Vector2i.ONE)) if _box.has_area() else Rect2i(cell, Vector2i.ONE)
			if letter == "I":
				_signs.append(cell)
				continue
			_path.append(cell)
			if letter == "G":
				_goals.append(cell)
			elif letter in "SR":
				_starts.append(cell)


func _fog(number: int) -> Array[Vector2i]:
	if number in FOG_ON_GOALS:
		return _goals
	var cells: Array[Vector2i] = []
	if number in FOG_ON_PATH:
		cells = _path.filter(func(cell: Vector2i) -> bool: return cell not in _starts and cell not in _goals)
	return cells


func _props() -> Array:
	var props: Array = []
	for thing in _things:
		if thing.kind != "villager":
			props.append({"sprite": thing.name, "at": _in_cells(thing.foot), "size": thing.size})
	props.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["at"].y < b["at"].y or (a["at"].y == b["at"].y and a["at"].x < b["at"].x))
	return props


func _in_cells(foot: Vector2) -> Vector2:
	return (foot - _origin) / Vector2(_cell, _cell * TILT)


func _on_screen(cell: Vector2) -> Vector2:
	return _origin + cell * Vector2(_cell, _cell * TILT)


func _first(kind: String) -> Thing:
	for thing in _things:
		if thing.kind == kind:
			return thing
	return null


# --- The path and what stays free around it ------------------------------------


## Puts the path on the lawn. `side` = share of the free width that is left of it.
func _put_path(side: float) -> void:
	var free := _field.size - Vector2(_box.size) * Vector2(_cell, _cell * TILT)
	# More room behind than in front: pictures stand up from their feet.
	var most := free.y - 0.22 * _cell
	var behind := clampf(free.y * 0.62, minf(1.9 * _cell, most), most)
	var corner := _field.position + Vector2(free.x * side, behind)
	_origin = corner + (Vector2(0.5, 0.5) - Vector2(_box.position)) * Vector2(_cell, _cell * TILT)
	_spots.clear()
	_keep.clear()
	_columns.clear()
	_flags.clear()
	for goal in _goals:
		for way: Vector2 in [Vector2.ZERO, FLAG_ASIDE]:
			_flags.append(_on_screen(Vector2(goal.x + way.x, flag_line(Vector2(goal) + way))))
	var last := Vector2i(-9, -9)
	for cell in _path:
		var middle := _on_screen(cell)
		var top := middle.y - (0.5 * TILT + TILE_TOP * LIFT) * _cell - 1.0
		var bottom := middle.y + 0.43 * _cell  # the front edge of the board
		if cell == last + Vector2i.RIGHT:
			_keep[-1].size.x += _cell
		else:
			_keep.append(Rect2(middle.x - 0.52 * _cell, top, 1.04 * _cell, bottom - top))
		last = cell
		var column: Vector2 = _columns.get(cell.x, Vector2(top, bottom))
		_columns[cell.x] = Vector2(minf(column.x, top), maxf(column.y, bottom))
	for cell in _signs:
		var middle := _on_screen(cell)
		_keep.append(Rect2(middle.x - 0.5 * _cell, middle.y - _cell, _cell, 1.43 * _cell))
	if _numbers:
		var edge := _on_screen(Vector2(_box.position)) - Vector2(0.5, 0.5 * TILT + TILE_TOP * LIFT) * _cell
		_keep.append(Rect2(edge - Vector2(0, NUMBERS_ROOM), Vector2(_box.size.x * _cell, NUMBERS_ROOM)))
		_keep.append(Rect2(edge - Vector2(NUMBERS_ROOM, 0), Vector2(NUMBERS_ROOM, _box.size.y * _cell * TILT)))
	if _number in BASKETS and not _goals.is_empty():
		_keep.append(_picture("basket", _on_screen(Vector2(_goals[0]) + BASKET), 1.0))
	_note = Rect2()
	if _number == NOTED and not _goals.is_empty():
		var goal := _on_screen(_goals[0]) - Vector2(0, TILE_TOP * LIFT * _cell)
		var room := Rect2(goal + NOTE_ROOM.position * _cell, NOTE_ROOM.size * _cell + Vector2(NOTE_WIDTH, 0))
		if _field.encloses(room):
			_note = room
			_keep.append(room)


## 1 = behind the path, -1 = in front of it, 0 = beside or between its cells.
func _side(foot: Vector2) -> int:
	var column := roundi((foot.x - _origin.x) / _cell)
	if not _columns.has(column):
		return 0
	var path: Vector2 = _columns[column]
	return 1 if foot.y < path.x else (-1 if foot.y > path.y else 0)


# --- Placing -------------------------------------------------------------------


func _picture(name: String, foot: Vector2, size: float) -> Rect2:
	if not _pictures.has(name):
		var info := size_of(name)
		var picture: Rect2 = info["box"]
		_pictures[name] = Rect2((picture.position - info["foot"]) / PICTURE_CELL, picture.size / PICTURE_CELL)
	var box: Rect2 = _pictures[name]
	return Rect2(foot + box.position * _cell * size, box.size * _cell * size)


func _thing(kind: String, name: String, foot: Vector2, size: float) -> Thing:
	var thing := Thing.new()
	thing.name = name
	thing.kind = kind
	thing.foot = foot
	thing.size = size
	thing.box = _picture(name, foot, size)
	var width := thing.box.size.x * 0.9
	var back := 0.1
	if kind == "building" or kind == "house":
		back = 0.35
	elif kind == "tree":
		width = 0.36 * _cell * size
	var top := foot.y - back * _cell * size
	var middle := foot.x if kind == "tree" else thing.box.get_center().x
	thing.base = Rect2(middle - width / 2.0, top, width, thing.box.end.y - top)
	return thing


## On the lawn and off the path.
func _is_free(box: Rect2, foot: Vector2) -> bool:
	if box.position.x < _field.position.x or box.end.x > _field.end.x or box.end.y > _field.end.y - 14.0 \
			or box.position.y < _field.position.y - ROOF_OVER or foot.y < _field.position.y + 30.0:
		return false
	# The lawn has round corners.
	var in_x := minf(foot.x - _field.position.x, _field.end.x - foot.x)
	var in_y := minf(foot.y - _field.position.y, _field.end.y - foot.y)
	if in_x + in_y < 76.0 or in_x < 16.0:
		return false
	for keep in _keep:
		if keep.intersects(box):
			return false
	return true


## Places all over the lawn where the picture can stand if nothing else is there, a little off a grid.
func _spots_for(name: String, size: float) -> PackedVector2Array:
	var key := _spots_key(name, size)
	if _spots.has(key):
		return _spots[key]
	var spots := PackedVector2Array()
	var step := Vector2(0.4, 0.32) * _cell
	var box := _picture(name, Vector2.ZERO, size)
	var room := _standing_room(box)
	var y := room.position.y
	while y <= room.end.y:
		var x := room.position.x
		while x <= room.end.x:
			var foot := Vector2(x + _rng.randf() * step.x, y + _rng.randf() * step.y).min(room.end)
			if _is_free(Rect2(foot + box.position, box.size), foot):
				spots.append(foot)
			x += step.x
		y += step.y
	if spots.size() < 12:
		_add_tight_spots(spots, box)
	_spots[key] = spots
	return spots


## On a crowded map: places right behind the path, where the grid finds none.
func _add_tight_spots(spots: PackedVector2Array, box: Rect2) -> void:
	for keep in _keep:
		var x := maxf(keep.position.x, _field.position.x) - box.position.x
		var last := minf(keep.end.x, _field.end.x) - box.end.x
		while x <= last:
			var foot := Vector2(x, keep.position.y - box.end.y - 0.5)
			if _is_free(Rect2(foot + box.position, box.size), foot):
				spots.append(foot)
			x += 0.3 * _cell


## Up to `count` places for the picture, picked at random. A roomy lawn does not need the whole list.
func _some_spots(name: String, size: float, count: int) -> PackedVector2Array:
	var some := PackedVector2Array()
	if not _spots.has(_spots_key(name, size)):
		var box := _picture(name, Vector2.ZERO, size)
		var room := _standing_room(box)
		for i in count * 2:
			var foot := room.position + room.size * Vector2(_rng.randf(), _rng.randf())
			if _is_free(Rect2(foot + box.position, box.size), foot):
				some.append(foot)
				if some.size() == count:
					return some
		if some.size() * 2 >= count:
			return some
		some.clear()
	var spots := _spots_for(name, size)
	if spots.size() <= count:
		return spots
	for i in count:
		some.append(spots[_rng.randi_range(0, spots.size() - 1)])
	return some


func _spots_key(name: String, size: float) -> String:
	return "%s %.1f" % [name, size]


## Where the foot can be so that the picture (`box` around a foot at zero) stays on the lawn.
func _standing_room(box: Rect2) -> Rect2:
	var from := _field.position + Vector2(-box.position.x, maxf(30.0, -box.position.y - ROOF_OVER))
	var to := _field.end - Vector2(box.end.x, box.end.y + 14.0)
	return Rect2(from, to - from)


## Distance on the ground, in cells.
func _far(a: Vector2, b: Vector2) -> float:
	return Vector2(a.x - b.x, (a.y - b.y) / TILT).length() / _cell


## Distance from a place to the nearest thing, in cells.
func _gap(foot: Vector2) -> float:
	var nearest := _nearest(foot, _middles)
	if _pond.has_area():
		nearest = minf(nearest, _far(foot, _pond.get_center()) - 0.6)
	return nearest


func _nearest(foot: Vector2, places: PackedVector2Array) -> float:
	var nearest := INF
	for place in places:
		var x := place.x - foot.x
		var y := (place.y - foot.y) / TILT
		nearest = minf(nearest, x * x + y * y)
	return sqrt(nearest) / _cell


## Distance from a place to the path, in cells of the screen.
func _off_path(foot: Vector2) -> float:
	var nearest := INF
	for keep in _keep:
		nearest = minf(nearest, foot.distance_to(foot.clamp(keep.position, keep.end)))
	return nearest / _cell


## Whether a flag, where it stands or where it goes when a robot comes, and the picture overlap. With a `foot`
## only if the picture is in front.
func _meets_flag(box: Rect2, foot: Vector2 = Vector2.INF) -> bool:
	return Array(_flags).any(func(flag: Vector2) -> bool: return foot.y > flag.y and _picture("flag", flag, 1.0).intersects(box))


func _is_near_path(foot: Vector2) -> bool:
	return _path.any(func(cell: Vector2i) -> bool: return _far(foot, _on_screen(cell)) <= VILLAGER_NEAR)


## Whether the thing gets along with the pond, the roads, the flags and everything placed so far.
func _fits(thing: Thing) -> bool:
	if thing.kind != "villager" and _meets_flag(thing.box, thing.foot):
		return false
	if _pond.has_area() and _pond.grow(0.08 * _cell).intersects(thing.box):
		return false
	var hidden := 0.0
	var ground := thing.base.grow(0.06 * _cell)
	for other in _things:
		if not other.box.intersects(thing.box):
			continue
		if other.base.intersects(ground):
			return false
		var front := thing if thing.foot.y > other.foot.y else other
		var back := other if front == thing else thing
		var share := back.box.intersection(front.box).get_area() / back.box.get_area()
		# Doors and windows stay in view.
		if back.kind == "house" and front.box.intersects(back.base):
			return false
		if back == thing:
			hidden += share
			if hidden > HIDE[thing.kind]:
				return false
		elif back.hidden + share > HIDE[back.kind]:
			return false
	ground = thing.base.grow(12.0)
	for dot in _road_dots:
		if ground.has_point(dot):
			return false
	return true


func _add(thing: Thing) -> void:
	for other in _things:
		if other.box.intersects(thing.box):
			var back := other if thing.foot.y > other.foot.y else thing
			back.hidden += other.box.intersection(thing.box).get_area() / back.box.get_area()
	_things.append(thing)
	var middle := Vector2(thing.base.get_center().x, thing.foot.y)
	_middles.append(middle)
	if thing.kind in ["building", "house", "villager"]:
		_big_middles.append(middle)


## The best place for the picture by `score` (Callable: foot -> float, below 0 = no), at the biggest size that
## finds one. Places it and returns it, or null.
func _place(kind: String, name: String, score: Callable, count: int, sizes: Array[float] = SIZES) -> Thing:
	for size in sizes:
		var best: Thing = null
		var most := 0.0
		for foot in _some_spots(name, size, count):
			var value: float = score.call(foot)
			if value <= most:
				continue
			var thing := _thing(kind, name, foot, size)
			if _fits(thing):
				best = thing
				most = value
		if best != null:
			_add(best)
			return best
	return null


## The chapter's building goes behind the left of the path, as big as possible. On maps with room at the sides
## the path moves over for it.
func _place_building(name: String) -> void:
	var sides: Array[float] = [0.5]
	if _field.size.x - _box.size.x * _cell > 1.6 * _cell:
		sides = [0.5, 0.6, 0.7, 0.4]
		if _number == NOTED:
			sides.erase(0.7)  # it leaves no room for the note
	var best: Thing = null
	var best_side := 0.5
	var most := -INF
	for side in sides:
		_put_path(side)
		for size in SIZES:
			if 3.0 * size - absf(side - 0.5) <= most:
				break
			for foot in _spots_for(name, size):
				var box := _picture(name, foot, size)
				var value := 3.0 * size - absf(side - 0.5) - _building_cost(box, foot)
				if value > most:
					most = value
					best = _thing("building", name, foot, size)
					best_side = side
	_put_path(best_side)
	if best != null:
		_add(best)


func _building_cost(box: Rect2, foot: Vector2) -> float:
	var cost := 0.3 * absf(box.get_center().x - _field.position.x - 0.27 * _field.size.x) / _cell
	match _side(foot):
		1:
			# Close to the path, with a strip of grass between.
			var column: Vector2 = _columns[roundi((foot.x - _origin.x) / _cell)]
			cost += 0.4 * minf(1.5, absf((column.x - box.end.y) / _cell - 0.35))
		-1:
			cost += 2.0
		_:
			cost += 0.2 * absf(foot.y - _field.get_center().y) / _cell
	if _meets_flag(box, foot):
		cost += 3.0
	return cost + 0.7 * _toys_before(box)


## How many robots and flags stand in front of a picture at the start. Better none.
func _toys_before(box: Rect2) -> int:
	var count := 0
	for cell: Vector2i in _goals + _starts:
		var toy := _on_screen(cell) + Vector2(-0.45, -1.15) * _cell
		count += int(box.intersects(Rect2(toy, Vector2(0.9, 1.0) * _cell)))
	return count


## The villager waits beside the goal, a step behind it, always at full size.
func _place_villager(name: String) -> void:
	var goal := _goals[0] if not _goals.is_empty() else _path[-1]
	var best: Thing = null
	var most := -INF
	var near: Array[Vector2] = []
	for y in range(-14, 13):
		for x in range(-14, 15):
			near.append(_on_screen(Vector2(goal) + Vector2(x, y) * 0.2))
	for spots: Array in [near, Array(_spots_for(name, 1.0))]:
		for foot: Vector2 in spots:
			var box := _picture(name, foot, 1.0)
			var value := -minf(_far(foot, _on_screen(Vector2(goal) + Vector2(-1.0, -1.0))),
					_far(foot, _on_screen(Vector2(goal) + Vector2(1.0, -1.0))) + 0.2)
			if _side(foot) < 0:
				value -= 0.6
			if value <= most or not _is_free(box, foot):
				continue
			value -= 1.5 * _toys_before(box.grow(-0.12 * _cell))
			if value > most and _meets_flag(box):
				value -= 5.0  # more than any way to the goal around here
			if value > most and not _is_near_path(foot):
				value -= 10.0  # better on the other side of the path than far behind a building
			if value <= most:
				continue
			var thing := _thing("villager", name, foot, 1.0)
			if _fits(thing):
				best = thing
				most = value
		if best != null:
			_add(best)
			return
	# No free place (no map of the game): behind the goal, so that somebody is there.
	_add(_thing("villager", name, _on_screen(Vector2(goal) + Vector2.UP), 1.0))


## In front of the path if there is room, else anywhere.
func _place_pond(in_front: bool) -> void:
	for size: float in [1.0, 0.85, 0.7]:
		var pond := Vector2(2.0, 0.75) * _cell * size
		var best := Rect2()
		var most := -INF
		for i in 90:
			var middle := Vector2(_rng.randf_range(_field.position.x + 0.5 * pond.x + 24.0, _field.end.x - 0.5 * pond.x - 24.0),
					_rng.randf_range(_field.position.y + 0.5 * pond.y + 40.0, _field.end.y - 0.5 * pond.y - 20.0))
			if in_front and _side(middle) >= 0:
				continue
			var spot := Rect2(middle - pond / 2.0, pond)
			var shore := spot.grow(0.22 * _cell)
			var value := _rng.randf() - 0.12 * absf(middle.x - _field.position.x - 0.7 * _field.size.x) / _cell
			if value <= most or _keep.any(shore.intersects) \
					or _things.any(func(thing: Thing) -> bool: return thing.box.intersects(shore)) \
					or Array(_road_dots).any(shore.has_point):
				continue
			best = spot
			most = value
		if best.has_area():
			for duck: Array in [[Vector2(-0.16, 0.0), 1.0], [Vector2(0.14, 0.16), 0.78]]:
				_add(_thing("small", "duck", best.get_center() + duck[0] * pond, duck[1]))
			_pond = best
			return


## Most houses stand behind the path or beside it. The lawn in front gets some only when it is large.
func _place_houses() -> void:
	var room := (_field.get_area() / _cell / _cell - _path.size() * TILT) / 10.0
	var front := (_field.end.y - _on_screen(_box.end).y) * _field.size.x / _cell / _cell
	var names: Array[String] = []
	for in_front: bool in [true, false]:
		var count := mini(int(front / 28.0), 4) if in_front else clampi(roundi(room), 2, 12)
		var misses := 0
		for i in count:
			if names.is_empty():
				names = HOUSES.duplicate()
				_shuffle(names)
			var name: String = names.pop_back()
			var score := func(foot: Vector2) -> float:
				var side := _side(foot)
				var gap := _nearest(foot, _big_middles)
				if gap < 1.6 or (side < 0) != in_front:
					return -1.0
				var value := 1.0 + minf(gap, 3.0) + 0.6 * side + 0.8 * _rng.randf()
				if _has_near(name, foot, 3.6):
					value -= 1.2
				return value - 0.5 * _toys_before(_picture(name, foot, 0.8))
			var house := _place("house", name, score, 40, SIZES if _big_middles.size() < 4 else SIZES.slice(0, 3))
			if house == null:
				misses += 1
				if misses == 3:
					break
			_add_road(house)
	_add_road(_first("building"))


func _has_near(name: String, foot: Vector2, far: float) -> bool:
	return _things.any(func(thing: Thing) -> bool: return thing.name == name and _far(thing.foot, foot) < far)


## Array.shuffle() does not use the seed.
func _shuffle(names: Array) -> void:
	for i in range(names.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var name: Variant = names[i]
		names[i] = names[j]
		names[j] = name


## A dirt road from the door down to the nearest free edge of the path.
func _add_road(house: Thing) -> void:
	if house == null or not DOORS.has(house.name):
		return
	var door: Vector2 = house.foot + DOORS[house.name] * _cell * house.size
	var ends: Array = []  # [length, end, the direction the road arrives in]
	for cell in _path:
		var middle := _on_screen(cell)
		if cell + Vector2i.UP not in _path and cell + Vector2i.UP not in _signs:
			var aside := _rng.randf_range(0.28, 0.34) if _numbers else _rng.randf_range(0.0, 0.25)
			var end := middle + Vector2(aside * signf(door.x - middle.x), -0.42) * _cell
			if end.y - door.y > 0.2 * _cell:
				ends.append([_far(door, end) + 0.3 * absf(end.x - door.x) / _cell, end, Vector2.DOWN])
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
			var end := middle + Vector2(0.48 * side.x, 0.0) * _cell
			if cell + side not in _path and (end.x - door.x) * side.x < -0.5 * _cell and end.y > door.y + 0.3 * _cell:
				ends.append([_far(door, end) + 0.6, end, Vector2(-side)])
	ends.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for end: Array in ends.slice(0, 5):
		if end[0] > 5.5:
			return
		var road := _curve(door, end[1], end[2])
		if _is_road_free(road, house):
			_roads.append(road)
			for i in range(0, road.size(), 3):
				_road_dots.append(road[i])
			return


func _curve(from: Vector2, to: Vector2, arrive: Vector2) -> PackedVector2Array:
	var bend := from.distance_to(to) * 0.45
	var road := PackedVector2Array()
	var steps := maxi(4, roundi(from.distance_to(to) / 7.0))
	for i in steps + 1:
		road.append(from.bezier_interpolate(from + Vector2.DOWN * bend, to - arrive * bend, to, float(i) / steps))
	return road


func _is_road_free(road: PackedVector2Array, house: Thing) -> bool:
	var end := road[road.size() - 1]
	for i in range(0, road.size(), 2):
		var dot := road[i]
		if _pond.has_area() and _pond.grow(12.0).has_point(dot):
			return false
		for thing in _things:
			if thing != house and thing.base.grow(8.0).has_point(dot):
				return false
		if dot.distance_to(end) > 0.3 * _cell:
			for keep in _keep:
				if keep.has_point(dot):
					return false
	return true


## Lamps stand along the back edge of the path.
func _place_lamps() -> void:
	var count := clampi(roundi(_box.size.x / 5.0), 1, 5)
	var spots := PackedVector2Array()
	for cell in _path:
		if cell + Vector2i.UP not in _path:
			for x: float in [-0.5, 0.5]:
				var room := 0.62 * _cell + (NUMBERS_ROOM if _numbers else 0.0)
				spots.append(_on_screen(cell) + Vector2(x * _cell, -room - _rng.randf() * 0.15 * _cell))
	for i in count:
		var best: Thing = null
		var most := 0.0
		for foot in spots:
			var lamps := 99.0
			for thing in _things:
				if thing.name == "lamp":
					lamps = minf(lamps, _far(thing.foot, foot))
			var value := minf(lamps, 6.0) + _rng.randf()
			if lamps < 3.0 or value <= most or not _is_free(_picture("lamp", foot, 1.0), foot):
				continue
			var lamp := _thing("small", "lamp", foot, 1.0)
			if _fits(lamp):
				best = lamp
				most = value
		if best == null:
			return
		_add(best)


## Benches face the path from the front lawn.
func _place_benches() -> void:
	var score := func(foot: Vector2) -> float:
		var gap := _gap(foot)
		return 4.0 + minf(gap, 1.5) - 0.5 * _side(foot) - _off_path(foot) + 0.5 * _rng.randf() if gap > 0.9 else -1.0
	var most: Array[float] = [1.0]
	for i in 2 if _field.get_area() / _cell / _cell > 110.0 else 1:
		_place("small", "bench", score, 50, most)


## Big trees: at the sides and the back of the lawn, often with a small one next to them.
func _place_trees() -> void:
	var room := (_field.get_area() / _cell / _cell - _path.size() * TILT) / 4.5
	var score := func(foot: Vector2) -> float:
		var gap := _gap(foot)
		var edge := minf(foot.x - _field.position.x, _field.end.x - foot.x) / _cell
		var side := _side(foot)
		if gap < (1.5 if side < 0 and edge > 1.2 else 0.7):
			return -1.0
		var value := 0.6 * minf(gap, 2.2) + 0.6 * _rng.randf()
		if edge < 1.0:
			value += 0.6
		if foot.y < _field.position.y + 1.2 * _cell:
			value += 0.7
		return value
	for i in clampi(roundi(room), 4, 22):
		var tree := _place("tree", BIG_TREES[_rng.randi_range(0, 3)], score, 32)
		if tree == null:
			break
		if _rng.randf() < 0.45:
			_add_companion(tree)


func _add_companion(tree: Thing) -> void:
	var name := "tree_4" if tree.name == "tree_3" else "tree_2"
	for side: float in ([-1.0, 1.0] if _rng.randf() < 0.5 else [1.0, -1.0]):
		var foot := tree.foot + Vector2(side * _rng.randf_range(0.45, 0.6), _rng.randf_range(0.12, 0.3)) * _cell * tree.size
		var small := _thing("tree", name, foot, tree.size)
		if _is_free(small.box, foot) and _fits(small):
			_add(small)
			return


## A piece of fence, two or three long, where the lawn is still empty.
func _place_fences() -> void:
	var one: Array[float] = [1.0]
	var score := func(foot: Vector2) -> float:
		var gap := _gap(foot)
		if gap < 1.1 or _toys_before(_picture("fence", foot, 1.0)) > 0:
			return -1.0
		return minf(gap, 2.0) + _rng.randf()
	for i in 2 if _field.get_area() / _cell / _cell > 110.0 else 1:
		var fence := _place("small", "fence", score, 40, one)
		if fence == null:
			return
		for side: float in [1.0, -1.0]:
			var foot := fence.foot + Vector2(side * 1.04 * _cell, 0.0)
			var next := _thing("small", "fence", foot, 1.0)
			next.base = next.base.grow_individual(-0.1 * _cell, 0.0, -0.1 * _cell, 0.0)
			if _is_free(next.box, foot) and _toys_before(next.box) == 0 and _fits(next):
				_add(next)


## Small trees where there is still nothing.
func _fill_gaps() -> void:
	var score := func(foot: Vector2) -> float:
		var gap := _gap(foot)
		return minf(gap, 3.0) + 0.3 * _rng.randf() if gap > 1.25 else -1.0
	var sizes: Array[float] = [1.0, 0.8]
	for i in 8:
		if _place("tree", SMALL_TREES[i % 2], score, 32, sizes) == null:
			return


# --- The lawn --------------------------------------------------------------------


## A closed line around the lawn, clockwise from the top left: a point every 100 px, up to 10 px off the edge.
func _coast() -> PackedVector2Array:
	const ROUND := 46.0
	var points := PackedVector2Array()
	var corners: Array[Vector2] = [_field.position, Vector2(_field.end.x, _field.position.y), _field.end,
			Vector2(_field.position.x, _field.end.y)]
	for i in 4:
		var from := corners[i]
		var to := corners[(i + 1) % 4]
		var along := from.direction_to(to)
		var length := from.distance_to(to) - 2.0 * ROUND
		var steps := roundi(length / 100.0)
		for k in steps + 1:
			points.append(from + along * (ROUND + length * k / steps))
		points.append(to + (along.rotated(PI / 2.0) - along) * ROUND * 0.3)
	for i in points.size():
		points[i] += Vector2(_rng.randf_range(-7.0, 7.0), _rng.randf_range(-7.0, 7.0))
	return points
