extends RefCounted
## The way of a pupil who sits down for the first time: levels 1 to 8 with the mouse on what is on the screen, and keys
## only for the number of a repeat and to erase a line of level 7. Real scene, real events, no code set, no handler
## called. Saves only inside user://test_beginner/.

const ROOT := "user://test_beginner"
const LIMIT := 20.0  # seconds to wait for something on the screen
const DOUBLE_CLICK := 500  # msec, as Windows has it

var _t: SceneTree
var _main: Control
var _screen: LevelScreen
var _clicks: int = 0
var _keys: int = 0
var _last_at := Vector2.INF  # the press before
var _last_time: int = 0
var _last_double: bool = false


func run(t: SceneTree) -> void:
	_t = t
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	var window := t.root.size
	var smallest := t.root.min_size
	var title := t.root.title
	t.root.size = Vector2i(1600, 900)
	_wipe(ROOT)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(ROOT)
	t.root.add_child(_main)
	_main._sfx.muted = true
	_screen = _main.screen
	await _frames(3)
	await level_1()
	await level_2()
	await level_3()
	await level_4()
	await level_5()
	await level_6()
	await level_7()
	await level_8()
	await level_5_other_ways()
	_main.queue_free()
	await t.process_frame
	_wipe(ROOT)
	t._expect(not DirAccess.dir_exists_absolute(ROOT), "beginner: the test folder is gone")
	t.root.size = window
	t.root.min_size = smallest
	t.root.title = title
	await t.process_frame
	t.done()


# --- The levels -----------------------------------------------------------------


func level_1() -> void:
	await _arrive(1, "")
	_t._expect(_code() == "# 한 줄에 명령 하나씩 적어요.\nmove()\n", "beginner: level 1 begins with one move()")
	# Pressing the big button first. The robot stops after one tile.
	await _click(_screen._run)
	await _until(func() -> bool: return not _main._running)
	_t._expect(_main.progress.stars(0) == 0 and _open_sheets().is_empty() and _screen.request.tag_text() == "다시 볼까요",
			"beginner: one tile is too short, and the villager says so")
	for i in 3:
		await _card("move()")
	await _click(_screen._run)
	await _solved(1, "# 한 줄에 명령 하나씩 적어요.\nmove()\nmove()\nmove()\nmove()\n")


func level_2() -> void:
	await _arrive(2, "")
	for label: String in ["move()", "move()", "pick()", "move()", "move()"]:
		await _card(label)
	await _click(_screen._fast)
	await _solved(2, "move()\nmove()\npick()\nmove()\nmove()")


func level_3() -> void:
	await _arrive(3, "turn_right()")
	await _click(_screen.book._close)
	_t._expect(_open_sheets().is_empty() and _main.progress.seen_card(2), "beginner: [닫기] closes the new command")
	var labels: Array[String] = ["move()", "move()", "turn_right()", "move()", "move()", "turn_left()", "move()", "move()", "turn_right()", "move()"]
	for label in labels:
		await _card(label)
	await _click(_screen._fast)
	await _solved(3, "\n".join(labels))


## The new command stays while the pupil begins; the run closes it.
func level_4() -> void:
	await _arrive(4, "repeat N:")
	_t._expect(_code() == "repeat 7:\n    move()\n", "beginner: level 4 begins with a repeat")
	await _card("pick()")
	# Out of the block: here an empty line lies under it, which can be clicked.
	await _click_line(3)
	await _card("move()")
	_t._expect(_open_sheets() == ["card"], "beginner: the new command does not go away while code is made")
	await _click(_screen._fast)
	await _solved(4, "repeat 7:\n    move()\n    pick()\nmove()")


func level_5() -> void:
	await _arrive(5, "")
	await _card("repeat N:")
	await _key(KEY_4)
	for label: String in ["move()", "turn_right()", "move()", "pick()", "turn_left()"]:
		await _card(label)
	# Out of the block: where the editor says so.
	_t._expect(_screen.code.way_out_text() == "여기를 누르면 반복 밖에 써요", "beginner: level 5 shows the way out of the repeat")
	await _click(_screen.code.way_out_rect().get_center())
	await _card("move()")
	await _click(_screen._fast)
	await _solved(5, "repeat 4:\n    move()\n    turn_right()\n    move()\n    pick()\n    turn_left()\nmove()")


## What a pupil tries after turn_left(), and where the last move() ends up.
func level_5_other_ways() -> void:
	await _click(_screen._list)
	for row: Button in _main._list._rows.get_children():
		if row.text == Levels.title(4):
			await _click(row)
			break
	await _arrive(5, "")
	await _empty_editor()
	var block := "repeat 4:\n    move()\n    turn_right()\n    move()\n    pick()\n    turn_left()"
	# way -> the program then, solved?
	for case: Array in [["the card at once", "\n    move()", false], ["a click under the code", "\nmove()", true], ["arrow down", "\nmove()", true],
			["Enter", "\n    move()", false]]:
		await _card("repeat N:")
		_t._expect(_screen.code.log_text() == "몇 번 할지 숫자를 적어요.", "beginner: the editor asks for the number")
		await _key(KEY_4)
		for label: String in ["move()", "turn_right()", "move()", "pick()", "turn_left()"]:
			await _card(label)
		match case[0]:
			"a click under the code":
				var edit := _screen.code.edit
				await _click(edit.global_position + Vector2(edit.size.x / 2.0, edit.size.y - 8))
			"arrow down": await _key(KEY_DOWN)
			"Enter": await _key(KEY_ENTER)
		await _card("move()")
		_t._expect(_code() == block + case[1], "beginner: %s, then move() -> %s" % [case[0], _code().c_escape()])
		await _click(_screen._fast)
		await _until(func() -> bool: return not _main._running)
		_t._expect(_screen.result.visible == case[2], "beginner: %s, solved: %s" % [case[0], case[2]])
		if case[2]:
			await _click(_screen.result._again)
		else:
			_t._expect(_screen.code.way_out_text() != "", "beginner: after the mistake the way out is still shown")
		await _empty_editor()


## All away for the next try, with keys, as nothing else can.
func _empty_editor() -> void:
	await _click(_screen.code.edit.global_position + Vector2(200, 30))
	await _key(KEY_A, true)
	await _key(KEY_BACKSPACE)
	_t._expect(_code() == "", "beginner: an empty editor for the next try")


func level_6() -> void:
	await _arrive(6, "if ...:")
	await _click(_screen.stage.area.end - Vector2(20, 20))
	_t._expect(_open_sheets().is_empty() and _main.progress.seen_card(5), "beginner: a click on the village closes the new command")
	await _card("repeat N:")
	await _key(KEY_8)
	for label: String in ["move()", "if ...:", "on_apple()", "pick()"]:
		await _card(label)
	await _click(_screen._fast)
	await _solved(6, "repeat 8:\n    move()\n    if on_apple():\n        pick()")


## The hints say: repeat until the goal, and in it if and else. The move() that is there from the start is in the way: a card
## goes behind it, and the robot then runs into the wall. No text says that it must go, and only keys can erase it.
func level_7() -> void:
	await _arrive(7, "while ...:")
	await _click(_screen.book._close)
	_t._expect(_code() == "while not at_goal():\n    move()\n", "beginner: level 7 begins with a loop")
	for label: String in ["if ...:", "is_blocked()", "turn_right()", "else:", "move()"]:
		await _card(label)
	_t._expect(_code() == "while not at_goal():\n    move()\n    if is_blocked():\n        turn_right()\n    else:\n        move()\n", "beginner: level 7, behind the move() -> %s" % _code().c_escape())
	await _click(_screen._fast)
	await _until(func() -> bool: return not _main._running)
	_t._expect(not _screen.result.visible and _screen.code.log_text().begins_with("2번째 줄"), "beginner: level 7, into the wall -> %s" % _screen.code.log_text())
	# The end of line 2, and seven letters and the line break away with Backspace.
	var edit := _screen.code.edit
	await _click(edit.global_position + Vector2(edit.get_rect_at_line_column(1, 10).end) + Vector2(30, -8))
	for i in 11:
		if _code().count("\n") == 5:
			break
		await _key(KEY_BACKSPACE)
	await _click(_screen._fast)
	await _solved(7, "while not at_goal():\n    if is_blocked():\n        turn_right()\n    else:\n        move()\n")


## Two ifs in one loop, in the order of the hints: at_goal() after while keeps its condition, and the way out of the
## first if is offered under the code.
func level_8() -> void:
	await _arrive(8, "")
	for label: String in ["while ...:", "at_goal()", "if ...:", "on_apple()", "pick()"]:
		await _card(label)
	_t._expect(_screen.code.way_out_text() == "여기를 누르면 조건 밖에 써요\n여기를 누르면 반복 밖에 써요", "beginner: level 8 shows both ways out -> %s" % [_screen.code.way_out_text()])
	await _click(_screen.code.way_out_rect(0).get_center())
	for label: String in ["if ...:", "is_blocked()", "turn_left()", "else:", "move()"]:
		await _card(label)
	await _click(_screen._fast)
	await _solved(8, "while not at_goal():\n    if on_apple():\n        pick()\n    if is_blocked():\n        turn_left()\n    else:\n        move()", 24)


# --- Steps ----------------------------------------------------------------------


## Waits until level `number` is there, with its new command `card` ("" = it has none). A villager who speaks
## before that is clicked on, as a pupil in a hurry does.
func _arrive(number: int, card: String) -> void:
	_t._expect(Levels.number(_main._level_index) == number, "beginner: level %d is open" % number)
	var limit := Time.get_ticks_msec() + int(LIMIT * 1000.0)
	while Time.get_ticks_msec() < limit:
		if _in_intro():
			await _click(_screen.request)
			await _frames(5)
		elif card == "" or _screen.book.showing() == "card":
			break
		else:
			await _t.process_frame
	var wanted: Array[String] = []
	if card != "":
		wanted.append("card")
	_t._expect(_open_sheets() == wanted and _screen.book.label() == card, "beginner: level %d shows the new command \"%s\", nothing else %s" % [number, card, _open_sheets()])
	_t._expect(not _main._running, "beginner: level %d is ready to begin" % number)
	# At the very start nothing has the focus until the first click; the villager's words bring that change along.
	if number > 1 or _screen.request.has_method("skip_intro"):
		_t._expect(_screen.code.edit.has_focus(), "beginner: level %d, the keyboard is in the code" % number)


func _in_intro() -> bool:
	return _screen.request.has_method("skip_intro") and bool(_screen.request.call("in_intro"))


## Waits for the result, looks at everything and goes on to the next level.
func _solved(number: int, code: String, next: int = number + 1) -> void:
	await _until(func() -> bool: return _screen.result.visible)
	var index: int = Levels.order()[number - 1]
	_t._expect(_code() == code, "beginner: level %d, the program -> %s" % [number, _code().c_escape()])
	_t._expect(_main.progress.star_mask(index) == 7 and _screen.result.star_rows().all(func(row: Array) -> bool: return row[2]),
			"beginner: level %d has three stars" % number)
	_t._expect(_open_sheets() == ["result"] and not _screen.code.completing() and not _main._running, "beginner: level %d, only the result is open %s" % [number, _open_sheets()])
	var saved := Progress.new(ROOT)
	saved.open_student(saved.students()[0]["id"])
	_t._expect(saved.code(index) == code and saved.star_mask(index) == 7, "beginner: level %d is saved" % number)
	await _click(_screen.result._next)
	_t._expect(not _screen.result.visible and Levels.number(_main._level_index) == next, "beginner: [다음 레벨] after level %d" % number)
	print("BEGINNER level %d: %d clicks, %d keys" % [number, _clicks, _keys])
	_clicks = 0
	_keys = 0


## A click on the command card with this label.
func _card(label: String) -> void:
	for button: PaperButton in _screen.cards._cards:
		if button.text == CardPanel._shown(label):
			await _click(button)
			return
	_t._expect(false, "beginner: there is a card %s" % label)


## A click into the editor at the beginning of a line, counted from 0.
func _click_line(line: int) -> void:
	var edit := _screen.code.edit
	var rect := edit.get_rect_at_line_column(line, 0)
	_t._expect(line < edit.get_line_count() and rect.position.y >= 0, "beginner: line %d can be seen" % (line + 1))
	await _click(edit.global_position + Vector2(rect.position) + Vector2(4, rect.size.y / 2.0))


## The mouse goes there, down and up. `on` is a control, which must be what the mouse meets, or a place.
func _click(on: Variant) -> void:
	var at: Vector2 = on.get_global_rect().get_center() if on is Control else on
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	_t.root.push_input(motion, true)
	await _t.process_frame
	if on is Control:
		_t._expect(on.is_visible_in_tree() and _t.root.gui_get_hovered_control() == on and not (on is Button and on.disabled),
				"beginner: the mouse reaches %s (%s)" % [on.text if on is Button else on.get_class(), _t.root.gui_get_hovered_control()])
	var now := Time.get_ticks_msec()
	var again := not _last_double and at.distance_to(_last_at) < 4.0 and now - _last_time < DOUBLE_CLICK
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.double_click = down and again
		event.position = at
		event.global_position = at
		_t.root.push_input(event, true)
		await _t.process_frame
	_last_at = at
	_last_time = now
	_last_double = again
	_clicks += 1


func _key(key: Key, ctrl: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.unicode = key if key >= KEY_0 and key <= KEY_9 else 0
		event.ctrl_pressed = ctrl
		event.pressed = down
		_t.root.push_input(event, true)
	_keys += 1
	await _t.process_frame


# --- Helpers --------------------------------------------------------------------


func _code() -> String:
	return _screen.code.text


func _open_sheets() -> Array[String]:
	var out: Array[String] = []
	var all := {"result": _screen.result, "values": _screen.values.all_sheet(), "kind": _screen.cards.kind_sheet(), "list": _main._list}
	for name: String in all:
		if all[name].is_visible_in_tree():
			out.append(name)
	if _screen.book.visible:
		out.append(_screen.book.showing())
	return out


func _frames(count: int) -> void:
	for i in count:
		await _t.process_frame


func _until(there: Callable) -> void:
	var limit := Time.get_ticks_msec() + int(LIMIT * 1000.0)
	while not there.call() and Time.get_ticks_msec() < limit:
		await _t.process_frame


func _wipe(path: String) -> void:
	if not path.begins_with(ROOT) or not DirAccess.dir_exists_absolute(path):
		return
	for folder in DirAccess.get_directories_at(path):
		_wipe(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
