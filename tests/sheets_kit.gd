extends RefCounted
## What test_sheets.gd and test_presses.gd share. Each saves only inside a folder of its own.

const NAMES := "alpha beta gamma delta epsilon zeta eta theta iota kappa lambdaa mu nu xi omicron pi rho sigma tau upsilon"
const STEP_1 := 0  # indexes of levels 1 to 4, 6 and 24
const STEP_2 := 1
const STEP_3 := 2
const STEP_4 := 3
const STEP_6 := 5
const STEP_24 := 23

var _root: String = "user://" + (get_script() as Script).resource_path.get_file().get_basename()
var _main: Control
var _window: Vector2i  # what _end() puts back
var _smallest: Vector2i
var _title: String
var _screen: LevelScreen
var _edit: CodeEdit


func _begin(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	_window = t.root.size
	_smallest = t.root.min_size
	_title = t.root.title
	t.root.size = Vector2i(1600, 900)
	_wipe(_root)


## The last checks are made in every file; only the one with `count` says so when all is well.
func _end(t: SceneTree, count: bool = false) -> void:
	await _close()
	_wipe(_root)
	var gone := not DirAccess.dir_exists_absolute(_root)
	if count or not gone:
		t._expect(gone, "sheets: the test folder is gone")
	t.root.size = _window
	t.root.min_size = _smallest
	t.root.title = _title
	await t.process_frame


func _start(t: SceneTree, folder: String, index: int, code: String = "", seen: bool = true) -> void:
	await _close()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(_root.path_join(folder))
	t.root.add_child(_main)
	_screen = _main.screen
	_edit = _screen.code.edit
	_main._sfx.muted = true
	_screen.speed = 10.0
	if seen:
		_main.progress.set_seen_card(index)
	_main.open_level(index)
	_screen.request.skip_intro()
	if seen:
		_screen.book.close()
	if code != "":
		_screen.code.text = code
	await t.process_frame


func _close() -> void:
	if _main != null:
		var t := _main.get_tree()
		_main.queue_free()
		_main = null
		await t.process_frame


func _solution(index: int) -> String:
	return Levels.ALL[index]["solution"]


func _until_done(t: SceneTree) -> void:
	var limit := Time.get_ticks_msec() + 20000
	while (_main._running or _main._replay_pending) and Time.get_ticks_msec() < limit:
		await t.process_frame


## One press and release. `twice`: the second one of a double-click.
func _click(t: SceneTree, on: Variant, twice: bool = false) -> void:
	var at: Vector2 = on.get_global_rect().get_center() if on is Control else (on.get_center() if on is Rect2 else on)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.double_click = twice and down
		click.position = at
		click.global_position = at
		t.root.push_input(click, true)


func _key(t: SceneTree, key: Key, down: bool, echo: bool = false, ctrl: bool = false, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.unicode = 32 if key == KEY_SPACE else (key + 32 if key >= KEY_A and key <= KEY_Z else 0)
	event.pressed = down
	event.echo = echo
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	t.root.push_input(event, true)


func _press(t: SceneTree, key: Key, ctrl: bool = false, shift: bool = false) -> void:
	_key(t, key, true, false, ctrl, shift)
	_key(t, key, false, false, ctrl, shift)


func _row(index: int) -> Button:
	for row: Button in _main._list._rows.get_children():
		if row.text == Levels.title(index):
			return row
	return null


## The sheets that are open now.
func _open_sheets() -> Array[String]:
	var out: Array[String] = []
	var all := {"result": _screen.result, "values": _screen.values.all_sheet(), "kind": _screen.cards._sheet, "list": _main._list}
	for name: String in all:
		if all[name].is_visible_in_tree():
			out.append(name)
	if _screen.book.visible:
		out.append(_screen.book.showing())
	return out


func _log() -> String:
	return _screen.values.history_text()


func _runs() -> int:
	return _log().count("실행!") + _log().count("한 단계씩")


func _wipe(path: String) -> void:
	if not path.begins_with(_root) or not DirAccess.dir_exists_absolute(path):
		return
	for folder in DirAccess.get_directories_at(path):
		_wipe(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## 20 values, more than the strip has room for, and the way to the goal of level 1.
func _many_values() -> String:
	var lines: Array[String] = []
	for name in NAMES.split(" "):
		lines.append("%s = %d" % [name, (lines.size() + 1) * 111])
	return "\n".join(lines) + "\n" + _solution(STEP_1)


func _demo_plays() -> bool:
	return _screen.book._page._board._host != null


func _start_intro(t: SceneTree, folder: String, index: int) -> void:
	await _close()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(_root.path_join(folder))
	t.root.add_child(_main)
	_screen = _main.screen
	_edit = _screen.code.edit
	_main._sfx.muted = true
	_screen.speed = 10.0
	_main.open_level(index)
	await t.process_frame
