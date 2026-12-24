extends RefCounted
## The sheets over the level screen and what a press does while they come and go, in the real scene and only
## with real events. Saves only inside user://test_sheets/.

const ROOT := "user://test_sheets"
const NOT_SAVED := "저장하지 못했어요. 선생님께 알려 주세요."
const NAMES := "alpha beta gamma delta epsilon zeta eta theta iota kappa lambdaa mu nu xi omicron pi rho sigma tau upsilon"
const STEP_1 := 0  # indexes of levels 1 to 4, 6 and 24
const STEP_2 := 1
const STEP_3 := 2
const STEP_4 := 3
const STEP_6 := 5
const STEP_24 := 23


## Collects the errors that the engine only writes to its log.
class Errors:
	extends Logger
	var found: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
			_error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		found.append(code + " " + rationale)


var _main: Control
var _screen: LevelScreen
var _edit: CodeEdit


func run(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	var window := t.root.size
	var smallest := t.root.min_size
	var title := t.root.title
	t.root.size = Vector2i(1600, 900)
	_wipe(ROOT)
	await test_list_keeps_the_keys(t)
	await test_list_gives_the_focus_back(t)
	await test_list_opened_twice(t)
	await test_focus_after_buttons(t)
	await test_focus_after_keys(t)
	await test_result_and_values(t)
	await test_kind_and_book(t)
	await test_one_sheet(t)
	await test_double_click_on_next(t)
	await test_double_click_on_run(t)
	await test_double_click_on_openers(t)
	await test_double_click_beside(t)
	await test_double_click_on_cards(t)
	await test_guard_forgets(t)
	await test_held_enter_on_next(t)
	await test_held_run_key(t)
	await test_one_message(t)
	await test_empty_block(t)
	await test_intro_pauses_behind_sheets(t)
	await test_intro_held_space(t)
	await test_way_out(t)
	await test_run_under_a_press(t)
	await _close()
	_wipe(ROOT)
	t._expect(not DirAccess.dir_exists_absolute(ROOT), "sheets: the test folder is gone")
	t.root.size = window
	t.root.min_size = smallest
	t.root.title = title
	await t.process_frame
	t.done()


# --- Helpers --------------------------------------------------------------------


func _start(t: SceneTree, folder: String, index: int, code: String = "", seen: bool = true) -> void:
	await _close()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(ROOT.path_join(folder))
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


func _double_click(t: SceneTree, on: Variant) -> void:
	var at: Vector2 = on.get_global_rect().get_center() if on is Control else on
	_click(t, at)
	await t.process_frame
	await t.process_frame
	_click(t, at, true)
	await t.process_frame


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


func _focus(t: SceneTree) -> Control:
	return t.root.gui_get_focus_owner()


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


func _saved(folder: String, index: int) -> String:
	var p := Progress.new(ROOT.path_join(folder))
	p.open_student(p.students()[0]["id"])
	return p.code(index)


func _wipe(path: String) -> void:
	if not path.begins_with(ROOT) or not DirAccess.dir_exists_absolute(path):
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


# --- The level list -------------------------------------------------------------


func test_list_keeps_the_keys(t: SceneTree) -> void:
	await _start(t, "keys", STEP_6, "", false)
	t._expect(_screen.book.showing() == "card", "sheets: level 6 shows its new command")
	var before: String = _screen.code.text
	var run_id: int = _main._run_id
	_click(t, _screen._list)
	t._expect(_open_sheets() == ["list"] and _focus(t) == _row(STEP_6), "sheets: the list opens with the focus on the level's row")
	_press(t, KEY_M)
	_press(t, KEY_BACKSPACE)
	for key: Key in [KEY_F5, KEY_F6, KEY_F7]:
		_press(t, key)
	_press(t, KEY_ENTER, true)
	t._expect(_screen.code.text == before and _open_sheets() == ["list"] and _main._run_id == run_id, "sheets: keys do not reach the code behind the list")
	for key: Array in [[KEY_TAB, false], [KEY_TAB, true], [KEY_DOWN, false], [KEY_UP, false], [KEY_LEFT, false], [KEY_RIGHT, false]]:
		var inside := true
		var seen := {}
		for i in 14:
			_press(t, key[0], false, key[1])
			inside = inside and _focus(t) != null and _main._list.is_ancestor_of(_focus(t))
			seen[_focus(t)] = true
		t._expect(inside, "sheets: %s stays in the list" % OS.get_keycode_string(key[0]))
		if not key[0] in [KEY_LEFT, KEY_RIGHT]:
			t._expect(seen.size() == 10, "sheets: and reaches nine rows and the button -> %d" % seen.size())
	t._expect(_main._run_id == run_id and _screen.code.text == before, "sheets: nothing ran, nothing was written")
	_row(STEP_6).grab_focus()
	_press(t, KEY_DOWN)
	_press(t, KEY_ENTER)
	t._expect(_main._level_index == STEP_6 + 1 and _open_sheets() != ["list"] and _edit.has_focus(), "sheets: arrow and Enter choose a level")
	t._expect(_saved("keys", STEP_6) == before, "sheets: the program of level 6 is as it was -> %s" % [_saved("keys", STEP_6)])


func test_list_gives_the_focus_back(t: SceneTree) -> void:
	await _start(t, "back", STEP_1, _solution(STEP_1))
	for way: String in ["button", "result"]:
		for end: String in ["Esc", "close", "beside", "row"]:
			_main.open_level(STEP_1)
			_screen.code.text = _solution(STEP_1)
			if way == "result":
				_click(t, _screen._fast)
				await _until_done(t)
				_click(t, _screen.result._list)
			else:
				_click(t, _screen._list)
			t._expect(_open_sheets() == ["list"] and _focus(t) == _row(STEP_1), "sheets: the list by %s has the focus" % way)
			var runs := _runs()
			match end:
				"Esc":
					_press(t, KEY_ESCAPE)
				"close":
					_click(t, _main._list._close)
				"beside":
					_click(t, _screen._fast)
				"row":
					_click(t, _row(STEP_24))
			t._expect(not _main._list.visible and _edit.has_focus(), "sheets: list by %s, ended by %s: the code has the focus" % [way, end])
			t._expect(end == "row" or _runs() == runs, "sheets: and what lies under the press stays quiet")
			_press(t, KEY_M)
			t._expect(_screen.code.text.count("m") == (Levels.ALL[STEP_24]["starter"] if end == "row" else _solution(STEP_1)).count("m") + 1,
					"sheets: the first letter arrives")
			_screen.code.text = ""
			_main.progress.set_code(STEP_24, Levels.ALL[STEP_24]["starter"])


## All in one frame, so the first rows are gone when the list scrolls to them.
func test_list_opened_twice(t: SceneTree) -> void:
	await _start(t, "again", STEP_6)
	var errors := Errors.new()
	OS.add_logger(errors)
	for i in 3:
		_click(t, _screen._list)
		_press(t, KEY_ESCAPE)
	_click(t, _screen._list)
	await t.process_frame
	await t.process_frame
	OS.remove_logger(errors)
	t._expect(errors.found.is_empty(), "sheets: the list opened again at once logs no error %s" % [errors.found])
	t._expect(_open_sheets() == ["list"] and _focus(t) == _row(STEP_6), "sheets: and has the focus on its row")


# --- The focus after a button that opens nothing ---------------------------------


## The mouse on it, then two letters.
func _click_and_type(t: SceneTree, on: Variant, what: String) -> void:
	_screen.code.text = "move()"
	_click(t, on)
	await t.process_frame
	t._expect(_edit.has_focus(), "sheets: after a click on %s the code has the focus, not %s" % [what, _focus(t)])
	_press(t, KEY_X)
	_press(t, KEY_M)
	t._expect(_screen.code.text == "move()xm", "sheets: and gets the letters -> %s" % _screen.code.text)


func test_focus_after_buttons(t: SceneTree) -> void:
	await _start(t, "buttons", STEP_6)
	_click(t, _screen.cards._fold)
	_click(t, _screen.cards._cards[0])
	t._expect(_open_sheets() == ["kind"], "sheets: a kind before unfolding")
	await _click_and_type(t, _screen.cards._fold, "unfold")
	t._expect(not _screen.cards.folded, "sheets: unfolded")
	for button: Button in [_screen.cards._fold, _screen._hint, _screen.request._back, _screen._mute, _screen._reset]:
		await _click_and_type(t, button, "[%s]" % button.text)
	await _click_and_type(t, _screen._speed, "the speed")
	# The slider let go beside it.
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = _screen._speed.get_global_rect().get_center() + (Vector2.ZERO if down else Vector2(0, 60))
		event.global_position = event.position
		t.root.push_input(event, true)
	await t.process_frame
	t._expect(_edit.has_focus(), "sheets: the speed let go beside it")
	# Beside a new-command card, which leaves the focus in the code, and beside a result.
	_screen.book.open_card(STEP_6)
	await _click_and_type(t, _screen._hint, "[힌트] beside a card")
	t._expect(_open_sheets() == ["card"], "sheets: the card stays")
	await _start(t, "buttons_result", STEP_1, _many_values())
	_click(t, _screen._fast)
	await _until_done(t)
	_click(t, _screen._hint)
	await t.process_frame
	t._expect(_open_sheets().is_empty() and _edit.has_focus(), "sheets: [힌트] beside a result gives the focus to the code")
	# What has opened a sheet, or lies on one, keeps it.
	_click(t, _screen.cards._book)
	_click(t, _screen.book._page.replay_button())
	await t.process_frame
	t._expect(_open_sheets() == ["book"] and _screen.book.is_ancestor_of(_focus(t)), "sheets: a click in the book leaves the focus there")
	_click(t, _screen.cards._book)
	_click(t, _screen._fast)
	await _until_done(t)
	_click(t, _screen.values._button)
	await t.process_frame
	t._expect(_open_sheets() == ["result"] and not _edit.has_focus(), "sheets: no typing behind a result")


func test_focus_after_keys(t: SceneTree) -> void:
	await _start(t, "tabs", STEP_6)
	for button: Button in [_screen.cards._fold, _screen._hint, _screen._mute]:
		for key: Key in [KEY_ENTER, KEY_SPACE]:
			_edit.grab_focus()
			_click(t, _edit)
			button.grab_focus()
			_press(t, key)
			await t.process_frame
			t._expect(button.has_focus(), "sheets: [%s] keeps the focus after %s" % [button.text, OS.get_keycode_string(key)])
	_screen._hint.grab_focus()
	_press(t, KEY_TAB)
	await t.process_frame
	t._expect(_focus(t) == _screen._mute, "sheets: Tab goes on from there")


# --- One sheet at a time --------------------------------------------------------


func test_result_and_values(t: SceneTree) -> void:
	await _start(t, "values", STEP_1, _many_values())
	_click(t, _screen._fast)
	await _until_done(t)
	t._expect(_open_sheets() == ["result"] and _screen.values._rest.visible, "sheets: solved, with more values than fit")
	_click(t, _screen.values._rest)
	t._expect(_open_sheets() == ["values"] and "upsilon = 2220" in _screen.values.all_text(), "sheets: all values take the place of the result %s" % [_open_sheets()])
	var goal := Vector2(_main._world.goal)
	t._expect(_screen.stage.robot(0).cell == goal and not _screen.values.fitted().is_empty(), "sheets: board and values stay as after the run")
	_press(t, KEY_ESCAPE)
	t._expect(_open_sheets().is_empty() and _screen.stage.robot(0).cell == goal and not _screen.values.fitted().is_empty() and _edit.has_focus(),
			"sheets: Esc closes only the values, the code has the focus")
	# The other order: open in the celebration, when the result comes.
	_click(t, _screen._run)
	while _main._running and _screen.stage.robot(0).face_kind != "happy":
		await t.process_frame
	_click(t, _screen.values._rest)
	t._expect(_main._running and _open_sheets() == ["values"], "sheets: all values in the celebration")
	await _until_done(t)
	t._expect(_open_sheets() == ["result"] and _screen.result.next_button_focused(), "sheets: the result takes their place")
	_click(t, _screen.result._list)
	t._expect(_open_sheets() == ["list"], "sheets: and nothing is left behind the list")


func test_kind_and_book(t: SceneTree) -> void:
	await _start(t, "kind", STEP_6, "", false)
	var cards: CardPanel = _screen.cards
	_click(t, cards._fold)
	t._expect(_open_sheets() == ["card"] and _demo_plays(), "sheets: folding leaves the new command")
	_click(t, cards._cards[0])
	t._expect(_open_sheets() == ["kind"] and not _demo_plays() and _main.progress.seen_card(STEP_6), "sheets: a kind takes its place, seen and stopped %s" % [_open_sheets()])
	_press(t, KEY_ESCAPE)
	t._expect(_open_sheets().is_empty() and _edit.has_focus(), "sheets: Esc closes the kind, the code has the focus")
	_click(t, cards._book)
	t._expect(_open_sheets() == ["book"], "sheets: the book")
	_click(t, _screen.book._page.replay_button())
	_click(t, cards._cards[1])
	t._expect(_open_sheets() == ["kind"] and not _demo_plays(), "sheets: a kind takes the place of the book %s" % [_open_sheets()])
	_click(t, cards._cards[0])
	t._expect(_open_sheets() == ["kind"] and cards._sheet.opener == cards._cards[0], "sheets: another kind")
	_click(t, cards._cards[0])
	t._expect(_open_sheets().is_empty(), "sheets: the same kind again closes it")


## Every sheet after every other one.
func test_one_sheet(t: SceneTree) -> void:
	await _start(t, "pairs", STEP_1, _many_values())
	_click(t, _screen.cards._fold)
	_click(t, _screen._fast)
	await _until_done(t)
	var ways := {
		"result": func() -> void: _screen.result.open_result({"index": STEP_1, "next": STEP_2}),
		"values": func() -> void: _screen.values._open_all(),
		"kind": func() -> void: _screen.cards._cards[0].pressed.emit(),
		"list": func() -> void: _screen.list_pressed.emit(),
		"card": func() -> void: _screen.book.open_card(STEP_6),
		"book": func() -> void: _screen.book.open_book(STEP_1),
	}
	var wrong: Array[String] = []
	for first: String in ways:
		for second: String in ways:
			if first != second:
				_screen.result.dismiss()
				for sheet: PaperSheet in [_screen.values.all_sheet(), _screen.cards._sheet, _main._list._sheet, _screen.book]:
					sheet.close()
				ways[first].call()
				ways[second].call()
				if _open_sheets() != [second]:
					wrong.append("%s, %s -> %s" % [first, second, _open_sheets()])
	t._expect(wrong.is_empty(), "sheets: only the last one opened is there %s" % [wrong])


# --- One press does one thing ---------------------------------------------------


func test_double_click_on_next(t: SceneTree) -> void:
	for pair: Array in [[STEP_3, STEP_4], [7, STEP_24]]:
		await _start(t, "next", pair[0], _solution(pair[0]))
		_click(t, _screen._fast)
		await _until_done(t)
		await _double_click(t, _screen.result._next)
		var starter := String(Levels.ALL[pair[1]]["starter"])
		t._expect(_main._level_index == pair[1] and _screen.request.in_intro() and _screen.code.text == starter
				and _open_sheets().is_empty() and not _main.progress.seen_card(pair[1]),
				"sheets: a double-click on Next leaves the intro of %s intact" % Levels.title(pair[1]))
		_screen.request.skip_intro()
		t._expect(_open_sheets() == ["card"] and _demo_plays() and not _main.progress.seen_card(pair[1]),
				"sheets: a double-click on Next leaves the new command of %s" % Levels.title(pair[1]))
		_click(t, _screen.stage.area.end - Vector2(20, 20))
		t._expect(_open_sheets().is_empty() and _main.progress.seen_card(pair[1]), "sheets: a later press closes it")
		_wipe(ROOT.path_join("next"))


func test_double_click_on_run(t: SceneTree) -> void:
	await _start(t, "twice", STEP_1, _solution(STEP_1))
	for i in Levels.ALL.size():
		if i != STEP_1:
			_main.progress.add_stars(i, 1)
	await _double_click(t, _screen._fast)
	await _until_done(t)
	t._expect(_runs() == 1 and _open_sheets() == ["result"] and _screen.result.title_text() == "모든 레벨 완료!",
			"sheets: a double-click on the fast button is one run -> %d" % _runs())
	_click(t, _screen._fast)
	await _until_done(t)
	t._expect(_runs() == 2, "sheets: a later press runs again")
	# Right on the first map only: the second press must not take away the run that shows the other one.
	await _start(t, "twice", STEP_6, "move()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\n")
	_click(t, _screen._fast)
	while _main._running:
		await t.process_frame
	_click(t, _screen._fast, true)
	await t.process_frame
	t._expect(_main._replay_pending and _runs() == 1, "sheets: a double-click leaves the replay of a hidden map")
	await _until_done(t)
	t._expect(_runs() == 2 and not _main._fast, "sheets: which then runs by itself")
	# Step by step, two quick presses are two steps.
	_screen.code.text = "move()\nmove()\nmove()"
	await _double_click(t, _screen._step)
	await t.create_timer(0.3).timeout
	t._expect(_main._running and _main._run_commands == 2, "sheets: a double-click on the step button is two steps -> %d" % _main._run_commands)


func test_double_click_on_openers(t: SceneTree) -> void:
	await _start(t, "openers", STEP_1, _many_values())
	await _double_click(t, _screen._list)
	t._expect(_open_sheets() == ["list"], "sheets: a double-click opens the list")
	await _double_click(t, _row(STEP_6))
	t._expect(_main._level_index == STEP_6 and _screen.request.in_intro() and _open_sheets().is_empty() and _edit.has_focus()
			and _screen.code.text == String(Levels.ALL[STEP_6]["starter"]), "sheets: a double-click on a row only opens the level")
	_screen.request.skip_intro()
	t._expect(_open_sheets() == ["card"] and _edit.has_focus(), "sheets: then the new command opens once")
	await _double_click(t, _screen.cards._book)
	t._expect(_open_sheets() == ["book"], "sheets: a double-click opens the book")
	_click(t, _screen.cards._book)
	t._expect(_open_sheets().is_empty(), "sheets: the next press closes it")
	_main.open_level(STEP_1)
	await _double_click(t, _screen.cards._fold)
	t._expect(_screen.cards.folded, "sheets: a double-click folds the cards")
	await _double_click(t, _screen.cards._cards[0])
	t._expect(_open_sheets() == ["kind"], "sheets: a double-click opens a kind")
	await _double_click(t, _screen.cards._fold)
	t._expect(not _screen.cards.folded and _screen.code.text == _many_values(), "sheets: a double-click unfolds and puts nothing in")
	_click(t, _screen._fast)
	await _until_done(t)
	await _double_click(t, _screen.values._rest)
	t._expect(_open_sheets() == ["values"], "sheets: a double-click opens all values")


func test_double_click_beside(t: SceneTree) -> void:
	await _start(t, "beside", STEP_3, _solution(STEP_3))
	var villager := _screen.stage.villager.global_position - Vector2(0, 20)
	for sheet: String in ["card", "result"]:
		if sheet == "card":
			_screen.book.open_card(STEP_3)
		else:
			_click(t, _screen._fast)
			await _until_done(t)
		t._expect(_open_sheets() == [sheet], "sheets: %s open" % sheet)
		await _double_click(t, villager)
		t._expect(_open_sheets().is_empty() and _main._hint_stage == 0, "sheets: a double-click beside the %s asks for no hint" % sheet)
	_click(t, villager)
	t._expect(_main._hint_stage == 1, "sheets: a later press does")


func test_double_click_on_cards(t: SceneTree) -> void:
	await _start(t, "cards", STEP_1, _solution(STEP_1))
	for sheet: String in ["none", "card", "result"]:
		_screen.code.text = _solution(STEP_1)
		if sheet == "card":
			_screen.book.open_card(STEP_6)
		elif sheet == "result":
			_click(t, _screen._fast)
			await _until_done(t)
		await _double_click(t, _screen.cards._cards[0])
		t._expect(_screen.code.text.count("move()") == _solution(STEP_1).count("move()") + 2,
				"sheets: a double-click on a command puts in two (%s)" % sheet)


## With the keyboard alone there is no first mouse press to remember anything for.
func test_guard_forgets(t: SceneTree) -> void:
	await _start(t, "forgets", STEP_1, _solution(STEP_1))
	_click(t, _edit)
	for i in 6:
		_press(t, KEY_F7)
		await _until_done(t)
		_press(t, KEY_ESCAPE)
	t._expect(_runs() == 6 and _main._presses._uncovered.is_empty(), "sheets: Esc and F7 in turn leave nothing behind -> %d" % _main._presses._uncovered.size())


func test_held_enter_on_next(t: SceneTree) -> void:
	for key: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		await _start(t, "held", STEP_2, _solution(STEP_2))
		_click(t, _screen._fast)
		await _until_done(t)
		await t.create_timer(0.65).timeout
		_key(t, key, true)
		var before: String = _screen.code.text
		t._expect(_main._level_index == STEP_3 and _screen.request.in_intro() and _open_sheets().is_empty(),
				"sheets: %s goes to the next level" % OS.get_keycode_string(key))
		for i in 5:
			_key(t, key, true, true)
		t._expect(_screen.code.text == before and _screen.request.in_intro() and _open_sheets().is_empty(),
				"sheets: holding it writes nothing")
		_key(t, key, false)
		_screen.request.skip_intro()
		t._expect(_open_sheets() == ["card"], "sheets: then the new command opens once")
		_key(t, key, true)
		_key(t, key, true, true)
		_key(t, key, false)
		t._expect(_screen.code.text.length() == before.length() + 2, "sheets: pressed anew it writes, also held")
		_screen.code.text = before
		_wipe(ROOT.path_join("held"))
	# The release goes to another window.
	await _start(t, "held", STEP_2, _solution(STEP_2))
	_click(t, _screen._fast)
	await _until_done(t)
	await t.create_timer(0.65).timeout
	_key(t, KEY_ENTER, true)
	var starter: String = _screen.code.text
	_main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_key(t, KEY_ENTER, true, true)
	t._expect(_screen.code.text != starter, "sheets: the latch ends when the window loses the focus")


## Ctrl+Enter held on code that ends at once.
func test_held_run_key(t: SceneTree) -> void:
	await _start(t, "run_key", STEP_3, "move(")
	_edit.grab_focus()
	_key(t, KEY_ENTER, true, false, true)
	for ctrl: bool in [true, false]:
		for i in 3:
			_key(t, KEY_ENTER, true, true, ctrl)
	_key(t, KEY_ENTER, false)
	t._expect(_screen.code.text == "move(", "sheets: the held run key writes nothing -> %s" % [_screen.code.text])
	_press(t, KEY_ENTER)
	t._expect(_screen.code.text != "move(", "sheets: Enter writes again")


# --- Messages -------------------------------------------------------------------


func test_one_message(t: SceneTree) -> void:
	for how: String in ["run", "step", "fast", "F5", "F6", "F7", "Ctrl+Enter"]:
		await _start(t, "blocked", STEP_3, _solution(STEP_3), false)
		t._expect(_open_sheets() == ["card"], "sheets: a new command before %s" % how)
		# A folder where the unfinished file goes: nothing can be written.
		var path: String = ROOT.path_join("blocked/students/%s.cfg.tmp" % _main.progress.student_id())
		DirAccess.make_dir_recursive_absolute(path.path_join("x"))
		match how:
			"run": _click(t, _screen._run)
			"step": _click(t, _screen._step)
			"fast": _click(t, _screen._fast)
			"Ctrl+Enter": _press(t, KEY_ENTER, true)
			_: _press(t, OS.find_keycode_from_string(how))
		await t.process_frame
		if how in ["step", "F6"]:
			_click(t, _screen._fast)
		await _until_done(t)
		await t.process_frame
		t._expect(_open_sheets() == ["result"] and _log().count(NOT_SAVED) == 1, "sheets: %s with a failed save is one message -> %d" % [how, _log().count(NOT_SAVED)])
		DirAccess.remove_absolute(path.path_join("x"))
		DirAccess.remove_absolute(path)
		await _close()
		_wipe(ROOT.path_join("blocked"))


func test_empty_block(t: SceneTree) -> void:
	await _start(t, "empty", STEP_6)
	var put_in := "들여쓴 줄에 실행할 명령을 넣어 주세요."
	var indent := "':' 다음 줄은 한 칸 더 들여써야 해요 (스페이스 4칸)."
	_screen.code.text = ""
	for button: Button in _screen.cards._cards:
		if button.text.begins_with("if "):
			_click(t, button)
	for more: String in ["", "    "]:
		if more != "":  # else it would replace the selected condition
			_edit.insert_text_at_caret(more)
		_click(t, _screen._fast)
		await _until_done(t)
		t._expect(_screen.code.log_text().ends_with(put_in), "sheets: an empty block asks for a command -> %s" % _screen.code.log_text())
	for code: String in ["if on_apple():\npick()", "if on_apple():", "if on_apple():\n", "repeat 2:\n    if on_apple():\n    pick()", "repeat 2:\n    if on_apple():\n    "]:
		_screen.code.text = code
		_click(t, _screen._fast)
		await _until_done(t)
		t._expect(_screen.code.log_text().ends_with(indent), "sheets: %s is not indented -> %s" % [code.c_escape(), _screen.code.log_text()])
	_screen.code.text = "repeat 2:\n    if on_apple():\n        "
	_click(t, _screen._fast)
	t._expect(_screen.code.log_text().ends_with(put_in), "sheets: also in a block in a block")


# --- Intro with sheets and held Space (I1, I2, I3) ------------------------------


func _start_intro(t: SceneTree, folder: String, index: int) -> void:
	await _close()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(ROOT.path_join(folder))
	t.root.add_child(_main)
	_screen = _main.screen
	_edit = _screen.code.edit
	_main._sfx.muted = true
	_screen.speed = 10.0
	_main.open_level(index)
	await t.process_frame


func test_intro_pauses_behind_sheets(t: SceneTree) -> void:
	var old_scale := Engine.time_scale
	Engine.time_scale = 8.0

	# I1: [지도] on fresh level 3 pauses intro; closing via Esc resumes and then shows turn_right() card.
	await _start_intro(t, "i1_list", STEP_3)
	var lines3: Array = Dialogue.for_level(STEP_3)["intro"]
	t._expect(_screen.request.in_intro() and _screen.request.shown_text() == lines3[0], "i1: level 3 starts at intro line 1")
	_click(t, _screen._list)
	t._expect(_open_sheets() == ["list"], "i1: list open over level 3 intro")
	await t.create_timer(6.0).timeout
	_press(t, KEY_ESCAPE)
	t._expect(_open_sheets().is_empty() and _screen.request.in_intro() and _screen.request.shown_text() == lines3[0],
			"i1: after closing list, intro is still paused on line 1 -> %s" % _screen.request.shown_text())
	await t.create_timer(RequestPanel.reading_time(lines3[0]) + RequestPanel.reading_time(lines3[1]) + 0.5).timeout
	t._expect(not _screen.request.in_intro() and _open_sheets() == ["card"] and _screen.book.label() == "turn_right()",
			"i1: resumed intro finishes and opens turn_right() card -> %s" % [_open_sheets()])

	# I1: [명령 책] on fresh level 6 pauses intro; closing resumes and then opens if ...: card.
	await _start_intro(t, "i1_book", STEP_6)
	var lines6: Array = Dialogue.for_level(STEP_6)["intro"]
	_click(t, _screen.cards._book)
	t._expect(_open_sheets() == ["book"], "i1: book open over level 6 intro")
	await t.create_timer(6.0).timeout
	_press(t, KEY_ESCAPE)
	t._expect(_open_sheets().is_empty() and _screen.request.in_intro() and _screen.request.shown_text() == lines6[0],
			"i1: after closing book, level 6 intro resumes from line 1")
	await t.create_timer(RequestPanel.reading_time(lines6[0]) + RequestPanel.reading_time(lines6[1]) + 0.5).timeout
	t._expect(not _screen.request.in_intro() and _open_sheets() == ["card"] and _screen.book.label() == "if ...:",
			"i1: resumed level 6 intro opens if ...: card -> %s" % [_open_sheets()])

	# I1: choosing another level in [지도] during intro never flashes the old level's card in the gap.
	await _start_intro(t, "i1_switch", STEP_6)
	var opened_cards: Array[int] = []
	_screen.book.opened.connect(func() -> void:
		if _screen.book.showing() == "card":
			opened_cards.append(_screen.book._index))
	_click(t, _screen._list)
	await t.create_timer(6.0).timeout
	_click(t, _row(STEP_24))
	t._expect(_main._level_index == STEP_24 and _screen.request.in_intro() and opened_cards.is_empty(),
			"i1: switching level from list shows no old card in the gap -> %s" % [opened_cards])
	_screen.request.skip_intro()
	t._expect(opened_cards == [STEP_24] and _open_sheets() == ["card"] and _screen.book.label() == "d[키]",
			"i1: only the destination card opens -> %s" % [opened_cards])

	# I2: folded kind sheet on fresh level 24 pauses intro for both timer and Space.
	await _start_intro(t, "i2_kind", STEP_24)
	var lines24: Array = Dialogue.for_level(STEP_24)["intro"]
	_click(t, _screen.cards._fold)
	_click(t, _screen.cards._cards[0])
	t._expect(_open_sheets() == ["kind"], "i2: kind sheet open on fresh 24")
	await t.create_timer(6.0).timeout
	t._expect(_open_sheets() == ["kind"] and _screen.request.in_intro() and _screen.request.shown_text() == lines24[0],
			"i2: timer does not advance intro or open card over kind sheet -> %s" % [_open_sheets()])
	_edit.release_focus()
	_press(t, KEY_SPACE)
	_press(t, KEY_SPACE)
	t._expect(_open_sheets() == ["kind"] and _screen.request.in_intro() and _screen.request.shown_text() == lines24[0],
			"i2: Space does not advance intro behind kind sheet -> %s" % [_open_sheets()])
	_press(t, KEY_ESCAPE)
	t._expect(_open_sheets().is_empty() and _screen.request.in_intro(), "i2: closing kind sheet resumes intro")
	await t.create_timer(RequestPanel.reading_time(lines24[0]) + RequestPanel.reading_time(lines24[1]) + 0.5).timeout
	t._expect(not _screen.request.in_intro() and _open_sheets() == ["card"] and _screen.book.label() == "d[키]",
			"i2: after kind closes, intro finishes and opens d[키] card -> %s" % [_open_sheets()])

	# I1/I2: all-values sheet pauses intro while open and resumes when closed.
	await _start_intro(t, "i2_values", STEP_3)
	var many: Array = []
	for name in NAMES.split(" "):
		many.append({"name": name, "value": many.size() + 1})
	_screen.values.show_values({"scope": "", "values": many})
	_click(t, _screen.values._rest)
	t._expect(_open_sheets() == ["values"], "i2: all-values sheet open over level 3 intro")
	await t.create_timer(6.0).timeout
	if _focus(t) != null:
		_focus(t).release_focus()
	_press(t, KEY_SPACE)
	t._expect(_open_sheets() == ["values"] and _screen.request.in_intro() and _screen.request.shown_text() == lines3[0],
			"i2: all-values sheet pauses intro for timer and Space")
	_press(t, KEY_ESCAPE)
	await t.create_timer(RequestPanel.reading_time(lines3[0]) + RequestPanel.reading_time(lines3[1]) + 0.5).timeout
	t._expect(not _screen.request.in_intro() and _open_sheets() == ["card"] and _screen.book.label() == "turn_right()",
			"i2: closing all-values resumes intro and opens turn_right() card")

	Engine.time_scale = old_scale


func test_intro_held_space(t: SceneTree) -> void:
	# I3: reported route on fresh level 3 — focus off editor via keyboard, Space to line 2, hold Space to finish intro.
	await _start_intro(t, "i3_space", STEP_3)
	_screen.cards._fold.grab_focus()
	await t.process_frame
	t._expect(not _edit.has_focus() and _screen.request.in_intro(), "i3: focus off editor during intro")
	_press(t, KEY_SPACE)
	t._expect(_screen.request.in_intro() and _screen.code.text == "", "i3: first Space moves to line 2")
	_key(t, KEY_SPACE, true, false)
	t._expect(not _screen.request.in_intro() and _open_sheets() == ["card"] and _edit.has_focus(),
			"i3: second Space finishes intro, opens card, focuses editor")
	for i in 4:
		_key(t, KEY_SPACE, true, true)
	_key(t, KEY_SPACE, false, false)
	t._expect(_screen.code.text == "", "i3: held Space repeats insert no blanks -> %s" % [_screen.code.text])
	# Type move() and press F7: runs cleanly without indentation error.
	for ch in "move()":
		var ev := InputEventKey.new()
		ev.unicode = ch.unicode_at(0)
		ev.pressed = true
		t.root.push_input(ev, true)
	_press(t, KEY_F7)
	await _until_done(t)
	t._expect(not _screen.code.log_text().contains("들여쓰"), "i3: no indentation error -> %s" % _screen.code.log_text())
	# A fresh Space press afterwards inserts a blank normally.
	var before: String = _screen.code.text
	_press(t, KEY_SPACE)
	t._expect(_screen.code.text.length() == before.length() + 1, "i3: fresh Space after release types a blank -> %s" % [_screen.code.text])


## The click under the program, the number and the condition, followed at once by everything the game can do.
func test_way_out(t: SceneTree) -> void:
	var start := "repeat 3:\n    move()"
	for what: String in ["click", "number", "condition"]:
		var made: String = {"click": start + "\n", "number": start + "\n    repeat 3:\n        ", "condition": start + "\n    if on_apple():\n        "}[what]
		for after: String in ["run", "step", "reset", "level", "undo"]:
			await _start(t, "way", STEP_6, start)
			_edit.grab_focus()
			match what:
				"click": _click(t, _screen.code.way_out_rect())
				"number": _click(t, _command("repeat N:"))
				"condition": _click(t, _command("on_apple()"))
			t._expect(_screen.code.text == made, "sheets: %s -> %s" % [what, [_screen.code.text]])
			var wanted := made
			match after:
				"run":
					_click(t, _screen._fast)
					await _until_done(t)
				"step":
					_press(t, KEY_F6)
					await t.process_frame
					t._expect(not _main._running or _screen.code.way_out_text() == "", "sheets: no way out while it runs")
					_press(t, KEY_ESCAPE)
					await _until_done(t)
				"reset": _click(t, _screen._reset)
				"level":
					_main.open_level(STEP_4)
					t._expect(_screen.code.text == Levels.ALL[STEP_4]["starter"] and _screen.code.log_text().begins_with("코드를 적고"), "sheets: another level begins with its own words")
					_main.open_level(STEP_6)
				"undo":
					_press(t, KEY_Z, true)
					wanted = start
			await t.process_frame
			t._expect(_screen.code.text == wanted, "sheets: %s, then %s: the code is right -> %s" % [what, after, [_screen.code.text]])
			if after in ["run", "level"]:
				t._expect(_saved("way", STEP_6) == wanted, "sheets: and saved without the help")
			await _close()
			_wipe(ROOT.path_join("way"))


func _command(label: String) -> Button:
	for button: Button in _screen.cards._cards:
		if button.text == label:
			return button
	return null


## The mouse goes down under the code, a run comes and goes, and only then the button is let go.
func test_run_under_a_press(t: SceneTree) -> void:
	var program := "repeat 4:\n    move()"
	for how: String in ["fast", "step", "solved"]:
		var index := STEP_6 if how == "solved" else 4
		var code := "repeat 8:\n    move()\n    if on_apple():\n        pick()" if how == "solved" else program
		await _start(t, "press_" + how, index, code)
		_edit.grab_focus()
		_click(t, _command("pick()"))
		_press(t, KEY_Z, true)
		await t.process_frame
		t._expect(_screen.code.text == code and _edit.has_redo(), "sheets: %s, something to redo -> %s" % [how, [_screen.code.text]])
		var at: Vector2 = _screen.code.way_out_rect().get_center()
		_button(t, at, true)
		if how == "step":
			_press(t, KEY_F6)
			await t.process_frame
			_press(t, KEY_ESCAPE)
		else:
			_press(t, KEY_F7)
		await _until_done(t)
		var marked := _screen.code._error_line
		_button(t, at, false)
		await t.process_frame
		t._expect(_screen.code.text == code and _edit.has_redo(), "sheets: %s under a press, letting go writes nothing -> %s" % [how, [_screen.code.text]])
		t._expect(_screen.code._error_line == marked and (marked >= 0) == (how == "fast"), "sheets: %s, the red line stays (%d)" % [how, marked])
		t._expect(_screen.result.visible == (how == "solved"), "sheets: %s, the result" % how)


func _button(t: SceneTree, at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	t.root.push_input(event, true)
