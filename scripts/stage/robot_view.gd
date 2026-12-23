class_name RobotView
extends Node2D
## The robot on the board: its pictures, its color, its face and its movements.
##
## Lives in cells: `to_screen` and `cell_size` turn them into pixels, so the window may change its size even
## in the middle of a movement. Every movement can be awaited. A new one ends the older one at once, where
## it was going, and whoever awaited that one goes on. Remove a robot with queue_free(), not free().

signal face_changed(kind: String, text: String)
signal _movement_over

const SIZE := 1.16  # the robot is drawn bigger than the rest of the village
const COLOR := Color("#12B5AE")
const FRAME := 15  # degrees from one picture to the next
const FRAMES := 360 / FRAME

## Heights in the robot's pictures, in their pixels from the foot down.
const WHEELS := 45.0  # where the front wheels touch the ground
const NECK := -44.0

## The shadow of a robot in the air: a soft oval as wide and as dark as the shadows in the pictures, which
## have the shape of the wheels cut out. From the foot, in pixels of the pictures.
const SHADOW_COLOR := Color("#222626")
const AIR_SHADOW_MIDDLE := Vector2(36, -35)
const AIR_SHADOW_RADIUS := Vector2(140, 97)
const AIR_SHADOW_TURN := -40.0
const AIR_SHADOW_FROM := 0.1  # cells above the ground where it has taken over

## Lengths in cells, angles in degrees.
const HOP := 0.07
const HEAD_TILT := 6.0
const PUSH := 0.2
const LEAN := 7.0
const BOW := 0.06
const SHAKE := 0.05
const CELEBRATE_SECONDS := 1.2
const CELEBRATE_HOPS: Array[float] = [0.3, 0.2]
const BLINK_SECONDS := 0.4

static var _pictures: Dictionary = {}  # name -> Texture2D

## Cell -> the point on the screen where the robot stands in it. Set both, then call refresh().
var to_screen: Callable = func(at: Vector2) -> Vector2: return at * cell_size
var cell_size: float = StageLayout.BIGGEST_CELL

var cell: Vector2
var direction: int  # 0 north, 1 east, 2 south, 3 west
var angle: float  # of the body, in degrees clockwise from north; on its way during a turn
var face_kind: String = "idle"
var face_text_shown: String = ""

var _at: Vector2  # in cells; differs from `cell` only during a movement
var _arrow_turn: float  # degrees the arrow is ahead of the body
var _lift: float  # in cells
var _lean: float
var _squash: float = 1.0
var _head_tilt: float
var _head_shift: Vector2  # in cells
var _tween: Tween
var _started: int  # movements so far

var _shadow := Sprite2D.new()  # the one in the picture
var _air_shadow := Sprite2D.new()  # takes over during a hop
var _toy := Node2D.new()  # everything but the shadow; turns and shrinks about the wheels
var _body := Sprite2D.new()
var _head := Node2D.new()  # turns about the neck
var _skull := Sprite2D.new()
var _face := Face.new()
var _arrow := Sprite2D.new()
var _tag := Label.new()


func _init() -> void:
	_load_ahead()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Sprites.prepare(_shadow, "robot_000", Sprites.Part.SHADOW)
	Sprites.prepare(_body, "robot_000", Sprites.Part.TOY)
	Sprites.prepare(_skull, "robot_head", Sprites.Part.WHOLE)
	Sprites.prepare(_arrow, "arrow_000", Sprites.Part.WHOLE)
	_skull.material.set_shader_parameter("mask", Sprites.texture("robot_head_m"))
	_air_shadow.texture = _soft_patch()
	_air_shadow.rotation_degrees = AIR_SHADOW_TURN

	add_child(_shadow)
	add_child(_air_shadow)
	add_child(_toy)
	_toy.add_child(_body)
	_toy.add_child(_head)
	_head.add_child(_skull)
	_head.add_child(_face)
	_head.add_child(_arrow)
	add_child(_tag)
	_tag.visible = false
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.add_theme_font_override("font", Paper.font("title"))
	_tag.add_theme_color_override("font_color", Paper.INK)
	set_color(COLOR)
	tree_exited.connect(_end_movement)
	refresh()


## Stand here now, with the normal face.
func place(at: Vector2, dir: int) -> void:
	cell = at
	direction = dir
	show_face("idle")
	_end_movement()


func move_to(to: Vector2, seconds: float) -> void:
	_calm()
	var from := cell
	cell = to
	await _play(seconds, func(t: float) -> void:
		_at = from.lerp(to, _ease(t))
		_lift = HOP * _arc(t))


## +1 = a quarter to the right.
func turn(quarters: int, seconds: float) -> void:
	_calm()
	var from := direction * 90.0
	direction = posmod(direction + quarters, 4)
	await _play(seconds, func(t: float) -> void:
		angle = from + quarters * 90.0 * _ease(t)
		_head_tilt = HEAD_TILT * signi(quarters) * sin(PI * t))


## Runs against what is ahead and springs back.
func bump(seconds: float) -> void:
	show_face("error")
	var ahead := Vector2.from_angle(deg_to_rad(direction * 90.0 - 90.0))
	await _play(seconds, func(t: float) -> void:
		var out := _there_and_back(t, 0.3)
		_at = cell + ahead * PUSH * out
		_lean = LEAN * ahead.x * out
		_squash = 1.0 - 0.06 * absf(ahead.y) * out)


## Bows to the thing on the ground.
func pick_up(seconds: float) -> void:
	_calm()
	await _play(seconds, func(t: float) -> void:
		var down := _there_and_back(t, 0.4)
		_squash = 1.0 - 0.07 * down
		_head_shift.y = BOW * down)


## Shakes its head: this cannot be done.
func shrug(seconds: float) -> void:
	show_face("error")
	await _play(seconds, func(t: float) -> void:
		var side := sin(3.0 * TAU * t) * (1.0 - t * t)
		_head_shift.x = SHAKE * side
		_head_tilt = HEAD_TILT * 0.6 * side)


## Two hops, and the arrow goes round once.
func celebrate() -> void:
	show_face("happy")
	await _play(CELEBRATE_SECONDS, func(t: float) -> void:
		var hop := mini(int(t * 2.0), 1)
		var u := t * 2.0 - hop
		_lift = CELEBRATE_HOPS[hop] * _arc(u)
		_squash = 1.0 - 0.05 * absf(cos(PI * u)) * sin(PI * minf(t, 1.0 - t) * 2.0)
		_arrow_turn = 360.0 * _ease(t))


## Waits where it stands, blinking.
func blink(seconds: float) -> void:
	show_face("idle")
	var times := maxi(1, roundi(seconds / BLINK_SECONDS))
	await _play(seconds, func(t: float) -> void: _face.open = 1.0 - pow(sin(PI * t * times), 4.0))


func set_color(color: Color) -> void:
	for sprite: Sprite2D in [_body, _skull]:
		sprite.material.set_shader_parameter("tint", color)


## The name under the wheels, when there are several robots. "" = none.
func set_name_tag(text: String) -> void:
	_tag.text = text
	_tag.visible = text != ""
	_fit_tag()


## Kinds: "idle", "happy", "error" and "text" (what face_text() gives; without a text the eyes come back).
func show_face(kind: String, text: String = "") -> void:
	if kind != "text":
		text = ""
	elif text == "":
		kind = "idle"
	if kind == face_kind and text == face_text_shown:
		return
	face_kind = kind
	face_text_shown = text
	_face.kind = kind
	_face.text = text
	_face.queue_redraw()
	face_changed.emit(kind, text)


## After `to_screen` or `cell_size` changed.
func refresh() -> void:
	for sprite: Sprite2D in [_shadow, _body, _skull, _arrow]:
		sprite.scale = Vector2.ONE * _scale()
	_air_shadow.position = AIR_SHADOW_MIDDLE * _scale()
	_air_shadow.scale = AIR_SHADOW_RADIUS * 2.0 / _air_shadow.texture.get_size() * _scale()
	for sprite: Sprite2D in [_skull, _arrow]:
		sprite.position.y = -NECK * _scale()
	_body.position.y = -_toy_y()
	var foot: Vector2 = Sprites.info("robot_head")["foot"]
	var screen: Rect2 = Sprites.info("robot_screen")["box"]
	_face.position = (screen.get_center() - foot - Vector2(0, NECK)) * _scale()
	_face.size = screen.size * _scale()
	_face.queue_redraw()
	_fit_tag()
	_pose()


## The picture for a heading: "000" to "345", the nearest.
static func frame_for(degrees: float) -> String:
	return "%03d" % (posmod(roundi(degrees / FRAME), FRAMES) * FRAME)


## What the face shows of a value: true, false and whole numbers of up to three digits. "" = nothing.
static func face_text(value: Variant) -> String:
	if value is bool:
		return "참" if value else "거짓"
	if value is int and absi(value) <= 999:
		return str(value)
	return ""


# --- Movements --------------------------------------------------------------

## Runs `step` with 0 to 1 over the seconds, then stands still where `cell` and `direction` say.
func _play(seconds: float, step: Callable) -> void:
	_stop()
	_started += 1
	var mine := _started
	if is_inside_tree() and seconds > 0.0:
		var show_step := func(t: float) -> void:
			step.call(t)
			_pose()
		show_step.call(0.0)
		_tween = create_tween()
		_tween.tween_method(show_step, 0.0, 1.0, seconds)
		_tween.tween_callback(_end_movement)
	# Only now, because whoever awaited the older movement goes on right here and may already ask for the next.
	_movement_over.emit()
	while mine == _started and _tween != null:
		await _movement_over


func _end_movement() -> void:
	_stop()
	_movement_over.emit()


func _stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_at = cell
	angle = direction * 90.0
	_arrow_turn = 0.0
	_lift = 0.0
	_lean = 0.0
	_squash = 1.0
	_head_tilt = 0.0
	_head_shift = Vector2.ZERO
	_face.open = 1.0
	_pose()


## The next command clears a happy or worried look. A value stays.
func _calm() -> void:
	if face_kind != "text":
		show_face("idle")


static func _ease(t: float) -> float:
	return 0.5 - 0.5 * cos(PI * t)


static func _arc(t: float) -> float:
	return 4.0 * t * (1.0 - t)


## 0 to 1 until `turning`, then back to 0, a little too far and to rest.
static func _there_and_back(t: float, turning: float) -> float:
	if t < turning:
		return _ease(t / turning)
	var u := (t - turning) / (1.0 - turning)
	return cos(1.5 * PI * u) * (1.0 - u)


# --- Pictures ---------------------------------------------------------------

func _pose() -> void:
	position = to_screen.call(_at)
	_toy.position = Vector2(0, _toy_y() - _lift * cell_size)
	_toy.rotation_degrees = _lean
	_toy.scale = Vector2(1.0, _squash)
	_head.position = _neck() + _head_shift * cell_size
	_head.rotation_degrees = _head_tilt
	var in_air := smoothstep(0.0, AIR_SHADOW_FROM, _lift)
	_shadow.material.set_shader_parameter("strength", 1.0 - in_air)
	_air_shadow.modulate.a = in_air * (1.0 - _lift)
	var body := "robot_" + frame_for(angle)
	_body.texture = _picture(body)
	_shadow.texture = _body.texture
	_body.material.set_shader_parameter("mask", _picture(body + "_m"))
	_arrow.texture = _picture("arrow_" + frame_for(angle + _arrow_turn))


## Pixels of the screen for one pixel of the pictures.
func _scale() -> float:
	return cell_size * SIZE / StageLayout.PICTURE_CELL


## The wheels on the ground, from the foot.
func _toy_y() -> float:
	return WHEELS * _scale()


## The neck, from the wheels.
func _neck() -> Vector2:
	return Vector2(0, (NECK - WHEELS) * _scale())


static func _soft_patch() -> Texture2D:
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.5, 0.65, 0.8, 0.9, 1.0]
	var colors: PackedColorArray = []
	for alpha: float in [0.38, 0.37, 0.3, 0.17, 0.06, 0.0]:
		colors.append(Color(SHADOW_COLOR, alpha))
	fade.colors = colors
	var out := GradientTexture2D.new()
	out.gradient = fade
	out.width = 128
	out.height = 128
	out.fill = GradientTexture2D.FILL_RADIAL
	out.fill_from = Vector2(0.5, 0.5)
	out.fill_to = Vector2(1.0, 0.5)
	return out


func _fit_tag() -> void:
	var letters := maxi(16, roundi(cell_size * 0.19))
	var card := StyleBoxFlat.new()
	card.bg_color = Paper.PAPER
	card.set_corner_radius_all(4)
	card.content_margin_left = letters * 0.4
	card.content_margin_right = letters * 0.4
	card.content_margin_top = 1
	card.content_margin_bottom = 1
	_tag.add_theme_stylebox_override("normal", card)
	_tag.add_theme_font_size_override("font_size", letters)
	_tag.size = card.get_minimum_size() + Paper.font("title").get_string_size(_tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters)
	_tag.position = Vector2(-_tag.size.x / 2, _toy_y() - letters * 0.15).round()


## All pictures of the turns take 0.4 s to load: in the background, so that no turn stutters.
static func _load_ahead() -> void:
	if not _pictures.is_empty():
		return
	for i in FRAMES:
		for name: String in ["robot_%03d", "robot_%03d_m", "arrow_%03d"]:
			_pictures[name % (i * FRAME)] = null
			ResourceLoader.load_threaded_request(Sprites.FOLDER + name % (i * FRAME) + ".png")


static func _picture(name: String) -> Texture2D:
	if _pictures[name] == null:
		_pictures[name] = ResourceLoader.load_threaded_get(Sprites.FOLDER + name + ".png")
	return _pictures[name]


## The lit screen, drawn around its middle.
class Face:
	extends Node2D

	const LIGHT := Color("#A6FFE9")
	const DRAWN := Vector2(139, 82)  # the size the eyes and mouths below are drawn for
	const LETTERS := 0.86  # of the height of the screen

	var kind: String = "idle"
	var text: String = ""
	var size: Vector2
	var open: float = 1.0:  # the eyes
		set(value):
			if open != value:
				open = value
				queue_redraw()

	func font_size() -> int:
		return maxi(16, ceili(size.y * LETTERS))

	## How much room the letters take, after squeezing.
	func text_box() -> Vector2:
		var letters := font_size()
		var wide := Paper.font("face").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		return Vector2(minf(wide, size.x * 0.92), letters * 0.95)

	func _draw() -> void:
		if kind == "text":
			_draw_text()
			return
		# Wide and faint first: the glow.
		for pass_: Vector2 in [Vector2(9.0, 0.12), Vector2(4.5, 0.2), Vector2(0.0, 1.0)]:
			_draw_look(pass_.x, Color(LIGHT, pass_.y))

	func _draw_text() -> void:
		var font := Paper.font("face")
		var letters := font_size()
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(text_box().x / wide, 1.0))
		var from := Vector2(-wide / 2, letters * 0.355)
		for glow: Vector2 in [Vector2(0.2, 0.1), Vector2(0.1, 0.16)]:
			draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ceili(size.y * glow.x), Color(LIGHT, glow.y))
		draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, LIGHT)

	func _draw_look(grow: float, color: Color) -> void:
		match kind:
			"happy":
				_curve([Vector2(31, 42), Vector2(43, 22), Vector2(55, 42)], 7.5 + grow, color)
				_curve([Vector2(84, 42), Vector2(96, 22), Vector2(108, 42)], 7.5 + grow, color)
				_curve([Vector2(56, 56), Vector2(69.5, 69), Vector2(83, 56)], 5.5 + grow, color)
			"error":
				_oval(Vector2(44, 42), Vector2(8, 11), grow, color)
				_oval(Vector2(95, 42), Vector2(8, 11), grow, color)
				_curve([Vector2(31, 25), Vector2(40.5, 21.5), Vector2(50, 18)], 5.0 + grow, color)
				_curve([Vector2(108, 25), Vector2(98.5, 21.5), Vector2(89, 18)], 5.0 + grow, color)
				var mouth := PackedVector2Array()
				for i in 25:
					mouth.append(Vector2(69.5, 61) + Vector2.from_angle(TAU * i / 24.0) * Vector2(6.5, 7))
				_line(mouth, 5.0 + grow, color)
			_:
				var eye := Vector2(9.5, maxf(14.0 * open, 2.5))
				_oval(Vector2(43, 36), eye, grow, color)
				_oval(Vector2(96, 36), eye, grow, color)
				_curve([Vector2(60, 58), Vector2(69.5, 65), Vector2(79, 58)], 4.5 + grow, color)

	func _oval(middle: Vector2, radius: Vector2, grow: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 32:
			points.append(_on_face(middle + Vector2.from_angle(TAU * i / 32.0) * (radius + Vector2.ONE * grow / 2)))
		draw_colored_polygon(points, color)
		if color.a == 1.0:  # smooth edge
			points.append(points[0])
			draw_polyline(points, color, 1.0, true)

	## From the first to the last point, bent towards the middle one.
	func _curve(p: Array[Vector2], width: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			points.append(p[0].lerp(p[1], t).lerp(p[1].lerp(p[2], t), t))
		_line(points, width, color)

	func _line(points: PackedVector2Array, width: float, color: Color) -> void:
		var out := PackedVector2Array()
		for point in points:
			out.append(_on_face(point))
		var thick := width * size.y / DRAWN.y
		draw_polyline(out, color, thick, true)
		if points[0] != points[-1]:
			draw_circle(out[0], thick / 2, color, true, -1.0, true)
			draw_circle(out[-1], thick / 2, color, true, -1.0, true)

	func _on_face(point: Vector2) -> Vector2:
		return (point / DRAWN - Vector2(0.5, 0.5)) * size
