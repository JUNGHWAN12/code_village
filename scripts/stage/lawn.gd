class_name Lawn
extends SubViewport
## The ground of a village: grass, dirt roads, pond and flowers in brush strokes over a pencil line. It is
## painted once and stays a picture (show get_texture() with a premultiplied-alpha material).
##
## The strokes and colors are those of the approved picture. All lengths are pixels of the screen.

const GRASS: Array[Color] = [Color("#8FB567"), Color("#86AE5F"), Color("#98BC70"), Color("#7FA85B"), Color("#8DB568"), Color("#A1C179")]
const GRASS_OVER: Array[Color] = [Color("#7BA358"), Color("#A6C67E"), Color("#92B96B")]
const BLADES: Array[Color] = [Color("#6F9A4F"), Color("#789F54"), Color("#AECB86"), Color("#A9C983")]
const SAND: Array[Color] = [Color("#EAD9B4"), Color("#F0E3C6"), Color("#E4D0A6"), Color("#EFE0BF")]
const WATER: Array[Color] = [Color("#7DBBD3"), Color("#8CC6DA"), Color("#6FB0CB"), Color("#9BD0E1")]
const RIPPLES: Array[Color] = [Color("#C9E8F0")]
const PETALS: Array[Color] = [Color("#FFFDF6"), Color("#F2C14E"), Color("#E98B7B"), Color("#FFFDF6")]
const FIRST_COAT := Color("#8AB262")
const POND := Color("#86C0D6")
const FLOWER_MIDDLE := Color("#E2A426")
const LINE := Color("#464E62")

const PAINTED_AREA := 480000.0  # px² of lawn that the numbers of strokes below are for
const POND_WIDTH := 168.0  # px of pond that its strokes are for
const EDGE := 24.0  # this near the edge the brush follows it
const SPILL := 40.0  # around the coast there is room for the last strokes
const UNDER_PAINT := 0.38  # how much of a pencil line shows through

var paint_count: int = 0
## Where the picture belongs.
var rect: Rect2

var _plan: Dictionary
var _rng := RandomNumberGenerator.new()
var _lean := FastNoiseLite.new()  # which way the brush leans, changing slowly over the lawn
var _coast: PackedVector2Array
var _edge := Curve2D.new()
var _inland: Rect2  # surely not near the edge
var _canvas := Node2D.new()

static var _brushes: Dictionary = {}  # name -> Texture2D
static var _dab: GradientTexture2D
static var _grain: ImageTexture


func _init() -> void:
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	_lean.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	_lean.fractal_type = FastNoiseLite.FRACTAL_NONE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # not softened: the bristles stay visible
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	var tooth := Sprite2D.new()  # the paper is never quite smooth
	tooth.texture = _paper_grain()
	tooth.centered = false
	tooth.region_enabled = true
	tooth.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	tooth.material = CanvasItemMaterial.new()
	tooth.material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_canvas.add_child(tooth)


## Paints the ground of a StageLayout plan once, `scale` pixels for every pixel of the plan.
func paint(plan: Dictionary, area: Rect2, scale: float) -> void:
	paint_count += 1
	_plan = plan
	_coast = _smooth(plan["coast"])
	var around := Rect2(_coast[0], Vector2.ZERO)
	_edge.clear_points()
	for point in _coast:
		around = around.expand(point)
		_edge.add_point(point)
	_edge.add_point(_coast[0])
	_inland = around.grow(-EDGE - 20.0)
	var room := area.merge(around).grow(SPILL)
	rect = Rect2((room.position * scale).floor() / scale, room.size.ceil())
	size = Vector2i((rect.size * scale).ceil())
	_canvas.scale = Vector2.ONE * scale
	_canvas.position = -rect.position * scale
	var tooth: Sprite2D = _canvas.get_child(0)
	tooth.position = rect.position
	tooth.region_rect = Rect2(Vector2.ZERO, rect.size)
	_canvas.queue_redraw()
	render_target_update_mode = UPDATE_ONCE


# --- Painting -------------------------------------------------------------------


func _paint() -> void:
	if _plan.is_empty():
		return
	_rng.seed = _plan["seed"]
	_lean.seed = _plan["seed"]
	_lean.frequency = 1.0 / 260.0
	var lines: Array[Dictionary] = [_pencil(_coast, 1.5, 0.95, true)]
	for road: PackedVector2Array in _plan["roads"]:
		for side: float in [-10.0, 10.0]:
			lines.append(_pencil(_beside(road, side), 1.0, 0.6))
	_draw_lines(lines, 1.0)

	_draw_first_coat()
	var share := _lawn_size() / PAINTED_AREA
	_draw_grass(roundi(1100 * share), "brush_big", 86.0, 1.0, GRASS)
	_draw_grass(roundi(1250 * share), "brush_mid", 50.0, 0.95, GRASS)
	_draw_grass(roundi(650 * share), "brush_mid", 48.0, 0.75, GRASS_OVER)
	_draw_blades(roundi(700 * share))
	for road: PackedVector2Array in _plan["roads"]:
		_draw_road(road)
	if _plan["pond"].has_area():
		_draw_pond(_plan["pond"])
	_draw_flowers(roundi(150 * share))
	_canvas.draw_set_transform(Vector2.ZERO)
	_draw_lines(lines, UNDER_PAINT)


## The first green, a little inside the pencil line and not everywhere as far.
func _draw_first_coat() -> void:
	var edge := PackedVector2Array()
	for i in _coast.size():
		var along := _coast[posmod(i + 1, _coast.size())] - _coast[i - 1]
		var inward := along.orthogonal().normalized()
		if not _is_inside(_coast[i] + inward * 4.0):
			inward = -inward
		edge.append(_coast[i] + inward * (0.5 + 3.0 * absf(_lean.get_noise_2d(i * 30.0, -900.0))))
	# Triangulated primitives avoid a Compatibility renderer bug that drops a vertex color on large polygons.
	var triangles := Geometry2D.triangulate_polygon(edge)
	var colors := PackedColorArray([FIRST_COAT, FIRST_COAT, FIRST_COAT])
	for i in range(0, triangles.size(), 3):
		_canvas.draw_primitive(PackedVector2Array([edge[triangles[i]], edge[triangles[i + 1]], edge[triangles[i + 2]]]),
				colors, PackedVector2Array())
	edge.append(edge[0])
	_canvas.draw_polyline(edge, FIRST_COAT, 2.0, true)


func _draw_grass(count: int, brush: String, reach: float, strength: float, colors: Array[Color]) -> void:
	var left := count
	while left > 0:
		var at := _anywhere()
		if not _is_inside(at):
			continue
		left -= 1
		var angle := _lean.get_noise_2d(at.x, at.y) * 0.75 + deg_to_rad(_rng.randfn(0.0, 9.0))
		if _to_edge(at) < EDGE:
			var here := _edge.get_closest_offset(at)
			angle = (_edge.sample_baked(here + 4.0) - _edge.sample_baked(here - 4.0)).angle() + deg_to_rad(_rng.randfn(0.0, 5.0))
		var half := Vector2.from_angle(angle) * reach * 0.5
		if _is_inside(at + half) and _is_inside(at - half):
			_stroke(brush, at, angle, _tint(colors, 5.0), strength)


func _draw_blades(count: int) -> void:
	for i in count:
		var at := _anywhere()
		if _is_inside(at) and _to_edge(at) > 16.0:
			_stroke("brush_small", at, deg_to_rad(-90.0 + _rng.randfn(0.0, 20.0)), _tint(BLADES, 3.0), 0.8)


func _draw_road(road: PackedVector2Array) -> void:
	for i in road.size():
		var along := road[mini(i + 1, road.size() - 1)] - road[maxi(i - 1, 0)]
		var across := along.orthogonal().normalized()
		for k in 4:
			var at := road[i] + across * _rng.randf_range(-6.0, 6.0) + along.normalized() * _rng.randf_range(-2.0, 2.0)
			_stroke("brush_sand", at, along.angle() + deg_to_rad(_rng.randfn(0.0, 7.0)), _tint(SAND, 3.0))


func _draw_pond(pond: Rect2) -> void:
	var shore := PackedVector2Array()
	for i in 60:
		var a := TAU * i / 60.0
		shore.append(pond.get_center() + pond.size / 2.0 * Vector2(cos(a) * (1.0 + 0.05 * sin(3.0 * a)), 1.08 * sin(a) * (1.0 + 0.07 * cos(2.0 * a))))
	_canvas.draw_set_transform(Vector2.ZERO)
	_canvas.draw_colored_polygon(shore, POND)
	shore.append(shore[0])
	_canvas.draw_polyline(shore, POND, 1.5, true)
	var small := pond.size.x / POND_WIDTH
	for i in 170:
		_stroke("brush_wet", _in_pond(pond, 0.86, Vector2(0.76, 0.95)), deg_to_rad(_rng.randfn(0.0, 7.0)), _tint(WATER, 3.0), 1.0, small)
	for i in 16:
		_stroke("brush_small", _in_pond(pond, 0.7, Vector2(0.88, 0.86)), deg_to_rad(_rng.randfn(0.0, 5.0)), _tint(RIPPLES, 2.0), 0.8, small)


func _in_pond(pond: Rect2, most: float, stretch: Vector2) -> Vector2:
	return pond.get_center() + pond.size / 2.0 * stretch * Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * most


## Small bunches, not on the boards, the roads or the water.
func _draw_flowers(count: int) -> void:
	var cell: float = _plan["cell"]
	var pond: Rect2 = _plan["pond"]
	for i in count:
		var at := _anywhere()
		if not _is_inside(at) or _to_edge(at) < 14.0 or _rng.randf() > 0.42:
			continue
		var place: Vector2 = (at - _plan["origin"]) / Vector2(cell, cell * StageLayout.TILT)
		if Vector2i(place.round()) in _plan["path"] or pond.has_area() and pond.grow(20.0).has_point(at) or _is_on_road(at):
			continue
		var color := _tint([PETALS[_rng.randi_range(0, PETALS.size() - 1)]], 2.0)
		for k in _rng.randi_range(1, 3):
			var here := at + Vector2(_rng.randfn(0.0, 9.0), _rng.randfn(0.0, 6.0))
			if _is_inside(here):
				_draw_flower(here, color)


## Five dabs around a yellow one.
func _draw_flower(at: Vector2, color: Color) -> void:
	const RADIUS := 3.0
	_canvas.draw_set_transform(Vector2.ZERO)
	var first := _rng.randf_range(0.0, 1.2)
	for i in 5:
		var petal := Vector2.from_angle(first + TAU * i / 5.0) * Vector2(1.25, 0.95) * RADIUS
		_draw_dab(at + petal, Vector2(1.0, 0.85) * RADIUS * _rng.randf_range(0.8, 1.05), color)
	_draw_dab(at, Vector2(0.55, 0.5) * RADIUS, FLOWER_MIDDLE)


func _draw_dab(at: Vector2, radius: Vector2, color: Color) -> void:
	if _dab == null:
		var fade := Gradient.new()
		fade.offsets = [0.86, 1.0]
		fade.colors = [Color.WHITE, Color(Color.WHITE, 0.0)]
		_dab = GradientTexture2D.new()
		_dab.gradient = fade
		_dab.width = 32
		_dab.height = 32
		_dab.fill = GradientTexture2D.FILL_RADIAL
		_dab.fill_from = Vector2(0.5, 0.5)
		_dab.fill_to = Vector2(1.0, 0.5)
	_canvas.draw_texture_rect(_dab, Rect2(at - radius * 1.07, radius * 2.14), false, color)


## One of the strokes in a brush picture (a row for each), turned and colored.
func _stroke(brush: String, at: Vector2, angle: float, color: Color, strength: float = 1.0, small: float = 1.0) -> void:
	var picture := Sprites.info(brush)
	var row := Vector2(picture["w"], picture["h"] / picture["rows"])
	if not _brushes.has(brush):
		_brushes[brush] = Sprites.texture(brush)
	var from := Rect2(Vector2(0, row.y * _rng.randi_range(0, int(picture["rows"]) - 1)), row)
	_canvas.draw_set_transform(at, angle, Vector2.ONE * small * 0.5)  # the strokes are twice as big in the picture
	_canvas.draw_texture_rect_region(_brushes[brush], Rect2(-row / 2.0, row), from, Color(color, strength))


## One of the colors, a little off.
func _tint(colors: Array[Color], off: float) -> Color:
	var light := _rng.randfn(0.0, off)
	var color := colors[_rng.randi_range(0, colors.size() - 1)]
	for i in 3:
		color[i] = clampf(color[i] + (light + _rng.randfn(0.0, off * 0.5)) / 255.0, 0.0, 1.0)
	return color


# --- Pencil ---------------------------------------------------------------------


## A line by hand: slightly unsteady, pressed unevenly, gone over a second time.
func _pencil(line: PackedVector2Array, width: float, dark: float, closed: bool = false) -> Dictionary:
	if closed:
		line = line.duplicate()
		line.append(line[0])
	var way := PackedFloat32Array([0.0])  # along the line, 1 = the next change of the hand
	for i in range(1, line.size()):
		way.append(way[-1] + line[i].distance_to(line[i - 1]) / 26.0)
	var passes: Array = []
	for again: bool in [false, true]:
		var hand: Array[Vector3] = []  # how far off, and how hard it presses
		for i in int(way[-1]) + 2:
			var press := _rng.randf_range(0.62, 1.0) * dark * 0.8
			if again:
				press *= 0.42 if _rng.randf() > 0.34 else 0.0
			var wobble := 1.35 if again else 0.9
			hand.append(Vector3(_rng.randfn(0.0, wobble), _rng.randfn(0.0, wobble), press))
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for i in line.size():
			var now := hand[int(way[i])].lerp(hand[int(way[i]) + 1], fmod(way[i], 1.0))
			points.append(line[i] + Vector2(now.x, now.y))
			colors.append(Color(LINE, now.z))
		passes.append([points, colors])
	return {"width": width, "passes": passes}


func _draw_lines(lines: Array[Dictionary], strength: float) -> void:
	for line in lines:
		for pass_: Array in line["passes"]:
			var colors: PackedColorArray = pass_[1].duplicate()
			for i in colors.size():
				colors[i].a *= strength
			_canvas.draw_polyline_colors(pass_[0], colors, line["width"], true)


# --- Places ---------------------------------------------------------------------


func _anywhere() -> Vector2:
	return Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y))


## Asked twice, because is_point_in_polygon() errs now and then on a place level with a corner of the coast.
func _is_inside(at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, _coast) and Geometry2D.is_point_in_polygon(at + Vector2(0.37, 0.61), _coast)


## Distance from a place on the lawn to its edge; INF when that is surely far.
func _to_edge(at: Vector2) -> float:
	return INF if _inland.has_point(at) else at.distance_to(_edge.get_closest_point(at))


func _is_on_road(at: Vector2) -> bool:
	for road: PackedVector2Array in _plan["roads"]:
		for i in range(0, road.size(), 2):
			if at.distance_squared_to(road[i]) < 400.0:
				return true
	return false


func _lawn_size() -> float:
	var twice := 0.0
	for i in _coast.size():
		twice += _coast[i - 1].cross(_coast[i])
	return absf(twice) / 2.0


## A closed curve through all points, without loops where they stand close together.
static func _smooth(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := points.size()
	for i in count:
		var from := points[i]
		var to := points[(i + 1) % count]
		var before := points[i - 1]
		var after := points[(i + 2) % count]
		var time := sqrt(from.distance_to(to))
		for k in 12:
			out.append(from.cubic_interpolate_in_time(to, before, after, k / 12.0, time, -sqrt(before.distance_to(from)),
					time + sqrt(to.distance_to(after))))
	return out


static func _beside(line: PackedVector2Array, off: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size():
		var along := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		out.append(line[i] + along.orthogonal().normalized() * off)
	return out


## A tile of soft noise, white with grey specks: multiplied over the paint.
static func _paper_grain() -> ImageTexture:
	if _grain == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 21
		var specks := PackedByteArray()
		for i in 128 * 128:
			specks.append(rng.randi_range(244, 255))
		var image := Image.create_from_data(128, 128, false, Image.FORMAT_L8, specks)
		image.resize(280, 280, Image.INTERPOLATE_CUBIC)
		_grain = ImageTexture.create_from_image(image)
	return _grain
