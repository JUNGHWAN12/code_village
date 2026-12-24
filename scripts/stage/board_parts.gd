class_name BoardParts
## The pieces Stage puts on the lawn: what stands there, the boards of the path, the rings on the goals and the
## wheel tracks.

const TILES := 4  # tile_0, ...
const TUFTS := 4  # tuft_0, ...


## A picture standing with its foot on a place of the map, and the blades of grass in front of it.
class Toy:
	extends Node2D

	const TREE_FOOT := 0.12  # half the width of the board under a tree
	const DOORSTEP := 0.33  # half its width

	var picture: String  # "" = only the grass
	var at: Vector2  # in cells
	var size: float
	var height: float  # in cells
	var grass: Array[Vector3] = []  # x and y from the foot in cells of the screen, and which tuft

	var _cell: float
	var _corner: Vector2  # of the lawn
	var _texture: Texture2D

	static var _tufts: Array[Texture2D] = []

	func _init(picture_: String, at_: Vector2, height_: float = 0.0, size_: float = 1.0) -> void:
		picture = picture_
		at = at_
		height = height_
		size = size_
		if picture != "":
			_texture = Sprites.texture(picture)

	func stand(plan: Dictionary) -> void:
		position = StageLayout.point(plan, at, height)
		fit(plan)

	## The size alone.
	func fit(plan: Dictionary) -> void:
		_cell = plan["cell"]
		queue_redraw()

	func move(to: Vector2) -> void:
		if position != to:
			position = to
			material.set_shader_parameter("foot", position - _corner)

	## Its shadow is fainter where there is no lawn.
	func lie_on(lawn: Lawn) -> void:
		_corner = lawn.rect.position
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/stage/prop.gdshader")
		paint.set_shader_parameter("lawn", lawn.get_texture())
		paint.set_shader_parameter("foot", position - _corner)
		paint.set_shader_parameter("lawn_size", lawn.rect.size)
		material = paint

	## Along the front of what stands on the lawn, but not before a door. A lamp is too thin to hide its foot.
	func grow_grass(rng: RandomNumberGenerator) -> void:
		if picture in ["duck", "lamp"]:
			return
		var info := Sprites.info(picture)
		var box: Rect2 = info["box"]
		var scale_: float = size / info["cell"]
		var bottom: float = (box.end.y - info["foot"].y) * scale_
		var left: float = (box.position.x - info["foot"].x) * scale_
		var right: float = (box.end.x - info["foot"].x) * scale_
		if picture.begins_with("tree"):
			left = -TREE_FOOT * size
			right = TREE_FOOT * size
			bottom += 0.025
		var is_building := StageLayout.DOORS.has(picture) or picture.begins_with("ch")
		var margin := 0.16 * size if is_building else 0.0
		var x := left + margin + rng.randf() * 0.1
		while x < right - margin:
			var tuft := rng.randi_range(0, TUFTS - 1) if is_building else rng.randi_range(0, 1)
			var half: float = Sprites.info("tuft_%d" % tuft)["box"].size.x / StageLayout.PICTURE_CELL / 2.0
			var before_door: bool = StageLayout.DOORS.has(picture) \
					and absf(x - StageLayout.DOORS[picture].x * size) < DOORSTEP * size + half
			if not before_door and rng.randf() < 0.75:
				grass.append(Vector3(x, bottom + rng.randf_range(-0.03, 0.02), tuft))
			x += rng.randf_range(0.2, 0.5)

	func _draw() -> void:
		if _texture != null:
			draw_texture_rect(_texture, Sprites.rect(picture, Vector2.ZERO, _cell, size), false)
		for blades in grass:
			if _tufts.is_empty():
				for i in TUFTS:
					_tufts.append(Sprites.texture("tuft_%d" % i))
			var foot := Vector2(blades.x, blades.y) * _cell
			draw_texture_rect(_tufts[int(blades.z)], Sprites.rect("tuft_%d" % int(blades.z), foot, _cell), false)


## The wooden boards of the path, back to front and left to right.
class Boards:
	extends Node2D

	## The left end of a row, which the pictures leave open. From the foot, in pixels of the pictures.
	const END := Rect2(-104, -83, 12, 163)
	const END_CORNER := 11.0
	const END_WOOD := Color("#D9A871")
	const END_LINE := Color(0.13, 0.14, 0.19, 0.7)

	var plan: Dictionary

	var _tiles: Array[Texture2D] = []

	func _draw() -> void:
		if _tiles.is_empty():
			for i in TILES:
				_tiles.append(Sprites.texture("tile_%d" % i))
		var path: Array[Vector2i] = plan.get("path", [] as Array[Vector2i])
		for cell in path:
			var foot := StageLayout.point(plan, cell, 0.0)
			if cell + Vector2i.LEFT not in path:
				_draw_end(foot, cell + Vector2i.UP in path, cell + Vector2i.DOWN in path)
			var tile := posmod(cell.x + 2 * cell.y + cell.x / 4, TILES)
			draw_texture_rect(_tiles[tile], Sprites.rect("tile_%d" % tile, foot, plan["cell"]), false)

	## Square where the row above or below goes on.
	func _draw_end(foot: Vector2, above: bool, below: bool) -> void:
		var scale_: float = plan["cell"] / StageLayout.PICTURE_CELL
		var line := PackedVector2Array([Vector2(END.end.x, END.position.y)])
		if above:
			line.append(END.position)
		else:
			_bend(line, END.position + Vector2.ONE * END_CORNER, PI * 1.5)
		if below:
			line.append(Vector2(END.position.x, END.end.y))
		else:
			_bend(line, Vector2(END.position.x, END.end.y) + Vector2(1, -1) * END_CORNER, PI)
		line.append(END.end)
		for i in line.size():
			line[i] = foot + line[i] * scale_
		draw_colored_polygon(line, END_WOOD)
		# No line between two rows.
		draw_polyline(line.slice(1 if above else 0, line.size() - (1 if below else 0)), END_LINE, maxf(1.0, 2.4 * scale_), true)

	func _bend(line: PackedVector2Array, middle: Vector2, from: float) -> void:
		for i in 7:
			line.append(middle + Vector2.from_angle(from - PI / 2.0 * i / 6.0) * END_CORNER)


## The shining rings on the goals.
class Ring:
	extends Node2D

	const COLOR := Color("#8065E2")
	const RADIUS := 0.37  # in cells
	const WIDTH := 0.07

	var plan: Dictionary
	var goals: Array[Vector2i] = []

	var _time: float
	var _glow := Node2D.new()

	func _init() -> void:
		add_child(_glow)
		_glow.show_behind_parent = true
		draw.connect(_glow.queue_redraw)
		_glow.draw.connect(_draw_glow)

	func _process(delta: float) -> void:
		_time += delta
		_glow.modulate.a = 0.5 - 0.5 * cos(_time * 2.4)

	func _draw() -> void:
		var edge := Color(COLOR.darkened(0.45), 0.6)
		_draw_rings(self, RADIUS, WIDTH + 0.014, edge)
		_draw_rings(self, RADIUS, WIDTH, COLOR)

	func _draw_glow() -> void:
		for i in 10:
			_draw_rings(_glow, RADIUS, WIDTH + 0.02 * (i + 1), Color(COLOR.lightened(0.25), 0.075))

	func _draw_rings(on: Node2D, radius: float, width: float, color: Color) -> void:
		for goal in goals:
			var cell: float = plan["cell"]
			on.draw_set_transform(StageLayout.point(plan, goal), 0.0, Vector2(1.0, StageLayout.TILT))
			on.draw_arc(Vector2.ZERO, radius * cell, 0.0, TAU, 73, color, width * cell, true)


## Two dotted lines on every board the robot has just left.
class Tracks:
	extends Node2D

	const COLOR := Color("#7A4B1C")
	const APART := 0.2  # each wheel from the middle, in cells
	const STEP := 0.119  # from dot to dot
	const DOT := 0.0387
	const FAR := 0.476  # from the middle of a board to its edge

	var plan: Dictionary
	var trail: Array = []  # Stage.trails(), each with "came": the direction in which the robot had come to "from"

	func _draw() -> void:
		for i in trail.size():
			var from: Vector2i = trail[i]["from"]
			var cell: float = plan["cell"]
			draw_set_transform(StageLayout.point(plan, Vector2(from) + Vector2(0, 0.06)), 0.0, Vector2(1.0, StageLayout.TILT))
			for dot in dots(trail[i]["came"], trail[i]["to"] - from):
				draw_circle(dot * cell, DOT * cell, Color(COLOR, trail[i]["alpha"]), true, -1.0, true)

	## From the middle of a board, in cells on the ground: where a robot that came in one direction and left in
	## the other has been. ZERO = it started here.
	static func dots(came: Vector2i, left: Vector2i) -> PackedVector2Array:
		var out := PackedVector2Array()
		var beside_out := Vector2(-left.y, left.x) * APART
		var beside_in := Vector2(-came.y, came.x) * APART
		var turns := came != Vector2i.ZERO and came != left and came != -left
		for side: float in [-1.0, 1.0]:
			var corner := side * (beside_out + beside_in if turns else beside_out)
			_line(out, corner, left)
			if came == Vector2i.ZERO:
				out.append(corner - Vector2(left) * STEP / 2.0)  # a robot has a back
			elif came != -left:
				_line(out, corner, -came)
		return out

	## Dots from here to the edge of the board.
	static func _line(out: PackedVector2Array, from: Vector2, way: Vector2) -> void:
		var length := FAR - from.dot(way)
		var count := roundi(length / STEP)
		for i in count:
			out.append(from + way * length * (i + 0.5) / count)
