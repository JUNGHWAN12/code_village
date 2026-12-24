extends RefCounted
## What the files of the whole game in its real scene (test_game*.gd) share. Each saves only inside a folder of its
## own, user://test_game*/.

const STEP_1 := 0  # levels 1, 3, 6 and 24 as indexes
const STEP_3 := 2
const STEP_6 := 5
const STEP_24 := 23
const FIRST_MAP_ONLY := "move()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\n"

var _root: String = "user://" + (get_script() as Script).resource_path.get_file().get_basename()
var _main: Control
var _window: Vector2i  # what _end() puts back
var _smallest: Vector2i
var _title: String
var _real: Dictionary  # the files of the players before


func _begin(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	_window = t.root.size
	_smallest = t.root.min_size
	_title = t.root.title
	t.root.size = Vector2i(1600, 900)
	_real = _real_saves()
	_wipe(_root)


## The last checks are made in every file; only the one with `count` says so when all is well.
func _end(t: SceneTree, count: bool = false) -> void:
	await _close()
	var same := _real_saves() == _real
	_wipe(_root)
	for check: Array in [[same, "game: the players' files are as before"], [not DirAccess.dir_exists_absolute(_root), "game: the test folder is gone"]]:
		if count or not check[0]:
			t._expect(check[0], check[1])
	t.root.size = _window
	t.root.min_size = _smallest
	t.root.title = _title
	await t.process_frame


## Starts the game with the saves in <_root>/<folder>.
func _start(t: SceneTree, folder: String) -> void:
	await _close()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(_root.path_join(folder))
	t.root.add_child(_main)
	_main._sfx.muted = true
	_main.screen.speed = 10.0
	await t.process_frame


func _close() -> void:
	if _main != null:
		var t := _main.get_tree()
		_main.queue_free()
		_main = null
		await t.process_frame


func _open(t: SceneTree, index: int, code: String) -> void:
	_main.open_level(index)
	_main.screen.request.back_to_request()
	_main.screen.code.text = code
	await t.process_frame


func _until_done(t: SceneTree) -> void:
	var limit := Time.get_ticks_msec() + 20000
	while (_main._running or _main._replay_pending) and Time.get_ticks_msec() < limit:
		await t.process_frame


func _frames(t: SceneTree, count: int) -> void:
	for i in count:
		await t.process_frame


func _press(t: SceneTree, key: Key, ctrl: bool = false, shift: bool = false, unicode: int = 0) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.unicode = unicode
	event.pressed = true
	t.root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	t.root.push_input(event)


func _log() -> String:
	_main.screen.values._write_log()
	return _main.screen.values.history_text()


func _robot() -> RobotView:
	return _main.screen.stage.robot(0)


func _at_start() -> bool:
	return _robot().cell == Vector2(_main._world.robots[0]) and _main._world.robots[0] == Vector2i(1, 1) and _main._world.collected == 0


func _bytes(path: String) -> Dictionary:
	var out := {}
	if DirAccess.dir_exists_absolute(path):
		for sub in DirAccess.get_directories_at(path):
			out.merge(_bytes(path.path_join(sub)))
		for file in DirAccess.get_files_at(path):
			out[path.path_join(file)] = FileAccess.get_md5(path.path_join(file))
	return out


func _real_saves() -> Dictionary:
	var out := _bytes("user://students")
	out.merge(_bytes("user://removed"))
	out.merge(_bytes("user://review"))
	for file in ["progress.cfg", "settings.cfg"]:
		out[file] = FileAccess.get_md5("user://" + file) if FileAccess.file_exists("user://" + file) else ""
	return out


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_wipe(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


func _stars(folder: String, index: int) -> int:
	var p := Progress.new(_root.path_join(folder))
	p.open_student(p.students()[0]["id"])
	return p.star_mask(index)


func _click(t: SceneTree, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.pressed = down
		click.position = at
		click.global_position = at
		t.root.push_input(click, true)
