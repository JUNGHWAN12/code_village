extends RefCounted
## The robot and the villagers: where they stand, where they look, and that every movement ends cleanly.

const TILE := Vector2(100, 76.6)
## The smallest cell, the one of maps that scroll, one in between and the biggest.
const CELLS: Array[float] = [StageLayout.SMALLEST_CELL, StageLayout.FOLLOW_CELL, 84.0, StageLayout.BIGGEST_CELL]

var _done: Array[String] = []


func run(t: SceneTree) -> void:
	# The pictures load in the background; here the frames are counted, so wait for them.
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)
	test_frames(t)
	test_face_text(t)
	await test_place(t)
	await test_turn(t)
	await test_movements(t)
	await test_celebrate(t)
	await test_interrupted(t)
	await test_removed(t)
	await test_faces(t)
	test_letters(t)
	test_tint(t)
	await test_villager(t)
	t.done()


func _robot(t: SceneTree) -> RobotView:
	var robot := RobotView.new()
	robot.cell_size = 100.0
	robot.to_screen = func(cell: Vector2) -> Vector2: return cell * TILE
	t.root.add_child(robot)
	robot.place(Vector2(2, 1), 0)
	return robot


## Runs a movement in steps of 1/60 s, however slow this computer is, and calls `look` while it runs.
## Returns the seconds it took.
func _watch(robot: RobotView, movement: Callable, look: Callable) -> float:
	var over := [false]
	_follow(movement, func() -> void: over[0] = true)
	look.call()
	robot._tween.pause()
	var steps := 0
	while not over[0] and steps < 600:
		robot._tween.custom_step(1.0 / 60.0)
		steps += 1
		if not over[0]:
			look.call()
	return steps / 60.0


func _follow(movement: Callable, then: Callable) -> void:
	await movement.call()
	then.call()


func _note(movement: Callable, name: String) -> void:
	await movement.call()
	_done.append(name)


## "" when the robot stands still on `cell`, otherwise what is off.
func _off(robot: RobotView, cell: Vector2) -> String:
	var wrong: Array[String] = []
	if robot.position != cell * TILE:
		wrong.append("at %s" % robot.position)
	if robot._toy.transform != Transform2D(0.0, Vector2(0, robot._toy_y())):
		wrong.append("toy %s" % robot._toy.transform)
	if robot._head.transform != Transform2D(0.0, robot._neck()):
		wrong.append("head %s" % robot._head.transform)
	if robot.angle != robot.direction * 90.0:
		wrong.append("angle %s" % robot.angle)
	if robot._tween != null and robot._tween.is_valid():
		wrong.append("still moving")
	return ", ".join(wrong)


func _running(t: SceneTree) -> int:
	return t.get_processed_tweens().filter(func(tween: Tween) -> bool: return tween.is_valid()).size()


func _shown(robot: RobotView) -> String:
	return robot._body.texture.resource_path.get_file().get_basename()


func _shown_arrow(robot: RobotView) -> String:
	return robot._arrow.texture.resource_path.get_file().get_basename()


func test_frames(t: SceneTree) -> void:
	for pair in [[0, "000"], [97, "090"], [98, "105"], [-90, "270"], [359, "000"], [450, "090"]]:
		var got := RobotView.frame_for(pair[0])
		t._expect(got == pair[1], "actors: frame for %d degrees -> %s" % [pair[0], got])


func test_face_text(t: SceneTree) -> void:
	for pair in [[true, "참"], [false, "거짓"], [7, "7"], [0, "0"], [-5, "-5"], [999, "999"], [-999, "-999"], [1234, ""],
			[-1000, ""], ["a", ""], [7.0, ""], [null, ""], [[1], ""]]:
		var got := RobotView.face_text(pair[0])
		t._expect(got == pair[1], "actors: face for %s -> '%s'" % [pair[0], got])


func test_place(t: SceneTree) -> void:
	var robot := _robot(t)
	robot.place(Vector2(2, 1), 1)
	t._expect(_off(robot, Vector2(2, 1)) == "" and _shown(robot) == "robot_090" and _shown_arrow(robot) == "arrow_090",
			"actors: place() -> %s %s" % [_shown(robot), _off(robot, Vector2(2, 1))])
	_note(robot.move_to.bind(Vector2(5, 1), 0.3), "move")
	await t.process_frame
	await t.process_frame
	robot.place(Vector2(1, 3), 2)
	for i in 5:
		await t.process_frame
	t._expect(_off(robot, Vector2(1, 3)) == "" and _shown(robot) == "robot_180", "actors: place() during a move stays -> %s" % _off(robot, Vector2(1, 3)))

	robot.cell_size = 50.0
	robot.to_screen = func(cell: Vector2) -> Vector2: return cell * TILE / 2 + Vector2(7, 9)
	robot.refresh()
	t._expect(robot.position == Vector2(1, 3) * TILE / 2 + Vector2(7, 9), "actors: refresh() keeps the cell -> %s" % robot.position)
	var wide: float = robot._body.scale.x * Sprites.info("robot_090")["w"]
	t._expect(is_equal_approx(wide, Sprites.rect("robot_090", Vector2.ZERO, 50.0, 1.16).size.x), "actors: refresh() sizes the pictures -> %.1f" % wide)

	# A new window size in the middle of a move must not send the robot elsewhere.
	_note(robot.move_to.bind(Vector2(2, 3), 0.5), "resized")
	while robot._at.x < 1.2:
		await t.process_frame
	robot.cell_size = 100.0
	robot.to_screen = func(cell: Vector2) -> Vector2: return cell * TILE
	robot.refresh()
	t._expect(robot._at.x < 1.95 and robot.position.is_equal_approx(robot._at * TILE) and robot._toy.position.y < robot._toy_y(),
			"actors: resized between two cells -> cell %s at %s" % [robot._at, robot.position])
	while not "resized" in _done:
		await t.process_frame
	t._expect(_off(robot, Vector2(2, 3)) == "", "actors: resized during a move -> %s" % _off(robot, Vector2(2, 3)))
	robot.queue_free()


func test_turn(t: SceneTree) -> void:
	var robot := _robot(t)
	await robot.turn(-1, 0.05)
	t._expect(robot.direction == 3 and _shown(robot) == "robot_270" and _shown_arrow(robot) == "arrow_270",
			"actors: left from north -> %d %s" % [robot.direction, _shown(robot)])
	var angles: Array[float] = []
	var tilts: Array[float] = []
	_watch(robot, robot.turn.bind(1, 0.2), func() -> void:
		angles.append(robot.angle)
		tilts.append(robot._head.rotation_degrees))
	var grows := angles.size() > 3 and angles[0] >= 270.0 and angles[-1] <= 360.0
	for i in range(1, angles.size()):
		grows = grows and angles[i] >= angles[i - 1]
	t._expect(grows and angles[-1] > 300.0, "actors: west to north goes up from 270 to 360 -> %s" % [angles])
	t._expect(tilts.max() > 3.0 and tilts.max() <= 6.0 and tilts.min() >= 0.0, "actors: the head tilts to the side of the turn -> %.1f" % tilts.max())
	t._expect(robot.direction == 0 and _off(robot, Vector2(2, 1)) == "", "actors: west to north ends -> %d %s" % [robot.direction, _off(robot, Vector2(2, 1))])
	for i in 4:
		await robot.turn(1, 0.02)
	t._expect(robot.direction == 0 and _shown(robot) == "robot_000", "actors: four turns to the right -> %s" % _shown(robot))
	robot.queue_free()


func test_movements(t: SceneTree) -> void:
	var robot := _robot(t)
	robot.place(Vector2(2, 1), 1)
	for movement: Array in [["move_to", Vector2(3, 1), 0.05], ["bump", 0.05], ["pick_up", 0.05], ["shrug", 0.05], ["blink", 0.05]]:
		await robot.callv(movement[0], movement.slice(1))
		t._expect(_off(robot, Vector2(3, 1)) == "", "actors: %s ends in place -> %s" % [movement[0], _off(robot, Vector2(3, 1))])
	await robot.move_to(Vector2(4, 1), 0.0)
	t._expect(_off(robot, Vector2(4, 1)) == "", "actors: a move without time -> %s" % _off(robot, Vector2(4, 1)))

	var hops: Array[float] = []
	var shadows: Array[float] = []
	_watch(robot, robot.move_to.bind(Vector2(3, 1), 0.3), func() -> void:
		hops.append(robot._toy_y() - robot._toy.position.y)
		shadows.append(robot._shadow.position.y))
	t._expect(robot._air_shadow.modulate.a == 0.0 and robot._shadow.material.get_shader_parameter("strength") == 1.0,
			"actors: at rest only the shadow of the picture")
	t._expect(hops.max() > 5.0 and hops.max() <= 7.01, "actors: the hop is 7%% of a cell -> %.2f px of 100" % hops.max())
	t._expect(shadows.max() == 0.0 and shadows.min() == 0.0, "actors: the shadow stays on the ground")

	var xs: Array[float] = []
	_watch(robot, robot.bump.bind(0.2), func() -> void: xs.append(robot.position.x))
	t._expect(xs.max() > 305.0 and xs.max() < 350.0, "actors: bump() goes ahead, not into the next cell -> %.0f" % xs.max())
	robot.queue_free()

	var alone := RobotView.new()
	alone.place(Vector2.ZERO, 0)
	await alone.move_to(Vector2(1, 0), 0.5)
	t._expect(alone.cell == Vector2(1, 0), "actors: outside the tree a move is done at once")
	alone.free()


func test_celebrate(t: SceneTree) -> void:
	var robot := _robot(t)
	robot.place(Vector2(2, 1), 1)
	var arrows := {}
	var bodies := {}
	var heights: Array[float] = []
	var cut_out := [0]  # frames high in the air that still show the shadow with the wheels cut out
	var took := _watch(robot, robot.celebrate, func() -> void:
		arrows[_shown_arrow(robot)] = true
		bodies[_shown(robot)] = true
		heights.append(robot._toy_y() - robot._toy.position.y)
		if heights[-1] > 10.0 and (robot._shadow.material.get_shader_parameter("strength") > 0.0 or robot._air_shadow.modulate.a < 0.6):
			cut_out[0] += 1)
	t._expect(cut_out[0] == 0, "actors: one soft shadow in the air -> %d frames without" % cut_out[0])
	var hops := 0
	for i in range(1, heights.size() - 1):
		if heights[i] > 5.0 and heights[i] >= heights[i - 1] and heights[i] > heights[i + 1]:
			hops += 1
	t._expect(absf(took - 1.2) < 0.03, "actors: celebrate() takes 1.2 s -> %.2f" % took)
	t._expect(hops == 2, "actors: two hops -> %d" % hops)
	t._expect(arrows.size() >= 20 and bodies.size() == 1, "actors: only the arrow goes round -> %d arrows, %d bodies" % [arrows.size(), bodies.size()])
	t._expect(_off(robot, Vector2(2, 1)) == "" and _shown_arrow(robot) == "arrow_090", "actors: celebrate() ends in place -> %s" % _off(robot, Vector2(2, 1)))
	robot.queue_free()


func test_interrupted(t: SceneTree) -> void:
	_done.clear()
	var robot := _robot(t)
	robot.place(Vector2(2, 1), 1)
	var before := _running(t)
	_note(robot.move_to.bind(Vector2(3, 1), 5.0), "move")
	await t.process_frame
	_note(robot.turn.bind(1, 5.0), "turn")
	t._expect(_done == ["move"], "actors: a new command lets go of the older one -> %s" % [_done])
	_note(robot.bump.bind(5.0), "bump")
	_note(robot.pick_up.bind(5.0), "pick")
	_note(robot.shrug.bind(5.0), "shrug")
	_note(robot.blink.bind(5.0), "blink")
	_note(robot.celebrate, "celebrate")
	await t.process_frame
	t._expect(_running(t) - before == 1, "actors: only the last movement runs -> %d" % (_running(t) - before))
	await robot.turn(1, 0.02)
	t._expect(_done == ["move", "turn", "bump", "pick", "shrug", "blink", "celebrate"], "actors: every await comes back -> %s" % [_done])
	t._expect(robot.direction == 3 and _off(robot, Vector2(3, 1)) == "", "actors: cut movements still count -> %d %s" % [robot.direction, _off(robot, Vector2(3, 1))])
	t._expect(_running(t) == before, "actors: no tween is left")

	# The one who waited for the older command answers with a command of its own.
	_done.clear()
	_note(func() -> void:
		await robot.move_to(Vector2(4, 1), 5.0)
		await robot.move_to(Vector2(5, 1), 0.02), "older")
	_note(robot.turn.bind(1, 5.0), "newer")
	for i in 30:
		await t.process_frame
	t._expect(_done.size() == 2 and _off(robot, Vector2(5, 1)) == "", "actors: a command from inside the hand-over -> %s %s" % [_done, _off(robot, Vector2(5, 1))])
	robot.queue_free()


func test_removed(t: SceneTree) -> void:
	_done.clear()
	var robot := _robot(t)
	_note(robot.move_to.bind(Vector2(3, 1), 5.0), "removed")
	await t.process_frame
	t.root.remove_child(robot)
	t._expect(_done == ["removed"] and robot.position == Vector2(3, 1) * TILE, "actors: taken off the board during a move -> %s" % [_done])
	t.root.add_child(robot)
	_note(robot.move_to.bind(Vector2(4, 1), 5.0), "freed")
	await t.process_frame
	robot.queue_free()
	await t.process_frame
	await t.process_frame
	t._expect(_done == ["removed", "freed"] and not is_instance_valid(robot), "actors: freed during a move -> %s" % [_done])


func test_faces(t: SceneTree) -> void:
	var robot := _robot(t)
	var seen: Array = []
	robot.face_changed.connect(func(kind: String, text: String) -> void: seen.append([kind, text]))
	robot.show_face("idle")
	robot.show_face("text", "참")
	robot.show_face("text", "참")
	robot.show_face("text", "거짓")
	robot.show_face("text", RobotView.face_text(1234))
	robot.show_face("idle", "참")
	t._expect(seen == [["text", "참"], ["text", "거짓"], ["idle", ""]], "actors: face_changed only on changes -> %s" % [seen])
	seen.clear()
	robot.show_face("text", "3")
	await robot.move_to(Vector2(3, 1), 0.02)
	t._expect(seen == [["text", "3"]], "actors: a value stays on the face while moving -> %s" % [seen])
	seen.clear()
	await robot.bump(0.02)
	await robot.bump(0.02)
	await robot.move_to(Vector2(2, 1), 0.02)
	t._expect(seen == [["error", ""], ["idle", ""]], "actors: a bump shows, the next move clears it -> %s" % [seen])
	seen.clear()
	var open: Array[float] = []
	_watch(robot, robot.blink.bind(0.4), func() -> void: open.append(robot._face.open))
	t._expect(seen.is_empty() and open.min() < 0.3 and robot._face.open == 1.0, "actors: blink() closes the eyes and opens them -> %.2f" % open.min())
	robot.show_face("happy")
	robot.place(Vector2.ZERO, 0)
	t._expect(robot.face_kind == "idle", "actors: place() starts with the normal look")
	robot.queue_free()


## No letter under 16 px, and all of them inside the screen or on the tag.
func test_letters(t: SceneTree) -> void:
	var robot := RobotView.new()
	for size in CELLS:
		robot.cell_size = size
		var wrong: Array = []
		for text in ["참", "거짓", "7", "100", "888", "-999"]:
			robot.show_face("text", text)
			robot.refresh()
			var box: Vector2 = robot._face.text_box()
			var screen: Vector2 = robot._face.size
			if robot._face.font_size() < 16 or box.x > screen.x * 0.96 or box.y > screen.y:
				wrong.append([text, robot._face.font_size(), box, screen])
		t._expect(wrong.is_empty(), "actors: face letters at %.0f px cells %s" % [size, wrong])
		robot.set_name_tag("주황")
		robot.refresh()
		var letters: int = robot._tag.get_theme_font_size("font_size")
		t._expect(letters >= 16 and robot._tag.visible, "actors: name tag letters at %.0f px cells -> %d" % [size, letters])
		var middle: float = robot._tag.position.x + robot._tag.size.x / 2
		t._expect(absf(middle) < 1.0 and robot._tag.size.x < size * 0.9, "actors: the tag is under the robot -> %.1f, %.0f wide" % [middle, robot._tag.size.x])
	var paper: StyleBoxFlat = robot._tag.get_theme_stylebox("normal")
	t._expect(paper.shadow_size == 0, "actors: the name tag is flat paper")
	var contrast := Paper.contrast(paper.bg_color, robot._tag.get_theme_color("font_color"))
	t._expect(contrast >= 4.5 and paper.bg_color.a == 1.0, "actors: name tag contrast -> %.1f" % contrast)
	t._expect(robot._tag.get_theme_font("font") == Paper.font("title"), "actors: name tag font")
	robot.set_name_tag("")
	t._expect(not robot._tag.visible, "actors: no name, no tag")
	robot.queue_free()


func test_tint(t: SceneTree) -> void:
	var a := RobotView.new()
	var b := RobotView.new()
	a.set_color(Color.RED)
	b.set_color(Color.BLUE)
	var colors: Array = []
	for part: Sprite2D in [a._body, a._skull, b._body, b._skull]:
		colors.append((part.material as ShaderMaterial).get_shader_parameter("tint"))
	t._expect(colors == [Color.RED, Color.RED, Color.BLUE, Color.BLUE], "actors: each robot has its own color -> %s" % [colors])
	a.place(Vector2.ZERO, 1)
	var mask: Texture2D = (a._body.material as ShaderMaterial).get_shader_parameter("mask")
	t._expect(mask.resource_path.get_file() == "robot_090_m.png", "actors: the mask turns with the body -> %s" % mask.resource_path.get_file())
	a.free()
	b.free()


func test_villager(t: SceneTree) -> void:
	var olga := VillagerView.new()
	olga.cell_size = 96.0
	olga.setup("olga")
	t.root.add_child(olga)
	var seen: Array = []
	olga.mood_changed.connect(func(kind: String) -> void: seen.append(kind))
	for kind in ["idle", "talk", "talk", "happy", "worry", "worry", "idle"]:
		olga.mood(kind)
	t._expect(seen == ["talk", "happy", "worry", "idle"], "actors: mood_changed only on changes -> %s" % [seen])
	seen.clear()

	var idle := await _range(t, olga, 0.5)
	var picture: Texture2D = olga._toy.texture
	olga.talk(true)
	var talk := await _range(t, olga, 1.0)
	t._expect(seen.is_empty() and olga._toy.texture == picture, "actors: talking changes no picture")
	t._expect(talk["low"] < idle["low"] - 0.01 and talk["low"] > 0.9, "actors: a gentle nod -> %.3f, still %.3f" % [talk["low"], idle["low"]])
	olga.talk(false)
	olga.mood("happy")
	var happy := await _range(t, olga, 1.0)
	t._expect(happy["high"] > 5.0 and idle["high"] < 0.5, "actors: hops when happy -> %.1f px, still %.1f px" % [happy["high"], idle["high"]])
	t._expect(olga._shadow.position == Vector2.ZERO, "actors: the villager's shadow stays on the ground")
	t._expect(happy["cut_out"] == 0 and idle["cut_out"] == 0, "actors: one soft shadow under a hopping villager -> %d frames without" % happy["cut_out"])
	olga.mood("worry")
	await _range(t, olga, 0.5)
	var worry := await _range(t, olga, 0.5)
	t._expect(worry["tilt"] > 2.0 and idle["tilt"] < 2.0, "actors: head on one side when worried -> %.1f degrees, still %.1f" % [worry["tilt"], idle["tilt"]])
	olga.setup("ivan")
	t._expect(seen == ["happy", "worry", "idle"] and olga._toy.texture.resource_path.ends_with("/ivan.png"), "actors: a new villager starts calm -> %s" % [seen])
	olga.setup("vlad")
	t._expect(olga._toy.texture == null, "actors: a villager without a picture yet")
	olga.free()


## What a villager does for a while: the lowest height (1 = full), the highest hop in px, the biggest lean in degrees,
## and the frames with the wrong shadow: the picture's in the air, or the soft one on the ground.
func _range(t: SceneTree, villager: VillagerView, seconds: float) -> Dictionary:
	var out := {"low": 1.0, "high": 0.0, "tilt": 0.0, "cut_out": 0}
	var until := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < until:
		await t.process_frame
		out["low"] = minf(out["low"], villager._toy.transform.y.length() / villager._shadow.scale.y)
		out["high"] = maxf(out["high"], -villager._toy.position.y)
		out["tilt"] = maxf(out["tilt"], absf(villager._toy.rotation_degrees))
		var strength: float = villager._shadow.material.get_shader_parameter("strength")
		var soft := villager._air_shadow.modulate.a
		if (villager._lift > 0.11 and (strength > 0.0 or soft < 0.6)) or (villager._lift < 0.001 and (strength < 0.99 or soft > 0.01)):
			out["cut_out"] += 1
	return out
