extends "res://tests/game_kit.gd"
## The whole game in its real scene: opening levels, running, judging, the command book.


func run(t: SceneTree) -> void:
	await _begin(t)
	await test_first_start(t)
	await test_goal_note(t)
	await test_solutions(t)
	await test_hidden_map(t)
	await test_replay_can_be_stopped(t)
	await test_syntax_error(t)
	await test_syntax_error_after_the_second_robot(t)
	await test_error_in_a_run(t)
	await test_values(t)
	await test_step_log(t)
	await test_faces(t)
	await test_faces_in_a_fast_run(t)
	await test_endless_loop(t)
	await test_no_level_change_in_a_run(t)
	await test_leaves_the_tree_in_a_run(t)
	await test_leaves_the_tree_in_two_pauses(t)
	await test_smaller_window_in_a_run(t)
	await test_hints_and_tips(t)
	await test_input(t)
	await test_long_code_runs_fast(t)
	await test_loops_on_the_screen(t)
	await test_command_book(t)
	await test_error_examples(t)
	await _end(t, true)
	t.done()


# --- Checks ---------------------------------------------------------------------


func test_first_start(t: SceneTree) -> void:
	t._expect(load("res://scripts/main.gd").SAVE_FOLDER == "user://review/", "game: the review build has its own folder")
	await _start(t, "first")
	var p: Progress = _main.progress
	t._expect(p.student_name() == "검수" and p.students().size() == 1, "game: the review student is there")
	var open := range(Levels.ALL.size()).filter(p.unlocked)
	t._expect(open == [0, 1, 2, 3, 4, 5, 6, 7, STEP_24], "game: levels 1 to 8 and 24 are open -> %s" % [open])
	t._expect(_main._level_index == STEP_1 and _main.screen.stage.plan.has("cell"), "game: starts with level 1")
	t._expect(t.root.title == "코드 빌리지" and t.root.min_size == Vector2i(1280, 720), "game: title and smallest window")
	t._expect(_main.screen.cards._book.visible, "game: the command book is available")
	await _open(t, STEP_6, Levels.ALL[STEP_6]["solution"])
	await _main.start_run(false, true)
	t._expect(p.star_mask(STEP_6) == 7, "game: level 6 solved")
	await _start(t, "first")
	p = _main.progress
	t._expect(p.students().size() == 1 and p.student_name() == "검수" and p.star_mask(STEP_6) == 7, "game: the same student after a new start %s" % [p.students()])
	t._expect(_main._level_index == STEP_6 and _main.screen.code.text == Levels.ALL[STEP_6]["solution"], "game: level and code are back")
	_main.screen.list_pressed.emit()
	t._expect(_main._list.visible and _main._list._rows.get_child_count() == 9, "game: the list has nine levels")
	_main._list._choose(STEP_24)
	t._expect(_main._level_index == STEP_24 and not _main._list.visible, "game: opens from the list")


func test_goal_note(t: SceneTree) -> void:
	await _start(t, "note")
	var note: Node2D = _main.screen.stage._map_things.note
	t._expect(_main._level_index == STEP_1 and note.visible, "game: the first level says where the goal is")
	await _open(t, STEP_1, "move()\n")
	await _main.start_run(false)
	t._expect(note.visible, "game: also after a run that failed")
	var gone := [false]
	_main.screen.stage.villager.mood_changed.connect(func(kind: String) -> void: gone[0] = kind == "happy" and not note.visible)
	await _open(t, STEP_1, Levels.ALL[STEP_1]["solution"])
	await _main.start_run(false)
	t._expect(gone[0] and not note.visible, "game: solved, the note is gone at that moment")
	_main.open_level(STEP_3)
	_main.open_level(STEP_1)
	t._expect(not note.visible, "game: and does not come back")
	await _start(t, "note")
	_main.open_level(STEP_1)
	t._expect(not _main.screen.stage._map_things.note.visible, "game: nor after a new start")


func test_command_book(t: SceneTree) -> void:
	await _start(t, "book")
	if _main._level_index != STEP_3:
		_main.open_level(STEP_3)
	_main.screen.request.skip_intro()
	var screen: LevelScreen = _main.screen
	var book := screen.book
	var edit := screen.code.edit
	t._expect(book.showing() == "card" and book.label() == "turn_right()" and book._page._board._host != null,
			"game: the new turn plays once")
	t._expect(edit.has_focus() and not _main.progress.seen_card(STEP_3), "game: focus stays in code, seen only on close")
	screen.code.text = ""
	var m := InputEventKey.new()
	m.keycode = KEY_M
	m.unicode = 109
	m.pressed = true
	t.root.push_input(m)
	t._expect(edit.text == "m" and book.visible, "game: typing under a card")
	screen.code.text = "move()"
	_press(t, KEY_F5)
	t._expect(_main._running and not book.visible and _main.progress.seen_card(STEP_3), "game: F5 closes and runs")
	await _until_done(t)
	book.open_card(STEP_3)
	screen.code.text = "mo"
	edit.set_caret_column(2)
	edit.request_code_completion(true)
	t._expect(screen.code.completing(), "game: completion above the card")
	_press(t, KEY_ESCAPE)
	t._expect(not screen.code.completing() and book.visible, "game: Esc closes completion first")
	_press(t, KEY_ESCAPE)
	t._expect(not book.visible and _robot().cell == Vector2(2, 1), "game: Esc closes just the card")
	_main.open_level(STEP_3)
	screen.request.skip_intro()
	t._expect(not book.visible, "game: seen card stays closed")
	book.open_card(STEP_3)
	var villager := screen.stage.villager.global_position - Vector2(0, 20)
	t._expect(screen.stage._is_villager_at(villager) and not book.get_rect().has_point(villager), "game: villager beside the card")
	_click(t, villager)
	t._expect(not book.visible and _main._hint_stage == 0, "game: the closing click does not reach the villager")
	_main.open_level(STEP_6)
	screen.request.skip_intro()
	_click(t, edit.get_global_rect().get_center())
	var outside := screen.stage.area.end - Vector2(20, 20)
	_click(t, outside, MOUSE_BUTTON_WHEEL_DOWN)
	_click(t, outside, MOUSE_BUTTON_RIGHT)
	t._expect(book.showing() == "card", "game: editor, scroll and right click leave the card up")
	_click(t, outside)
	t._expect(not book.visible and edit.has_focus(), "game: the village closes the card and restores focus")
	book.open_card(STEP_6)
	screen.code.text = "move()\nmove()"
	_press(t, KEY_F6)
	t._expect(not book.visible and _main._running, "game: one F6 closes and begins stepping")
	await t.create_timer(0.25).timeout
	var before := _robot().cell
	_click(t, screen.cards._book.get_global_rect().get_center())
	t._expect(book.showing() == "book" and _main._running, "game: open the book while stepping")
	for key: Key in [KEY_DOWN, KEY_UP, KEY_LEFT, KEY_RIGHT]:
		book._buttons["if ...:"].grab_focus()
		for i in 12:
			_press(t, key)
			if not book.is_ancestor_of(t.root.gui_get_focus_owner()):
				break
		t._expect(book.is_ancestor_of(t.root.gui_get_focus_owner()), "game: arrows stay in the book, %s" % OS.get_keycode_string(key))
	book._buttons["if ...:"].grab_focus()
	for i in 14:
		_press(t, KEY_TAB)
		t._expect(book.is_ancestor_of(t.root.gui_get_focus_owner()), "game: Tab stays in the book")
	book._page.replay_button().pressed.emit()
	await t.create_timer(0.6).timeout
	t._expect(book._page._board._host != null and _robot().cell == before and _main.progress.stars(STEP_6) == 0,
			"game: example and student run independently")
	_click(t, screen.cards._book.get_global_rect().get_center())
	t._expect(not book.visible and edit.has_focus() and book._page._board._host == null, "game: toggle stops demo and restores focus")
	_press(t, KEY_F7)
	await _until_done(t)
	await _book_during_run(t)
	_main.progress.add_stars(STEP_24, 1)
	screen.book_pressed.emit()
	book._page.replay_button().pressed.emit()
	_main.open_level(STEP_24)
	t._expect(not book.visible and not _main.progress.seen_card(STEP_24) and book._page._board._host == null,
			"game: level change stops playback, stars skip the card")
	screen.book_pressed.emit()
	book._page.replay_button().pressed.emit()
	screen.code.text = "mvoe()"
	_press(t, KEY_F7)
	t._expect(not book.visible and edit.has_focus() and book._page._board._host == null, "game: fast run closes book")
	_main._load_level(8, false)
	screen.code.text = ""
	_click(t, screen.request._banned.get_global_rect().get_center())
	t._expect(book.showing() == "book" and "at_goal()" in book._banned.text, "game: banned line opens the book")
	_click(t, book._close.get_global_rect().get_center())
	t.root.push_input(m)
	t._expect(not book.visible and edit.has_focus() and edit.text == "m", "game: immediate typing after closing the book")
	for number in [21, 22, 23]:
		_main._load_level(Levels.order()[number - 1], false)
		_click(t, screen.request._banned.get_global_rect().get_center())
		await _frames(t, 4)
		t._expect(book.showing() == "book" and book._banned.is_visible_in_tree()
				and book._list.get_global_rect().encloses(book._banned.get_global_rect()),
				"game: level %d banned link scrolls to all banned commands" % number)
	_main._load_level(3, false)
	screen.code.text = "move()"
	await _main.start_run(false, true)
	_main._show_new_card()
	t._expect(not book.visible and not _main.progress.seen_card(3), "game: a run during the introduction skips the card this time")
	_main._load_level(3)
	screen.request.skip_intro()
	t._expect(book.showing() == "card", "game: the skipped card is still due on the next visit")


func _book_during_run(t: SceneTree) -> void:
	var screen: LevelScreen = _main.screen
	for keyboard: bool in [true, false]:
		for key: Key in [KEY_F5, KEY_F6, KEY_F7]:
			screen.code.text = "move()\nmove()\nmove()"
			_main.start_run(true)
			await t.create_timer(0.2).timeout
			screen.book_pressed.emit()
			screen.book._page.replay_button().pressed.emit()
			t._expect(_main._running and screen.book.visible, "game: book above a paused program")
			if keyboard:
				_press(t, key)
			else:
				var button: Button = {KEY_F5: screen._run, KEY_F6: screen._step, KEY_F7: screen._fast}[key]
				_click(t, button.get_global_rect().get_center())
			t._expect(not screen.book.visible and screen.book._page._board._host == null,
					"game: %s %s closes the book during a run" % [OS.get_keycode_string(key), "key" if keyboard else "button"])
			screen.book.close()
			_main._on_reset_pressed()
			await _until_done(t)


func test_error_examples(t: SceneTree) -> void:
	await _start(t, "examples")
	await _open(t, STEP_6, "mvoe()")
	var request: RequestPanel = _main.screen.request
	for i in 2:
		await _main.start_run(false, true)
	t._expect(not request._example.visible, "game: no match for mvoe()")
	for code in ["if on_apple()", "if  on_apple()"]:
		_main.screen.code.text = code
		await _main.start_run(false, true)
		t._expect(not request._example.visible, "game: changed text starts over")
		_main.screen.code.text = "# comment\n" + code
		await _main.start_run(false, true)
		t._expect(request._example.visible, "game: the same error one line lower offers an example")
		request._example.pressed.emit()
		t._expect(_main.screen.book.label() == "if ...:", "game: show the first matching command")
	request.back_to_request()
	t._expect(not request._example.visible, "game: back to request removes the example button")
	_main.screen.code.text = "move()"
	await _main.start_run(false, true)
	_main.screen.code.text = "\nif  on_apple()"
	await _main.start_run(false, true)
	t._expect(not request._example.visible, "game: an intervening run without an error starts over")


func test_solutions(t: SceneTree) -> void:
	for fast: bool in [false, true]:
		await _start(t, "solutions_fast" if fast else "solutions")
		for index: int in [STEP_3, STEP_6, STEP_24]:
			await _open(t, index, Levels.ALL[index]["solution"])
			await _main.start_run(false, fast)
			var name := "game: %s%s" % [Levels.title(index), ", fast" if fast else ""]
			t._expect(_main.progress.star_mask(index) == 7, "%s: three stars" % name)
			t._expect(_robot().cell == Vector2(_main._world.goal), "%s: the robot is at the goal" % name)
			t._expect(_main.screen.stage.trails().size() == (0 if fast else 3), "%s: wheel tracks" % name)
			t._expect(_robot().face_kind == "happy" and _main.screen.stage._items.is_empty(), "%s: happy, and nothing lies there any more" % name)
			t._expect(_main.screen.request.shown_text() == Dialogue.for_level(index)["success"].replace("[code]", "").replace("[/code]", ""), "%s: the villager is glad" % name)
			t._expect(_main.screen.star_lines().all(func(s: Array) -> bool: return s[2] and not s[3]), "%s: the stars are painted" % name)
			t._expect(_main.screen.code.log_text().begins_with("성공! 코드"), "%s: lines and count in the log" % name)
			t._expect(_main.screen.code.editable and not _main._running, "%s: over" % name)


func test_hidden_map(t: SceneTree) -> void:
	await _start(t, "hidden")
	await _open(t, STEP_6, FIRST_MAP_ONLY)
	var worry := [false]
	_main.screen.stage.villager.mood_changed.connect(func(kind: String) -> void: worry[0] = worry[0] or kind == "worry")
	await _main.start_run(false)
	t._expect(_main.progress.star_mask(STEP_6) == 0, "game: no star when another map fails")
	t._expect(_main._map_index == 1 and _main.screen.meter().path_text() == "확인할 길 2 / 3", "game: the map that fails is open")
	t._expect(_log().contains("그 경우로 다시 실행해 볼게요.") and _log().count("실행!") == 2, "game: and it ran there")
	t._expect(worry[0] and _main.screen.request.tag_text() == "다시 볼까요", "game: the villager explains")
	t._expect(not _main._running and _main.screen.code.editable, "game: the second run is over")
	t._expect(_main.screen.code._error_line >= 0 and _main.screen.code._running_line == -1, "game: the wrong line is marked")
	_main.open_level(STEP_3)
	_main.open_level(STEP_6)
	t._expect(_main._map_index == 0, "game: opened again it shows the first map")


func test_replay_can_be_stopped(t: SceneTree) -> void:
	await _start(t, "replay")
	await _open(t, STEP_6, FIRST_MAP_ONLY)
	_main.start_run(false, true)
	while not (_main._replay_pending and not _main._running):
		await t.process_frame
	_main.screen.list_pressed.emit()
	await t.create_timer(1.4).timeout
	t._expect(not _main._running and _log().count("실행!") == 1, "game: no second run behind the list")
	_main._list.close()


func test_syntax_error(t: SceneTree) -> void:
	await _start(t, "syntax")
	await _open(t, STEP_3, "move(\n")
	await _main.start_run(false)
	t._expect(_main.screen.code._error_line == 0 and _at_start(), "game: wrong line marked, the robot stays")
	t._expect(_main.screen.code.log_text().begins_with("1번째 줄: ") and not _main._running, "game: the message names the line")
	t._expect(_main.screen.request.tag_text() == "다시 볼까요" and _main.screen.request._mood == "worry", "game: the villager is worried")


func test_syntax_error_after_the_second_robot(t: SceneTree) -> void:
	await _start(t, "two")
	_main._load_level(Levels.ALL.find_custom(func(level: Dictionary) -> bool: return "R" in "".join(level["map"])))
	_main.screen.code.text = "a, b = robots()\nb.turn_left()\n"
	await _main.start_run(false, true)
	t._expect(_main._talker == 1, "game: the second robot got the last command")
	_main.screen.code.text = "move(\n"
	await _main.start_run(false)
	t._expect(_robot().face_kind == "error" and _main.screen.stage.robot(1).face_kind == "idle", "game: the second robot has nothing to do with a syntax error")


func test_error_in_a_run(t: SceneTree) -> void:
	await _start(t, "error")
	for fast: bool in [false, true]:
		await _open(t, STEP_3, "move()\nmove()\nmove()\nmove()\n")
		await _main.start_run(false, fast)
		var code: CodePanel = _main.screen.code
		t._expect(code._error_line == 2 and code._running_line == -1, "game: only the wrong line is marked (fast %s)" % fast)
		t._expect(code.edit.get_line_background_color(2) == CodePanel.ERROR_LINE, "game: in coral (fast %s)" % fast)
		t._expect(_robot().face_kind == "error" and _robot().cell == Vector2(3, 1), "game: the robot stands where it bumped (fast %s)" % fast)
		await _frames(t, 3)
		t._expect(code._error_line == 2 and code._running_line == -1, "game: and it stays so (fast %s)" % fast)


func test_values(t: SceneTree) -> void:
	await _start(t, "values")
	await _open(t, STEP_24, Levels.ALL[STEP_24]["solution"])
	_main.start_run(true)
	await _frames(t, 2)
	t._expect(_main.screen.values.fitted() == ["count = {}"], "game: the value after one step %s" % [_main.screen.values.fitted()])
	for i in 200:
		if not _main._running:
			break
		_main.screen.step_pressed.emit()
		await _frames(t, 1)
	await _until_done(t)
	t._expect(_main.screen.values.fitted().any(func(s: String) -> bool: return s.begins_with("count = {'apple': 2")), "game: the values stay after the run %s" % [_main.screen.values.fitted()])
	_main.screen.reset_pressed.emit()
	t._expect(_main.screen.values.fitted().is_empty() and _at_start(), "game: from the start again without values")


## As in the approved picture: the line, its result and the log entry are there together.
func test_step_log(t: SceneTree) -> void:
	await _start(t, "log")
	await _open(t, STEP_24, Levels.ALL[STEP_24]["solution"])
	_main.start_run(true)
	await _frames(t, 2)
	var code: CodePanel = _main.screen.code
	t._expect(code._running_line == 1 and code.result_text() == "참" and code.log_text() == "2번째 줄: not at_goal() → 참", "game: line, result, log -> %s" % code.log_text())
	t._expect(_robot().face_text_shown == "참", "game: and the face")
	_main.screen.step_pressed.emit()
	await _frames(t, 2)
	t._expect(code._running_line == 2 and code.result_text() == "", "game: the result goes with its line")
	_main.screen.reset_pressed.emit()
	await _until_done(t)


func test_faces(t: SceneTree) -> void:
	await _start(t, "faces")
	await _open(t, STEP_6, Levels.ALL[STEP_6]["solution"])
	_main.screen.speed = 2.0
	var seen := {}
	var see := func(_kind: String, text: String) -> void: seen[text] = true
	_robot().face_changed.connect(see)
	await _main.start_run(false)
	t._expect(seen.has("참") and seen.has("거짓"), "game: both results on the face %s" % [seen.keys()])
	t._expect(not _log().contains("→"), "game: no conditions in the log")
	_main.screen.speed = 10.0
	seen.clear()
	await _open(t, STEP_3, "n = 0\nwhile n < 2:\n    n += 1\n    move()\nturn_right()\n")
	await _main.start_run(false)
	t._expect(seen.has("1") and seen.has("2"), "game: numbers on the face %s" % [seen.keys()])


## The face, like line and values, shows the moment that is drawn.
func test_faces_in_a_fast_run(t: SceneTree) -> void:
	await _start(t, "fastfaces")
	await _open(t, STEP_3, "n = 0\nwhile n < 300:\n    n += 1\n    turn_left()\n")
	var seen := {}
	_robot().face_changed.connect(func(_kind: String, text: String) -> void: seen[text] = true)
	await _main.start_run(false, true)
	t._expect(seen.keys().any(func(text: String) -> bool: return text.is_valid_int()), "game: numbers on the face in a fast run %s" % [seen.keys()])
	t._expect(_robot().face_kind == "error", "game: and at its end the face of the result")


func test_endless_loop(t: SceneTree) -> void:
	await _start(t, "endless")
	await _open(t, STEP_3, "while True: pass")
	for fast: bool in [false, true]:
		await _main.start_run(false, fast)
		t._expect(not _main._running and _main.screen.code.log_text().contains("너무 길어요"), "game: an endless loop ends")
	_main.screen.code.text = "while True:\n    turn_left()\n"
	_main.start_run(false, true)
	await _until_done(t)
	t._expect(_main.screen.code.log_text().contains("너무 길어요"), "game: also one with commands")


func test_no_level_change_in_a_run(t: SceneTree) -> void:
	await _start(t, "change")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main.start_run(false)
	_main.open_level(STEP_24)
	_main.screen.list_pressed.emit()
	t._expect(_main._level_index == STEP_3 and not _main._list.visible, "game: no other level in a run")
	await _until_done(t)
	_main.open_level(3)
	t._expect(_main._level_index == 3, "game: a star opens the next one")
	_main.open_level(STEP_24)
	t._expect(_main._level_index == STEP_24 and _main.screen.code.text == Levels.ALL[STEP_24]["starter"], "game: after it, another one with its own code")
	_main.open_level(30)
	t._expect(_main._level_index == STEP_24, "game: a locked one stays closed")


func test_leaves_the_tree_in_a_run(t: SceneTree) -> void:
	for how: String in ["run", "step", "pause", "fast"]:
		await _start(t, "leaves")
		await _open(t, STEP_3, "while True:\n    %s\n" % ("say('a')" if how == "pause" else "turn_left()"))
		_main.start_run(how == "step", how == "fast")
		await _frames(t, 1 if how == "fast" else 3)
		t._expect(_main._running, "game: a run is on (%s)" % how)
		t.root.remove_child(_main)
		t._expect(not _main._running, "game: the run ends with the window (%s)" % how)
		_main.free()
		_main = null


## The pause before the second run, and say() of a program that was started during it.
func test_leaves_the_tree_in_two_pauses(t: SceneTree) -> void:
	await _start(t, "pauses")
	await _open(t, STEP_6, FIRST_MAP_ONLY)
	var over := [false]
	var first := func() -> void:
		await _main.start_run(false, true)
		over[0] = true
	first.call()
	while not (_main._replay_pending and not _main._running):
		await t.process_frame
	_main.screen.code.text = "say('a')\nsay('b')\n"
	_main.screen.run_pressed.emit()
	await _frames(t, 2)
	t._expect(_main._running and not over[0], "game: two pauses at once")
	t.root.remove_child(_main)
	t._expect(not _main._running and over[0], "game: both end with the window")
	_main.free()
	_main = null


func test_smaller_window_in_a_run(t: SceneTree) -> void:
	await _start(t, "smaller")
	await _open(t, STEP_6, Levels.ALL[STEP_6]["solution"])
	_main.start_run(false)
	await _frames(t, 5)
	t.root.size = Vector2i(1280, 720)
	await _until_done(t)
	t._expect(_main.progress.star_mask(STEP_6) == 7 and _robot().cell == Vector2(_main._world.goal), "game: a smaller window does not stop a run")
	t.root.size = Vector2i(1600, 900)
	await _frames(t, 2)


func test_hints_and_tips(t: SceneTree) -> void:
	await _start(t, "hints")
	await _open(t, STEP_6, "")
	var tags: Array = []
	for i in 4:
		if i == 1:
			_main.screen.stage.villager_pressed.emit()
		else:
			_main.screen.hint_pressed.emit()
		tags.append(_main.screen.request.tag_text())
	t._expect(tags == ["힌트 1/3", "힌트 2/3", "힌트 3/3", "힌트 3/3"], "game: hints one after another %s" % [tags])
	await _open(t, STEP_3, "turn_left()\nturn_right()\n" + Levels.ALL[STEP_3]["solution"])
	t._expect(_main._hint_stage == 0, "game: another level starts with its first hint")
	await _main.start_run(false, true)
	var text: String = _main.screen.request.shown_text()
	t._expect(_main.progress.star_mask(STEP_3) == 1 and _main.screen.request.tag_text() == "다시 볼까요", "game: one star, and a tip")
	t._expect(text.begins_with(Dialogue.for_level(STEP_3)["success"]) and text.length() > 40, "game: the tip -> %s" % text)
	_main.screen.code.text = "move()\n"
	await _main.start_run(false, true)
	t._expect(_main.screen.request.tag_text() == "다시 볼까요" and _main.screen.request._mood == "worry", "game: not there yet")
	t._expect(_main.screen.code.log_text() == "코드가 끝났지만 아직 목표에 도착하지 않았어요.", "game: the reason in the log")


func test_input(t: SceneTree) -> void:
	await _start(t, "input")
	await _open(t, STEP_3, "x = input('이름? ')\n")
	await _main.start_run(false)
	t._expect(not _main._running and _main.screen.code.log_text().contains("더 받을 입력이 없어요"), "game: input() without an answer ends the run")


func test_loops_on_the_screen(t: SceneTree) -> void:
	await _start(t, "loops")
	await _open(t, STEP_3, "a = []\nrepeat 2000:\n    a = [a]")
	var begin := Time.get_ticks_msec()
	await _main.start_run(false)
	var took := Time.get_ticks_msec() - begin
	t._expect(not _main.wants_steps() and took < 1000, "game: 2000 lists inside each other in %d ms" % took)
	for fast: bool in [false, true]:
		await _open(t, STEP_24, "a = []\na.append(a)\nsay(a)\nx = a == a\nreport(a)")
		await _main.start_run(false, fast)
		await _until_done(t)
		var said := _log()
		t._expect(said.contains("[[...]]") and said.contains("보고가 틀렸어요"), "game: a list in itself, fast %s -> %s" % [fast, said])


## Counting the lines of a long program takes many milliseconds, so not with every command.
func test_long_code_runs_fast(t: SceneTree) -> void:
	await _start(t, "long")
	await _open(t, STEP_3, "repeat 500:\n    turn_left()\n" + "x = 'abcdefghijklmnopqrstuvwxyz'\n".repeat(3000))
	var begin := Time.get_ticks_msec()
	await _main.start_run(false, true)
	var took := Time.get_ticks_msec() - begin
	t._expect(_main._run_commands == 500 and took < 3000, "game: 500 commands in a program of 3,002 lines take %d ms" % took)
	t._expect(_main.screen.star_lines()[1][1] == "지금 3002줄", "game: the lines are counted -> %s" % _main.screen.star_lines()[1][1])
	var edit: CodeEdit = _main.screen.code.edit
	edit.select_all()
	edit.insert_text_at_caret("move()\nmove()")
	await _frames(t, 2)
	t._expect(_main.screen.star_lines()[1][1] == "지금 2줄", "game: and counted again while typing -> %s" % _main.screen.star_lines()[1][1])
