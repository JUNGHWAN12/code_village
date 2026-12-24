extends RefCounted
## The village on the screen: what is on the boards, the wheel tracks, the lawn, the robots and the view that
## follows. Only the state is looked at, not the pictures.

const AREA := Rect2(664, 206, 905, 560)

var _world := GridWorld.new()
var _images: Dictionary = {}  # name -> Image


func run(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	var window := t.root.size
	t.root.size = Vector2i(1600, 900)
	var stage := Stage.new()
	stage.area = AREA
	t.root.add_child(stage)
	await test_items(t, stage)
	test_goal(t, stage)
	test_basket(t, stage)
	await test_goal_note(t, stage)
	test_trail(t, stage)
	await test_again(t, stage)
	await test_lawn(t, stage)
	await test_robots(t, stage)
	await test_follow(t, stage)
	await test_new_area(t, stage)
	await test_no_room(t, stage)
	await test_unfinished_levels(t, stage)
	stage.queue_free()
	t.root.size = window
	await t.process_frame
	t.done()


## Opens a level by the number players see, with map 1, 2, ...
func _open(stage: Stage, number: int, map: int = 1) -> void:
	var level: int = Levels.order()[number - 1]
	_world.load_level(Levels.for_map(Levels.ALL[level], map - 1))
	stage.show_map(_world, level, map - 1)


## {"apple": 2, ...}: the pictures of things to pick up.
func _shown(stage: Stage) -> Dictionary:
	var kinds := {}
	for toy: BoardParts.Toy in stage._items.values():
		kinds[toy.picture] = kinds.get(toy.picture, 0) + 1
	return kinds


func _nodes(node: Node) -> int:
	var count := 1
	for child in node.get_children(true):
		count += _nodes(child)
	return count


func _wait(t: SceneTree, seconds: float) -> void:
	await t.create_timer(seconds).timeout


func test_items(t: SceneTree, stage: Stage) -> void:
	_open(stage, 24)
	t._expect(_shown(stage) == {"apple": 2, "carrot": 2, "corn": 2}, "stage: level 24 has six things -> %s" % _shown(stage))
	var at := Vector2i(2, 1)
	t._expect(_world.apples.has(at), "stage: there is something at (2, 1)")
	var toy: BoardParts.Toy = stage._items[at]
	var there := toy.position
	t._expect(there == StageLayout.point(stage.plan, at), "stage: a thing lies in the middle of its board")
	stage.collect(at)
	stage.collect(Vector2i(0, 0))
	t._expect(stage._items.size() == 5 and not stage._items.has(at), "stage: collect() takes one away -> %d" % stage._items.size())
	var highest := there.y
	while is_instance_valid(toy) and not toy.is_queued_for_deletion():
		highest = minf(highest, toy.position.y)
		await t.process_frame
	t._expect(highest < there.y - 20.0, "stage: it jumps up on its way to the robot -> %.0f px" % (there.y - highest))
	stage.reset(_world)
	t._expect(_shown(stage) == {"apple": 2, "carrot": 2, "corn": 2}, "stage: reset() brings it back -> %s" % _shown(stage))

	stage.collect(at)
	stage.reset(_world)
	t._expect(stage._items.size() == 6 and stage._flying.get_children().all(func(n: Node) -> bool: return n.is_queued_for_deletion()),
			"stage: reset() while one is in the air")

	var cells: Array = _world.apples.keys()
	_world.apples.erase(cells[0])
	_world.apples.erase(cells[3])
	_world.robots[0] = cells[3]
	_world.dirs[0] = 2
	stage.trail(Vector2i(1, 1), Vector2i(2, 1))
	stage.sync(_world)
	t._expect(stage._items.size() == 4 and not stage._items.has(cells[0]) and not stage._items.has(cells[3]),
			"stage: sync() after a fast run -> %d things" % stage._items.size())
	t._expect(stage.robot(0).cell == Vector2(cells[3]) and stage.robot(0).direction == 2, "stage: sync() moves the robot")
	t._expect(stage.trails().is_empty(), "stage: a fast run leaves no tracks")
	_world.reset()


func test_goal(t: SceneTree, stage: Stage) -> void:
	_open(stage, 24)
	var flags := stage._things.get_children().filter(func(n: Node) -> bool: return n is BoardParts.Toy and n.picture == "flag")
	t._expect(flags.size() == 1 and flags[0].position == StageLayout.point(stage.plan, _world.goal), "stage: a flag on the goal")
	t._expect(stage._ring.goals == _world.goals, "stage: a ring on the goal")

	# A robot in the middle of the ring would hide the flag.
	var flag: BoardParts.Toy = flags[0]
	var robot := stage.robot(0)
	var goal := Vector2(_world.goal)
	robot.place(goal + Vector2.LEFT, 1)
	stage._make_way()
	t._expect(flag.position == StageLayout.point(stage.plan, goal), "stage: the flag stays while the robot is one cell away")
	robot.place(goal, 1)
	stage._make_way()
	var aside := flag.position - StageLayout.point(stage.plan, goal)
	var cell: float = stage.plan["cell"]
	t._expect(aside.x > 0.4 * cell and aside.y < 0.0, "stage: the flag goes aside for a robot, and behind it -> %s" % [aside / cell])
	stage.reset(_world)
	t._expect(flag.position == StageLayout.point(stage.plan, goal), "stage: and is back when the robot is gone")


func test_basket(t: SceneTree, stage: Stage) -> void:
	var with: Array = []
	for number in range(1, Levels.ALL.size() + 1):
		_open(stage, number)
		if _baskets(stage).size() == 1:
			with.append(number)
	t._expect(with == [1, 2], "stage: Marta's basket is on levels 1 and 2 only -> %s" % [with])

	# It belongs to the goal, but the goal, the flag and the board are seen whole.
	for area: Rect2 in [AREA, Rect2(664, 206, 905, 940), Rect2(664, 256, 905, 510)]:
		stage.area = area
		for number in [1, 2]:
			_open(stage, number)
			var basket: BoardParts.Toy = _baskets(stage)[0]
			var name := "level %d, %d px high" % [number, area.size.y]
			var cell: float = stage.plan["cell"]
			var goal := StageLayout.point(stage.plan, _world.goal)
			var home := basket.position
			var seen := _seen(basket)
			t._expect(area.encloses(seen) and seen.position.x - goal.x < 0.6 * cell and absf(seen.end.y - goal.y) < 0.6 * cell,
					"stage: the basket is right beside the goal, %s -> %s" % [name, (seen.position - goal) / cell])
			t._expect(_ring_covered(basket, goal, cell) == 0, "stage: it hides nothing of the ring, %s -> %d" % [name, _ring_covered(basket, goal, cell)])
			t._expect(_covered(basket, stage._flags[0]) == 0, "stage: nor of the flag, %s" % name)
			var on_board := 0
			for path_cell: Vector2i in stage.plan["path"]:
				var size := Vector2(cell, cell * StageLayout.TILT)
				var face := Rect2(StageLayout.point(stage.plan, path_cell) - size / 2.0, size)
				var both := Rect2i(face.intersection(seen))
				for y in range(both.position.y, both.end.y):
					for x in range(both.position.x, both.end.x):
						on_board += int(_is_on(basket, Vector2(x, y)))
			t._expect(on_board == 0, "stage: nor of the boards, %s -> %d pixels" % [name, on_board])
			stage.robot(0).place(Vector2(_world.goal), 1)
			stage._make_way()
			t._expect(basket.position == home and _covered(basket, stage._flags[0]) == 0, "stage: it stays when a robot comes, %s" % name)
			stage.reset(_world)
	stage.area = AREA


## How many places on the stroke of the ring, edge included, are under the toy.
func _ring_covered(toy: BoardParts.Toy, goal: Vector2, cell: float) -> int:
	var count := 0
	for i in 360:
		for across: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			var radius := BoardParts.Ring.RADIUS + across * (BoardParts.Ring.WIDTH + 0.014)
			count += int(_is_on(toy, goal + Vector2.from_angle(TAU * i / 360.0) * Vector2(1.0, StageLayout.TILT) * radius * cell))
	return count


func test_goal_note(t: SceneTree, stage: Stage) -> void:
	_open(stage, 1)
	t._expect(not stage._map_things.note.visible, "stage: no note unless it is asked for")
	var with: Array = []
	stage.goal_note = true
	for number in range(1, Levels.ALL.size() + 1):
		_open(stage, number)
		if stage._map_things.note.visible:
			with.append(number)
	t._expect(with == [1], "stage: \"여기가 목표예요\" on level 1 only -> %s" % [with])
	_open(stage, 1)
	var note: MapThings.Note = stage._map_things.note
	for area: Rect2 in [AREA, Rect2(664, 206, 905, 940), Rect2(664, 256, 905, 510)]:
		stage.area = area
		await t.process_frame
		await t.process_frame
		var drawn := note.box()
		t._expect(stage.plan["note"].encloses(drawn), "stage: the note stays where the layout keeps room -> %s in %s" % [drawn, stage.plan["note"]])
		var flag := _seen(stage._flags[0])
		t._expect(not flag.intersects(note.text_box()), "stage: the words are beside the flag, not behind it")
		t._expect(not note.arrow_box().intersects(_seen(_baskets(stage)[0])), "stage: the arrow and the basket do not touch")
		var tip: Vector2 = note.arrow()[-1]
		var goal := StageLayout.point(stage.plan, _world.goal)
		t._expect(tip.distance_to(goal) < 0.7 * stage.plan["cell"], "stage: the arrow ends at the goal -> %.2f cells" % (tip.distance_to(goal) / stage.plan["cell"]))
	stage.area = AREA
	await t.process_frame
	t._expect(Paper.contrast(Paper.PENCIL, MapThings.Note.UNDER) >= 4.5, "stage: the note can be read")
	stage.goal_note = false
	t._expect(not note.visible, "stage: the note goes away at once")
	_open(stage, 1)
	t._expect(not note.visible, "stage: and stays away")


func _baskets(stage: Stage) -> Array:
	return stage._things.get_children().filter(func(n: Node) -> bool: return n is BoardParts.Toy and n.picture == "basket" and not n.is_queued_for_deletion())


## The picture on the screen without its shadow.
func _seen(toy: BoardParts.Toy) -> Rect2:
	var info := Sprites.info(toy.picture)
	var scale: float = toy._cell * toy.size / info["cell"]
	return Rect2(toy.position + (info["box"].position - info["foot"]) * scale, info["box"].size * scale)


func _image(name: String) -> Image:
	if not _images.has(name):
		_images[name] = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/%s.png" % name))
	return _images[name]


## Whether the toy itself, not its shadow, is drawn at this place.
func _is_on(toy: BoardParts.Toy, place: Vector2) -> bool:
	var info := Sprites.info(toy.picture)
	var pixel := Vector2i(info["foot"] + (place - toy.position) * info["cell"] / (toy._cell * toy.size))
	return Rect2i(info["box"]).has_point(pixel) and _image(toy.picture).get_pixelv(pixel).a > 0.8


## How many pixels of the screen show `front` where `back` would be.
func _covered(front: BoardParts.Toy, back: BoardParts.Toy) -> int:
	var count := 0
	var both := Rect2i(_seen(front).intersection(_seen(back)))
	for y in range(both.position.y, both.end.y):
		for x in range(both.position.x, both.end.x):
			count += int(_is_on(front, Vector2(x, y)) and _is_on(back, Vector2(x, y)))
	return count


func test_trail(t: SceneTree, stage: Stage) -> void:
	_open(stage, 24)
	stage.trail(Vector2i(1, 1), Vector2i(2, 1))
	t._expect(stage.trails() == [{"from": Vector2i(1, 1), "to": Vector2i(2, 1), "alpha": 0.8}], "stage: one track -> %s" % [stage.trails()])
	for x in [2, 3, 4]:
		stage.trail(Vector2i(x, 1), Vector2i(x + 1, 1))
	var shades := stage.trails().map(func(track: Dictionary) -> float: return track["alpha"])
	t._expect(shades == [0.38, 0.58, 0.8], "stage: the last three tracks, the oldest faintest -> %s" % [shades])
	t._expect(stage.trails()[0]["from"] == Vector2i(2, 1) and stage.trails()[2]["to"] == Vector2i(5, 1), "stage: the oldest is gone")
	stage.reset(_world)
	t._expect(stage.trails().is_empty(), "stage: no tracks after reset()")
	stage.trail(Vector2i(1, 1), Vector2i(2, 1))
	stage.clear_trail()
	t._expect(stage.trails().is_empty(), "stage: clear_trail()")

	# Which way the robot came decides the shape of a track, also when the track before it is gone.
	for step: Array in [[1, 1, 2, 1], [2, 1, 2, 2], [2, 2, 2, 3], [2, 3, 3, 3]]:
		stage.trail(Vector2i(step[0], step[1]), Vector2i(step[2], step[3]))
	t._expect(_came(stage) == [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN], "stage: a corner stays a corner -> %s" % [_came(stage)])
	stage.clear_trail()
	stage.trail(Vector2i(1, 1), Vector2i(2, 1))
	for x in [5, 6, 7]:  # another robot
		stage.trail(Vector2i(x, 3), Vector2i(x + 1, 3))
	stage.trail(Vector2i(2, 1), Vector2i(2, 2))
	t._expect(_came(stage) == [Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.RIGHT], "stage: every robot has its own way -> %s" % [_came(stage)])
	stage.clear_trail()
	stage.trail(Vector2i(2, 1), Vector2i(2, 2))
	t._expect(_came(stage) == [Vector2i.ZERO], "stage: after clear_trail() it starts anew -> %s" % [_came(stage)])
	stage.clear_trail()

	# The dots stay on the board: the gap is 0.45 of a cell or less, the neighbor starts at 0.5.
	for path: Array in [[Vector2i.RIGHT, Vector2i.RIGHT], [Vector2i.RIGHT, Vector2i.UP], [Vector2i.UP, Vector2i.LEFT],
			[Vector2i.DOWN, Vector2i.UP], [Vector2i.ZERO, Vector2i.DOWN]]:
		var far := 0.0
		var dots: PackedVector2Array = BoardParts.Tracks.dots(path[0], path[1])
		for dot in dots:
			far = maxf(far, maxf(absf(dot.x), absf(dot.y)))
		t._expect(dots.size() >= 8 and far < 0.45, "stage: tracks %s stay on the board -> %.2f, %d dots" % [path, far, dots.size()])


func _came(stage: Stage) -> Array:
	return stage._tracks.trail.map(func(track: Dictionary) -> Variant: return track.get("came"))


func test_again(t: SceneTree, stage: Stage) -> void:
	_open(stage, 24)
	await t.process_frame
	var before := _nodes(stage)
	_open(stage, 24)
	await t.process_frame
	t._expect(_nodes(stage) == before, "stage: the same map again leaves nothing behind -> %d, %d nodes" % [before, _nodes(stage)])


func test_lawn(t: SceneTree, stage: Stage) -> void:
	_open(stage, 6)
	var lawn := stage._lawn
	var painted := lawn.paint_count
	stage.reset(_world)
	stage.sync(_world)
	t._expect(lawn.paint_count == painted, "stage: reset() and sync() do not paint the lawn again")
	t._expect(lawn.rect.encloses(AREA), "stage: the lawn fills the area -> %s" % lawn.rect)
	t._expect(lawn.size == Vector2i(lawn.rect.size), "stage: a pixel of the lawn is a pixel of the screen -> %s" % lawn.size)
	t._expect(lawn.render_target_update_mode == SubViewport.UPDATE_ONCE, "stage: the lawn is painted once")
	lawn.paint(stage.plan, AREA, 1.5)
	t._expect(absf(lawn.size.x - lawn.rect.size.x * 1.5) <= 1.0, "stage: a sharper lawn on a bigger screen -> %s" % lawn.size)
	await _test_lawn_coverage(t, stage)


## No bare paper shows inside the lawn outline (levels 8, 16, 30 hit the Compatibility polygon bug).
func _test_lawn_coverage(t: SceneTree, stage: Stage) -> void:
	var cases: Array = [
		[1, 1, Rect2(672, 206, 905, 560), 1.0],
		[8, 1, Rect2(672, 206, 905, 560), 1.0],
		[16, 1, Rect2(672, 206, 905, 560), 0.8],
		[30, 1, Rect2(672, 206, 905, 940), 1.0],
	]
	var lawn := stage._lawn
	for c: Array in cases:
		var number: int = c[0]
		var map_no: int = c[1]
		var base_area: Rect2 = c[2]
		var sc: float = c[3]
		var idx: int = Levels.order()[number - 1]
		var push := maxi(0, RequestPanel.request_lines(idx) - RequestPanel.LINES) * RequestPanel.LINE
		var area := Rect2(base_area.position + Vector2(0, push), base_area.size - Vector2(0, push))
		var plan := StageLayout.plan(Levels.maps(Levels.ALL[idx])[map_no - 1], Levels.chapter_of(idx), idx, map_no - 1, area)
		lawn.paint(plan, area, sc)
		if DisplayServer.get_name() != "headless":
			await t.process_frame
			await RenderingServer.frame_post_draw
			var img := lawn.get_texture().get_image()
			var low := _lawn_holes(lawn, img, sc)
			t._expect(low == 0, "stage: level %d map %d (scale %.1f) has no bare paper inside lawn -> %d px" % [number, map_no, sc, low])
		else:
			var tri := Geometry2D.triangulate_polygon(lawn._coast)
			t._expect(tri.size() == (lawn._coast.size() - 2) * 3,
					"stage: level %d map %d coast triangulates whole polygon" % [number, map_no])
	_open(stage, 6)


static func _lawn_holes(lawn: Lawn, img: Image, sc: float) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var margin := int(ceilf(6.0 * sc))
	var low := 0
	for y in h:
		var row_off := y * w * 4
		var fx := -1
		var lx := -1
		for x in w:
			if data[row_off + x * 4 + 3] >= 200:
				fx = x
				break
		if fx < 0:
			continue
		for x in range(w - 1, fx - 1, -1):
			if data[row_off + x * 4 + 3] >= 200:
				lx = x
				break
		for x in range(fx + margin, lx - margin):
			if data[row_off + x * 4 + 3] < 242:
				var p := lawn.rect.position + Vector2(x + 0.5, y + 0.5) / sc
				if lawn._is_inside(p) and lawn._to_edge(p) >= 6.0:
					low += 1
	return low


func test_robots(t: SceneTree, stage: Stage) -> void:
	stage.skin = Color.CORNFLOWER_BLUE
	_open(stage, 3)
	var first := stage.robot(0)
	t._expect(first.cell == Vector2(_world.robots[0]) and first.direction == _world.dirs[0], "stage: the robot stands at the start")
	t._expect(_color(first) == Color.CORNFLOWER_BLUE and not first._tag.visible, "stage: a lone robot wears the skin, no name")
	_open(stage, 39, 3)
	var count := _world.robot_count()
	var looks: Array = []
	for i in count:
		looks.append([stage.robot(i)._tag.text, _color(stage.robot(i))])
	var expected: Array = []
	for i in count:
		expected.append([CodeInterpreter.ROBOT_NAMES[i], Stage.ROBOT_COLORS[i]])
	t._expect(count == 4 and looks == expected, "stage: several robots wear their names -> %s" % [looks])
	t._expect(stage.robot(0) == first, "stage: robots are used again")
	var named := stage.robot(1)
	var beside := named._tag.global_position - named.global_position
	named.place(named.cell + Vector2.RIGHT, 1)
	t._expect(named._tag.get_parent() == stage._names and named._tag.global_position.is_equal_approx(named.global_position + beside)
			and absf(beside.x + named._tag.size.x / 2) <= 1.0, "stage: the name goes along with its robot, over all of them")
	stage.skin = Color.PINK
	t._expect(_color(first) == Stage.ROBOT_COLORS[0], "stage: a new skin does not touch named robots")
	var last := stage.robot(count - 1)
	last.move_to(last.cell + Vector2.LEFT, 5.0)
	_open(stage, 3)
	t._expect(_color(first) == Color.PINK and not first._tag.visible, "stage: alone again, with the skin")
	t._expect(not last.visible and not last._tag.visible and last._tween == null, "stage: the others wait out of sight, standing still")
	_open(stage, 39, 3)
	t._expect(last.visible and stage.robot(count - 1) == last and last.cell == Vector2(_world.robots[count - 1]), "stage: and come back")
	await t.process_frame


func _color(robot: RobotView) -> Color:
	return robot._body.material.get_shader_parameter("tint")


func test_follow(t: SceneTree, stage: Stage) -> void:
	_open(stage, 3)
	t._expect(stage._shift == 0.0, "stage: a normal village stands still")
	t._expect(stage._frame.position.y <= AREA.position.y - StageLayout.ROOF_OVER - 0.3 * StageLayout.BIGGEST_CELL, "stage: roofs and hops are not cut off")
	_open(stage, 41, 3)
	t._expect(stage.plan["follow"] and stage._shift == 0.0, "stage: a wide village starts at its left end -> %.0f" % stage._shift)
	var robot := stage.robot(0)
	var row: float = robot.cell.y
	robot.place(Vector2(12, row), 1)
	await t.process_frame
	var on_screen := robot.position.x + stage._shift
	t._expect(absf(on_screen - AREA.get_center().x) < 1.0, "stage: the robot in the middle of the screen -> %.0f" % on_screen)
	t._expect(robot.position == StageLayout.point(stage.plan, Vector2(12, row)), "stage: the robot's own place is as planned")
	robot.place(Vector2(stage.plan["box"].end.x - 1, row), 1)
	await t.process_frame
	var end: float = stage._lawn.rect.end.x + stage._shift
	t._expect(end >= AREA.end.x and end < AREA.end.x + 60.0, "stage: the view stops at the right end -> %.0f" % end)
	stage.reset(_world)
	await t.process_frame
	t._expect(stage._shift == 0.0, "stage: and goes back with the robot")


func test_new_area(t: SceneTree, stage: Stage) -> void:
	_open(stage, 24)
	stage.collect(Vector2i(2, 1))
	var in_air: BoardParts.Toy = stage._flying.get_child(-1)
	stage.trail(Vector2i(1, 1), Vector2i(2, 1))
	stage.robot(0).place(Vector2(2, 1), 1)
	var painted := stage._lawn.paint_count
	var bigger := Rect2(664, 206, 700, 760)
	stage.area = bigger
	stage.area = bigger
	await t.process_frame
	await t.process_frame
	t._expect(is_instance_valid(in_air) and in_air._cell == stage.plan["cell"], "stage: a thing in the air gets the new size")
	t._expect(stage._lawn.paint_count == painted + 1 and stage._lawn.rect.encloses(bigger), "stage: a new window size paints the lawn once")
	t._expect(stage._items.size() == 5 and stage.trails().size() == 1, "stage: and keeps what was picked and the tracks")
	var right := true
	for cell: Vector2i in stage._items:
		right = right and stage._items[cell].position == StageLayout.point(stage.plan, cell)
	t._expect(right and stage.robot(0).position == StageLayout.point(stage.plan, Vector2(2, 1)), "stage: everything moves along")
	t._expect(stage.villager.position == StageLayout.point(stage.plan, stage.plan["villager"], 0.0), "stage: the villager too")
	painted = stage._lawn.paint_count
	stage.area = AREA
	_open(stage, 24)
	await t.process_frame
	await t.process_frame
	t._expect(stage._lawn.paint_count == painted + 1, "stage: a new size together with a new map paints once")

	t.root.size = Vector2i(1920, 1080)
	await t.process_frame
	await t.process_frame
	t._expect(absf(stage._lawn.size.x - stage._lawn.rect.size.x * 1.2) <= 1.0 and absf(stage._ground.scale.x * 1.2 - 1.0) < 0.001,
			"stage: a bigger window gets a sharper lawn -> %s" % stage._lawn.size)
	t.root.size = Vector2i(1600, 900)
	await t.process_frame


## A window can be so small that nothing is left for the village.
func test_no_room(t: SceneTree, stage: Stage) -> void:
	_open(stage, 24)
	var painted := stage._lawn.paint_count
	for size: Vector2 in [Vector2.ZERO, Vector2(10, 10), Vector2(-50, 560), Vector2(905, 60)]:
		stage.area = Rect2(AREA.position, size)
		await t.process_frame
		await t.process_frame
		t._expect(stage._lawn.paint_count == painted and not stage._frame.visible, "stage: no village in %s" % size)
	_open(stage, 3)
	stage.robot(0).move_to(stage.robot(0).cell + Vector2.RIGHT, 0.05)
	stage.trail(Vector2i(1, 1), Vector2i(2, 1))
	await _wait(t, 0.1)
	t._expect(stage._lawn.paint_count == painted and stage._items.size() == _world.apple_total, "stage: a map opens out of sight")
	stage.area = AREA
	await t.process_frame
	await t.process_frame
	t._expect(stage._lawn.paint_count == painted + 1 and stage._frame.visible and stage._lawn.rect.encloses(AREA)
			and stage.robot(0).position == StageLayout.point(stage.plan, stage.robot(0).cell), "stage: and is there when there is room")
	stage.area = Rect2(AREA.position, Stage.SMALLEST_AREA)
	await t.process_frame
	await t.process_frame
	t._expect(stage._lawn.paint_count == painted + 2 and stage._frame.visible, "stage: the smallest village")
	stage.area = AREA
	await t.process_frame


## Things that come in a later stage of the plan (doors, horses, fog, some pictures) are left out without an error.
func test_unfinished_levels(t: SceneTree, stage: Stage) -> void:
	for pair: Array in [[1, 1], [9, 1], [16, 1], [21, 1], [28, 1], [31, 1], [32, 1], [39, 1], [43, 1], [46, 1], [41, 2]]:
		_open(stage, pair[0], pair[1])
		await t.process_frame
		t._expect(stage._items.size() == _world.apple_total and stage.robot(0).cell == Vector2(_world.robots[0])
				and stage.villager.who == Dialogue.LEVELS[Levels.order()[pair[0] - 1]]["who"], "stage: level %d map %d opens" % pair)
