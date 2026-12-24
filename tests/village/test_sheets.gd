extends "res://tests/sheets_kit.gd"
## The sheets over the level screen, the focus and the way out of a block, in the real scene and only with real events.


func run(t: SceneTree) -> void:
	await _begin(t)
	await test_list_keeps_the_keys(t)
	await test_list_gives_the_focus_back(t)
	await test_list_opened_twice(t)
	await test_focus_after_buttons(t)
	await test_focus_after_keys(t)
	await test_result_and_values(t)
	await test_kind_and_book(t)
	await test_one_sheet(t)
	await test_empty_block(t)
	await test_intro_pauses_behind_sheets(t)
	await test_way_out(t)
	await test_run_under_a_press(t)
	await _end(t, true)
	t.done()


## Collects the errors that the engine only writes to its log.
class Errors:
	extends Logger
	var found: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
			_error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		found.append(code + " " + rationale)


func _focus(t: SceneTree) -> Control:
	return t.root.gui_get_focus_owner()


func _saved(folder: String, index: int) -> String:
	var p := Progress.new(_root.path_join(folder))
	p.open_student(p.students()[0]["id"])
	return p.code(index)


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
			_wipe(_root.path_join("way"))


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
