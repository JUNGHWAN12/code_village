class_name DemoBoard
extends Control
## A paper path for one example. The same host plays value-only programs with the path hidden.

signal line_changed(line: int)
signal values_changed(state: Dictionary)
signal printed(text: String)
signal finished

const STEP := 0.7
const BETWEEN := 0.9
const HEADING := 26.0
const CELL := 64.0
const VERTICAL_ROOM := 1.8  # in cells, for the arrow above the path and the edge below

var skin: Color = RobotView.COLOR
var _label := ""
var _world: GridWorld
var _plan := {}
var _robots: Array[RobotView] = []
var _clock := Timer.new()
var _host: DemoHost
var _interpreter: CodeInterpreter


class DemoHost extends WorldHost:
	var board: DemoBoard
	var header := -1
	var output := ""

	func is_stop_requested() -> bool:
		return board._host != self or board.is_queued_for_deletion()

	## repeat and for have no show_step. Hold their line until the next awaited command.
	func highlight_line(line: int) -> void:
		header = line

	func show_step(line: int, _text: String, _value: Variant) -> void:
		header = -1
		await board._step(self, line)

	func print_line(text: String) -> void:
		output = text

	func show_header() -> void:
		if header >= 0:
			await board._step(self, header)
			header = -1

	func run_command(name: String, line: int, robot: int = 0, args: Array = []) -> String:
		await show_header()
		if is_stop_requested():
			return ""
		var message := super(name, line, robot, args)
		var view := board._robots[robot]
		match name:
			"move": view.move_to(world.robots[robot], STEP)
			"turn_left": view.turn(-1, STEP)
			"turn_right": view.turn(1, STEP)
			"pick": view.pick_up(STEP)
		board.queue_redraw()
		await board._step(self, line)
		return message


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(290, 128)
	_clock.one_shot = true
	add_child(_clock)
	resized.connect(_fit)


func _exit_tree() -> void:
	stop()


func show_example(label: String) -> void:
	stop()
	_label = label
	_load_map(0)


func play() -> void:
	if _host != null or not is_inside_tree() or is_queued_for_deletion():
		return
	var example := CommandHelp.page(_label)
	if example.is_empty():
		return
	var program: Array = CodeInterpreter.new().parse(example.code).program
	var maps: int = example.get("maps", [[]]).size()
	for i in maps:
		_load_map(i)
		var host := DemoHost.new(_world)
		host.board = self
		_host = host
		_interpreter = CodeInterpreter.new()
		await _interpreter.run(program, host)
		if host.is_stop_requested():
			return
		await host.show_header()
		if host.is_stop_requested():
			return
		# print_line is synchronous. Both examples print on the last line.
		if host.output != "":
			printed.emit(host.output)
			await _step(host, example.code.count("\n"))
			if host.is_stop_requested():
				return
		if i + 1 < maps:
			await _pause(BETWEEN)
			if host.is_stop_requested():
				return
	var last := _host
	line_changed.emit(-1)
	if not last.is_stop_requested():
		_host = null
		_interpreter = null
		finished.emit()


func _step(host: DemoHost, line: int) -> void:
	if host.is_stop_requested():
		return
	line_changed.emit(line)
	if host.is_stop_requested():
		return
	values_changed.emit(_interpreter.visible_values())
	if not host.is_stop_requested():
		await _pause(STEP)


func _pause(seconds: float) -> void:
	_clock.start(seconds)
	await _clock.timeout


## Invalidate the host first: ending a wait resumes the interpreter here, even on tree exit.
func stop() -> void:
	_host = null
	_interpreter = null
	for robot in _robots:
		robot.place(robot.cell, robot.direction)
	if not _clock.is_stopped():
		_clock.stop()
		_clock.timeout.emit()


func _load_map(index: int) -> void:
	_world = CommandHelp.world(_label, index)
	visible = CommandHelp.page(_label).has("maps")
	var count := _world.robot_count() if visible else 0
	while _robots.size() < count:
		var view := RobotView.new()
		add_child(view)
		_robots.append(view)
	for i in _robots.size():
		var robot := _robots[i]
		robot.visible = i < count
		if robot.visible:
			robot.set_color(skin if count == 1 else Stage.ROBOT_COLORS[i % Stage.ROBOT_COLORS.size()])
			robot.place(_world.robots[i], _world.dirs[i])
	_fit()


## Keep the full cell size on paths with two or more rows.
func path_height() -> float:
	if _world == null or not visible or _world.height <= 3:
		return 0.0
	return ceilf(HEADING + CELL * ((_world.height - 3) * StageLayout.TILT + VERTICAL_ROOM))


func _fit() -> void:
	if _world == null or not visible:
		return
	# Ignore the wall around the path. Leave room above it for the arrow, below for the board edge.
	var columns := _world.width - 2
	var rows := _world.height - 2
	var span := (rows - 1) * StageLayout.TILT
	var cell := minf(CELL, minf((size.x - 12) / columns, (size.y - HEADING) / (span + VERTICAL_ROOM)))
	var middle := Vector2(size.x / 2.0, (size.y + HEADING) / 2.0)
	var origin := middle - Vector2((columns + 1) / 2.0, StageLayout.TILT + span / 2.0 - 0.4) * cell
	_plan = {"origin": origin, "cell": cell}
	for robot in _robots:
		robot.cell_size = cell
		# At a bend use the toy's original scale, slightly forward on the tile so the next tile shows.
		robot.scale = Vector2.ONE / RobotView.SIZE if rows > 1 else Vector2.ONE
		robot.to_screen = _robot_point
		robot.refresh()
	queue_redraw()


func _point(at: Vector2) -> Vector2:
	return StageLayout.point(_plan, at)


func _robot_point(at: Vector2) -> Vector2:
	return _point(at) + Vector2.DOWN * _plan.cell * 0.13 if _world.height > 3 else _point(at)


func _draw() -> void:
	if _plan.is_empty():
		return
	draw_string(Paper.font("title"), Vector2(0, 19), "연습용 길", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Paper.SOFT)
	var cell: float = _plan.cell
	for y in _world.height:
		for x in _world.width:
			var at := Vector2i(x, y)
			if _world.is_walkable(at):
				var tile := "tile_%d" % ((x + 2 * y) % BoardParts.TILES)
				draw_texture_rect(Sprites.kept(tile), Sprites.rect(tile, StageLayout.point(_plan, at, 0.0), cell), false)
	for at: Vector2i in _world.goals:
		var foot := _point(at)
		if at in _world.robots:
			foot += StageLayout.FLAG_ASIDE * Vector2(1.0, StageLayout.TILT) * cell
		draw_texture_rect(Sprites.kept("flag"), Sprites.rect("flag", foot, cell), false)
	for at: Vector2i in _world.apples:
		var item: String = _world.apples[at]
		var foot := _point(at)
		if at in _world.robots:
			foot += Vector2(0.55, 0.22) * cell
		draw_texture_rect(Sprites.kept(item), Sprites.rect(item, foot, cell), false)
