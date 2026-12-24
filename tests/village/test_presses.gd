extends "res://tests/sheets_kit.gd"
## What a double-click and a held key do while sheets come and go, in the real scene and only with real events.

const NOT_SAVED := "저장하지 못했어요. 선생님께 알려 주세요."


func run(t: SceneTree) -> void:
	await _begin(t)
	await test_double_click_on_next(t)
	await test_double_click_on_run(t)
	await test_double_click_on_openers(t)
	await test_double_click_beside(t)
	await test_double_click_on_cards(t)
	await test_guard_forgets(t)
	await test_held_enter_on_next(t)
	await test_held_run_key(t)
	await test_one_message(t)
	await test_intro_held_space(t)
	await _end(t)
	t.done()


func _double_click(t: SceneTree, on: Variant) -> void:
	var at: Vector2 = on.get_global_rect().get_center() if on is Control else on
	_click(t, at)
	await t.process_frame
	await t.process_frame
	_click(t, at, true)
	await t.process_frame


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
		_wipe(_root.path_join("next"))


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
		_wipe(_root.path_join("held"))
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
		var path: String = _root.path_join("blocked/students/%s.cfg.tmp" % _main.progress.student_id())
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
		_wipe(_root.path_join("blocked"))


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
