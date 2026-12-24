class_name Stage
extends Control
## One village on the screen: the lawn, the houses, the boards with the things to pick up, the villager and the
## robots. Set `area`, then show_map(). Shows what a GridWorld says and changes nothing in it.
##
## Everything stands where StageLayout.plan() puts it, in pixels of this control. On a map too wide for the
## area the whole village moves under the view, so nobody else has to know.

## A click on the villager.
signal villager_pressed

## By index, as CodeInterpreter.ROBOT_NAMES.
const ROBOT_COLORS: Array[Color] = [Color("#E07B2E"), Color("#3A6FC4"), Color("#1E6B4F"), Color("#8E3B6E")]
const TRAIL_SHADES: Array[float] = [0.38, 0.58, 0.8]  # the oldest first
const FLIGHT_SECONDS := 0.5
const SIDE := 16.0  # the edge of the lawn is that far outside the area at most
const FADE := 48.0  # where a village goes on beyond the view, it fades into the paper
const SHADOW_FADE := 22.0  # and so do shadows that fall beside the lawn on the right
const HEADROOM := 120.0  # above the area, for roofs and for whoever jumps in front of them
const SMALLEST_AREA := Vector2(200, 200)  # in less there is no village to see
const ASIDE := Vector2(0.42, -0.33)  # in cells: where the flag makes way for a robot, at the back of the board

## The part of this control for the village. Roofs and treetops stand up to StageLayout.ROOF_OVER above it.
var area := Rect2(0, 0, 905, 560):
	set(value):
		if area != value:
			area = value
			_lay_out_soon()
## The color of a lone robot. Several robots wear the colors of their names.
var skin: Color = RobotView.COLOR:
	set(value):
		skin = value
		_dress_robots()
## "여기가 목표예요" beside the flag of level 1.
var goal_note: bool = false:
	set(value):
		goal_note = value
		_map_things.show_note()
var villager := VillagerView.new()
var villager_pressable: bool = true
var plan: Dictionary  # the StageLayout plan on show, empty before show_map()

var _rows: Array
var _level: int
var _map: int
var _robots: Array[RobotView] = []  # those of earlier maps stay, out of sight
var _robot_count: int
var _items: Dictionary = {}  # Vector2i -> BoardParts.Toy, what lies on the boards
var _trail: Array[Dictionary] = []  # {"from", "to", "came"}, the oldest first
var _entered: Dictionary = {}  # Vector2i -> the direction in which a robot came to this cell
var _waiting: bool = false  # for the layout at the end of this frame
var _shift: float  # of the view over a wide village, 0 at the left end

var _lawn := Lawn.new()
var _frame := Control.new()  # nothing is drawn beyond it
var _village := Node2D.new()
var _ground := Sprite2D.new()
var _boards := BoardParts.Boards.new()
var _ring := BoardParts.Ring.new()
var _tracks := BoardParts.Tracks.new()
var _things := Node2D.new()  # all that stands up; what is lower on the screen covers what is higher
var _props: Array[BoardParts.Toy] = []
var _flags: Array[BoardParts.Toy] = []  # those of _props on the goals
var _map_things := MapThings.new(self)
var _names := Node2D.new()  # of the robots, over the arrow of a robot in front
var _flying := Node2D.new()
var _fades: Array[TextureRect] = []  # left and right


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_lawn)
	add_child(_frame)
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_village)
	_ground.texture = _lawn.get_texture()
	_ground.centered = false
	_ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_ground.material = CanvasItemMaterial.new()
	_ground.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_things.y_sort_enabled = true
	for layer: Node2D in [_ground, _boards, _ring, _tracks, _map_things.note, _things, _names, _flying]:
		_village.add_child(layer)
	_things.add_child(villager)
	for left: bool in [true, false]:
		var fade := TextureRect.new()
		fade.texture = _fade_to_paper(left)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_frame.add_child(fade)
		_fades.append(fade)


## Opens a map as `world` has it now: `level` is the index in Levels.ALL, `map` 0 for the first one.
func show_map(world: GridWorld, level: int, map: int) -> void:
	_rows = Levels.maps(Levels.ALL[level])[map]
	_level = level
	_map = map
	for toy: BoardParts.Toy in _items.values():
		toy.free()
	_items.clear()
	_robot_count = world.robot_count()
	while _robots.size() < _robot_count:
		_robots.append(RobotView.new())
		_things.add_child(_robots[-1])
		_robots[-1].put_name_on(_names)
	_ring.goals = world.goals.duplicate()
	villager.setup(StageLayout.villager_name(level))
	_map_things.show_level(world, level)
	_lay_out()
	_dress_robots()
	reset(world)


## Everything as `world` has it at the start: the things, the robots, no tracks. The lawn stays.
func reset(world: GridWorld) -> void:
	sync(world)


## After a fast run: at once what `world` says. A fast run leaves no tracks.
func sync(world: GridWorld) -> void:
	clear_trail()
	for toy in _flying.get_children():
		toy.free()
	for cell: Vector2i in _items.keys():
		if world.apples.get(cell) != _items[cell].picture:
			_items[cell].free()
			_items.erase(cell)
	for cell: Vector2i in world.apples:
		if not _items.has(cell):
			_items[cell] = BoardParts.Toy.new(world.apples[cell], cell, StageLayout.TILE_TOP)
			_add_toy(_items[cell])
	for i in _robots.size():
		var here := i < _robot_count
		_robots[i].visible = here
		_robots[i].place(world.robots[i] if here else Vector2i.ZERO, world.dirs[i] if here else 0)
	_make_way()
	_follow()


## The thing on this cell jumps up and goes to the robot.
func collect(cell: Vector2i) -> void:
	var toy: BoardParts.Toy = _items.get(cell)
	if toy == null:
		return
	_items.erase(cell)
	if not is_inside_tree():
		toy.free()
		return
	toy.reparent(_flying)
	var taker := _nearest_robot(cell)
	var fly := func(t: float) -> void:
		var from := StageLayout.point(plan, cell)
		var to := taker.position + Vector2(0, -0.45) * taker.cell_size
		var near := smoothstep(0.4, 1.0, t)
		toy.position = from.lerp(to, near) + Vector2(0, -0.75 * sin(PI * minf(t * 1.25, 1.0))) * taker.cell_size
		toy.scale = Vector2.ONE * (1.0 + 0.15 * sin(PI * minf(t * 2.5, 1.0))) * (1.0 - 0.7 * near)
		toy.modulate.a = 1.0 - smoothstep(0.85, 1.0, t)
	var tween := toy.create_tween()
	tween.tween_method(fly, 0.0, 1.0, FLIGHT_SECONDS)
	tween.tween_callback(toy.queue_free)


## Wheel tracks from cell to cell. Call it when the robot sets off: they come out from under it.
func trail(from: Vector2i, to: Vector2i) -> void:
	_trail.append({"from": from, "to": to, "came": _entered.get(from, Vector2i.ZERO)})
	_entered[to] = to - from
	if _trail.size() > TRAIL_SHADES.size():
		_trail.pop_front()
	_show_trail()


func clear_trail() -> void:
	_trail.clear()
	_entered.clear()
	_show_trail()


## [{"from": Vector2i, "to": Vector2i, "alpha": float}], the oldest first.
func trails() -> Array:
	var out: Array = []
	for i in _trail.size():
		out.append({"from": _trail[i]["from"], "to": _trail[i]["to"], "alpha": TRAIL_SHADES[TRAIL_SHADES.size() - _trail.size() + i]})
	return out


func robot(i: int) -> RobotView:
	return _robots[i]


# --- Mouse ----------------------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _is_villager_at(event.position):
		villager_pressed.emit()
		accept_event()


func _get_cursor_shape(at_position: Vector2) -> int:
	return CURSOR_POINTING_HAND if _is_villager_at(at_position) else CURSOR_ARROW


func _is_villager_at(place: Vector2) -> bool:
	if not villager_pressable or plan.is_empty() or not _frame.visible or Sprites.info(villager.who).is_empty():
		return false
	var picture := Sprites.info(villager.who)
	var scale_: float = villager.cell_size / picture["cell"]
	var foot := get_global_transform().affine_inverse() * villager.get_global_transform().origin
	return Rect2(foot + (picture["box"].position - picture["foot"]) * scale_, picture["box"].size * scale_).has_point(place)


# --- Layout ---------------------------------------------------------------------


func _draw() -> void:
	draw_rect(area, Paper.PAPER)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		get_viewport().size_changed.connect(_lay_out_soon)
		_lay_out_soon()
	elif what == NOTIFICATION_EXIT_TREE:
		get_viewport().size_changed.disconnect(_lay_out_soon)


## Once, however often the area and the window change until then, and not at all if show_map() comes first.
func _lay_out_soon() -> void:
	if not plan.is_empty() and not _waiting:
		_waiting = true
		_lay_out_if_waiting.call_deferred()


func _lay_out_if_waiting() -> void:
	if _waiting:
		_lay_out()


## Puts everything where it belongs in `area`. What was picked and where the robots are stays as it is.
func _lay_out() -> void:
	_waiting = false
	# Too small, everything still has a place, but it is out of sight and the lawn is not painted.
	_frame.visible = area.size.x >= SMALLEST_AREA.x and area.size.y >= SMALLEST_AREA.y
	plan = StageLayout.plan(_rows, Levels.chapter_of(_level), _level, _map, Rect2(area.position, area.size.max(SMALLEST_AREA)))
	var pixels := 1.0
	if is_inside_tree():
		pixels = maxf(get_viewport().get_final_transform().get_scale().x, 0.5)  # 0 in a minimized window
	if _frame.visible:
		_lawn.paint(plan, area, pixels)
	_ground.position = _lawn.rect.position
	_ground.scale = Vector2.ONE / pixels
	_boards.plan = plan
	_ring.plan = plan
	_tracks.plan = plan
	for layer: Node2D in [_boards, _ring, _tracks]:
		layer.queue_redraw()
	_place_props()
	_map_things.lay_out()
	for toy: BoardParts.Toy in _items.values():
		toy.stand(plan)
	for toy: BoardParts.Toy in _flying.get_children():
		toy.fit(plan)
	villager.cell_size = plan["cell"]
	villager.position = StageLayout.point(plan, plan["villager"], 0.0)
	villager.refresh()
	for one in _robots:
		one.to_screen = func(at: Vector2) -> Vector2: return StageLayout.point(plan, at)
		one.cell_size = plan["cell"]
		one.refresh()
	var fade := FADE if plan["follow"] else SHADOW_FADE
	_frame.position = area.position - Vector2(SIDE, HEADROOM)
	_frame.size = area.end + Vector2(SIDE + (0.0 if plan["follow"] else fade), Lawn.SPILL) - _frame.position
	for i in 2:
		_fades[i].size = Vector2(fade, _frame.size.y)
		_fades[i].position.x = i * (_frame.size.x - fade)
	_make_way()
	_follow()
	queue_redraw()


func _place_props() -> void:
	for toy in _props:
		toy.free()
	_props.clear()
	_flags.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = plan["seed"]
	for prop: Dictionary in plan["props"]:
		if not Sprites.info(prop["sprite"]).is_empty():  # some are not made yet
			_add_prop(prop["sprite"], prop["at"], prop["size"]).grow_grass(rng)
	if not Sprites.info(villager.who).is_empty():
		# In front of the feet, on its own: it stays on the ground when the villager hops.
		var grass := _add_prop("", plan["villager"] + Vector2(0, 0.02), 1.0)
		grass.grass = [Vector3(-0.17, 0.18, 0), Vector3(0.12, 0.2, 0)]
	for goal in _ring.goals:
		_flags.append(_add_prop("flag", goal, 1.0, StageLayout.TILE_TOP))


func _add_prop(picture: String, at: Vector2, size_: float, height: float = 0.0) -> BoardParts.Toy:
	var toy := BoardParts.Toy.new(picture, at, height, size_)
	_props.append(toy)
	_add_toy(toy)
	toy.lie_on(_lawn)
	return toy


## Before everything else, so that a robot in the same cell is in front of it.
func _add_toy(toy: BoardParts.Toy) -> void:
	_things.add_child(toy)
	_things.move_child(toy, 0)
	toy.stand(plan)


func _dress_robots() -> void:
	for i in _robots.size():
		var alone := _robot_count == 1
		_robots[i].set_color(skin if alone else ROBOT_COLORS[i % ROBOT_COLORS.size()])
		_robots[i].set_name_tag("" if alone or i >= _robot_count else CodeInterpreter.ROBOT_NAMES[i % CodeInterpreter.ROBOT_NAMES.size()])


func _show_trail() -> void:
	_tracks.trail = trails()
	for i in _trail.size():
		_tracks.trail[i]["came"] = _trail[i]["came"]
	_tracks.queue_redraw()


func _nearest_robot(cell: Vector2i) -> RobotView:
	var nearest := _robots[0]
	for one: RobotView in _robots.slice(0, _robot_count):
		if one.cell.distance_squared_to(cell) < nearest.cell.distance_squared_to(cell):
			nearest = one
	return nearest


# --- View -----------------------------------------------------------------------


func _process(_delta: float) -> void:
	if plan.is_empty():
		return
	_make_way()
	if plan["follow"]:
		_follow()


## A robot on a goal would hide the flag. The nearer it comes, the farther the flag glides aside, and back again
## when the robot leaves. The ring stays.
func _make_way() -> void:
	for flag in _flags:
		var home := StageLayout.point(plan, flag.at, flag.height)
		flag.move(home + ASIDE * Vector2(1.0, StageLayout.TILT) * plan["cell"] * crowding(home))
	_map_things.make_way()


## 0 while every robot is a cell or more away from this place on the boards, 1 when one is there.
func crowding(place: Vector2) -> float:
	var nearest := 1.0
	for one: RobotView in _robots.slice(0, _robot_count):
		nearest = minf(nearest, ((one.position - place) / Vector2(1.0, StageLayout.TILT)).length() / plan["cell"])
	return smoothstep(1.0, 0.4, nearest)


## Keeps the robot of a wide village in the middle, except at the ends.
func _follow() -> void:
	var most := 0.0
	_shift = 0.0
	if plan["follow"]:
		most = _lawn.rect.end.x - Lawn.SPILL - area.end.x
		# Whole pixels of the lawn, or its strokes would shimmer.
		_shift = snappedf(clampf(area.get_center().x - _robots[0].position.x, -most, 0.0), _ground.scale.x)
	_village.position = Vector2(_shift, 0) - _frame.position
	_fades[0].modulate.a = minf(-_shift / FADE, 1.0)
	_fades[1].modulate.a = minf((most + _shift) / FADE, 1.0) if plan["follow"] else 1.0


static func _fade_to_paper(left: bool) -> Texture2D:
	var fade := Gradient.new()
	fade.colors = [Paper.PAPER, Color(Paper.PAPER, 0.0)] if left else [Color(Paper.PAPER, 0.0), Paper.PAPER]
	var out := GradientTexture2D.new()
	out.gradient = fade
	out.width = 64
	out.height = 4
	return out
