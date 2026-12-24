extends RefCounted
## The whole game in its real scene: running, judging, saving. Saves only inside user://test_game/.

const ROOT := "user://test_game"
const FileLock := preload("res://tests/file_lock.gd")
const STEP_1 := 0  # levels 1, 3, 6 and 24 as indexes
const STEP_3 := 2
const STEP_4 := 3
const STEP_6 := 5
const STEP_24 := 23
const FIRST_MAP_ONLY := "move()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\n"
const NOT_SAVED := "저장하지 못했어요. 선생님께 알려 주세요."

var _main: Control


func run(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	var window := t.root.size
	var smallest := t.root.min_size
	var title := t.root.title
	t.root.size = Vector2i(1600, 900)
	var real := _real_saves()
	_wipe(ROOT)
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
	await test_keys(t)
	await test_run_keys_in_the_code(t)
	await test_cards_after_a_run(t)
	await test_esc_in_the_code(t)
	await test_test_commands(t)
	await test_pressed_twice(t)
	await test_step_then_go_on(t)
	await test_keys_in_the_celebration(t)
	await test_reset_in_a_move(t)
	await test_finish_quickly(t)
	await test_finish_in_a_turn(t)
	await test_step_in_a_fast_run(t)
	await test_endless_loop(t)
	await test_no_level_change_in_a_run(t)
	await test_closed_in_a_run(t)
	await test_leaves_the_tree_in_a_run(t)
	await test_leaves_the_tree_in_two_pauses(t)
	await test_smaller_window_in_a_run(t)
	await test_not_saved(t)
	await test_hints_and_tips(t)
	await test_input(t)
	if FileLock.works:
		await test_locked_at_the_start(t)
	await test_saved_while_typing(t)
	await test_long_code_runs_fast(t)
	await test_selection_goes_away(t)
	await test_focus_after_a_click(t)
	await test_saved_again(t)
	await test_run_save_tried_again(t)
	await test_retries_get_rarer(t)
	await test_loops_on_the_screen(t)
	await test_result_card(t)
	await test_result_card_cancelled_in_celebration(t)
	await test_result_card_held_enter(t)
	await test_result_card_focus_and_hotkeys(t)
	await test_command_book(t)
	await test_error_examples(t)
	await test_intro_and_first_steps(t)
	await test_focus_after_blank_click(t)
	await _close()
	test_dev_flags(t)
	t._expect(_real_saves() == real, "game: the players' files are as before")
	_wipe(ROOT)
	t._expect(not DirAccess.dir_exists_absolute(ROOT), "game: the test folder is gone")
	t.root.size = window
	t.root.min_size = smallest
	t.root.title = title
	await t.process_frame
	t.done()


# --- Helpers --------------------------------------------------------------------


## Starts the game with the saves in test_game/<folder>.
func _start(t: SceneTree, folder: String) -> void:
	await _close()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.progress = Progress.new(ROOT.path_join(folder))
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


func test_keys(t: SceneTree) -> void:
	await _start(t, "keys")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	for key: Array in [[KEY_F5, false], [KEY_ENTER, true], [KEY_F6, false], [KEY_F7, false]]:
		_press(t, key[0], key[1])
		if key[0] == KEY_F7:
			await _until_done(t)
			t._expect(_main.progress.star_mask(STEP_3) == 7 and _main.screen.stage.trails().is_empty(), "game: F7 runs fast")
			continue
		t._expect(_main._running and _main._step_mode == (key[0] == KEY_F6), "game: %s runs" % OS.get_keycode_string(key[0]))
		_press(t, KEY_ESCAPE)
		await _until_done(t)
		t._expect(not _main._running and _at_start(), "game: Esc stops it")
	# Close the result card from the F7 solve, then check Esc in the code vs on a message.
	_press(t, KEY_ESCAPE)
	t._expect(not _main.screen.result.visible and _at_start(), "game: Esc closes the result card and resets")
	_main.screen.code.text = "move()\n"
	_main.screen.code.edit.grab_focus()
	_press(t, KEY_F7)
	await _until_done(t)
	_press(t, KEY_ESCAPE)
	_press(t, KEY_ESCAPE)
	t._expect(_robot().cell == Vector2(2, 1), "game: Esc in the code leaves the village alone")
	_press(t, KEY_F7)
	await _until_done(t)
	_main.screen.code.edit.release_focus()
	_press(t, KEY_ESCAPE)
	t._expect(_main.screen.request.tag_text() == "" and not _at_start(), "game: Esc first closes the message")
	_press(t, KEY_ESCAPE)
	t._expect(_at_start(), "game: then it puts everything back")
	_main.screen.list_pressed.emit()
	_press(t, KEY_F5)
	t._expect(not _main._running, "game: no run behind the list")
	_press(t, KEY_ESCAPE)
	t._expect(not _main._list.visible, "game: Esc closes the list")


func test_run_keys_in_the_code(t: SceneTree) -> void:
	await _start(t, "runkeys")
	var code := "move()\nturn_left()"
	await _open(t, STEP_3, code)
	for ctrl: bool in [false, true]:
		_main.screen.code.edit.grab_focus()
		_press(t, KEY_ENTER if ctrl else KEY_F5, ctrl)
		t._expect(_main._running and _main.screen.code.text == code, "game: %s in the code runs it and adds no line" % ("Ctrl+Enter" if ctrl else "F5"))
		await _until_done(t)
	# After a syntax error the editor stays open for typing the whole time.
	_main.screen.code.text = "move("
	_press(t, KEY_ENTER, true)
	t._expect(_main.screen.code._error_line == 0 and _main.screen.code.text == "move(", "game: also when the code has a mistake")


## A run ends a waiting part: the next card goes to the body, not behind the condition.
func test_cards_after_a_run(t: SceneTree) -> void:
	await _start(t, "slotrun")
	await _open(t, STEP_3, "")
	var code: CodePanel = _main.screen.code
	# [name, code before the card "if"]
	for case: Array in [["a run that starts", "move()\n    move()"], ["a parse error", "move()"]]:
		for card: Array in [["on_apple()", true], ["pick()", false]]:
			code.text = case[1]
			code.edit.set_caret_line(0)
			code.edit.set_caret_column(6)
			_main.screen.cards.picked.emit("if is_blocked():\n    ", false, "is_blocked()")
			await t.process_frame
			var lines := code.text.split("\n")
			code.edit.grab_focus()
			_press(t, KEY_F5)
			t._expect(_main._running == (case[0] == "a run that starts"), "game: %s" % case[0])
			await _until_done(t)
			t._expect(code.slot_text() == "", "game: no part waits after %s" % case[0])
			_main.screen.cards.picked.emit(card[0], card[1], "")
			lines[2] = "    " + card[0]
			t._expect(code.text == "\n".join(lines), "game: after %s, %s -> %s" % [case[0], card[0], [code.text]])
		# The same words selected by hand are not a waiting part.
		code.text = case[1]
		code.edit.set_caret_line(0)
		code.edit.set_caret_column(6)
		_main.screen.cards.picked.emit("if is_blocked():\n    ", false, "is_blocked()")
		code.edit.grab_focus()
		_press(t, KEY_F5)
		await _until_done(t)
		code.edit.select(1, 3, 1, 15)
		t._expect(code.slot_text() == "", "game: nor when the words are selected after %s" % case[0])


func test_esc_in_the_code(t: SceneTree) -> void:
	await _start(t, "esc")
	await _open(t, STEP_3, "move()\n")
	await _main.start_run(false, true)
	var edit: CodeEdit = _main.screen.code.edit
	edit.grab_focus()
	edit.set_caret_line(1)
	edit.insert_text_at_caret("mo")
	edit.request_code_completion(true)
	t._expect(edit.get_code_completion_selected_index() >= 0, "game: the completion list is open")
	_press(t, KEY_ESCAPE)
	t._expect(edit.get_code_completion_selected_index() < 0 and _main.screen.request.tag_text() != "", "game: Esc in the code closes the completion list first")
	_press(t, KEY_ESCAPE)
	t._expect(_main.screen.request.tag_text() == "", "game: then the message")
	_press(t, KEY_ESCAPE)
	t._expect(_robot().cell == Vector2(2, 1) and edit.text == "move()\nmo", "game: and leaves the village alone")
	# A click on a button takes the focus away; the list must not keep Esc for itself.
	edit.grab_focus()
	edit.request_code_completion(true)
	t._expect(edit.get_code_completion_selected_index() >= 0, "game: the completion list is open again")
	_main.screen._hint.grab_focus()
	_main.screen._hint.pressed.emit()
	t._expect(edit.get_code_completion_selected_index() < 0 and _main.screen.request.tag_text() != "", "game: the hint button closes it")
	_press(t, KEY_ESCAPE)
	t._expect(_main.screen.request.tag_text() == "", "game: then Esc closes the hint")
	# The pause before the second run, on the map that fails.
	for typing: bool in [true, false]:
		await _start(t, "esc_replay_%s" % typing)
		await _open(t, STEP_6, FIRST_MAP_ONLY)
		_main.start_run(false, true)
		while not (_main._replay_pending and not _main._running):
			await t.process_frame
		if typing:
			_main.screen.code.edit.grab_focus()
		else:
			_main.screen.code.edit.release_focus()
		_press(t, KEY_ESCAPE)
		await t.create_timer(1.4).timeout
		t._expect(not _main._running and _log().count("실행!") == 1 and _main._map_index == 1, "game: Esc cancels the second run (in the code: %s)" % typing)


func test_test_commands(t: SceneTree) -> void:
	await _start(t, "commands")
	var p: Progress = _main.progress
	await _open(t, STEP_3, "move()\n")
	await _main.start_run(false, true)
	for on: bool in [true, false]:
		_main.screen.code.text = "#unlock" if on else " #lock\n"
		_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		t._expect(p.code(STEP_3) == "move()\n", "game: the command is not saved on closing")
		await _main.start_run(false)
		t._expect(p.unlock_all() == on and p.unlocked(10) == on and not _main._running, "game: levels open: %s" % on)
		t._expect(_main.screen.code.text == "move()\n" and p.code(STEP_3) == "move()\n", "game: the code is back")
		t._expect(_main.screen.code.log_text().contains("레벨 9개"), "game: and it says what is true in this build -> %s" % _main.screen.code.log_text())


func test_pressed_twice(t: SceneTree) -> void:
	await _start(t, "twice")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main.start_run(false)
	var before := Time.get_ticks_msec()
	await _main.start_run(false)
	_main.screen.run_pressed.emit()
	t._expect(Time.get_ticks_msec() - before < 20 and _main._running, "game: the second press comes back at once")
	await _until_done(t)
	t._expect(_robot().cell == Vector2(_main._world.goal) and _main._run_commands == 10, "game: one run, %d commands" % _main._run_commands)
	t._expect(_log().count("실행!") == 1, "game: one start in the log")


func test_step_then_go_on(t: SceneTree) -> void:
	await _start(t, "goon")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main.start_run(true)
	await t.create_timer(0.3).timeout
	t._expect(_main._run_commands == 1 and _main._running and not _main.screen._run.disabled, "game: waits after one step")
	_main.screen.run_pressed.emit()
	t._expect(_main.screen._run.disabled, "game: goes on by itself")
	await _until_done(t)
	t._expect(_main.progress.star_mask(STEP_3) == 7, "game: to the end")
	_main.start_run(false)
	await t.create_timer(0.1).timeout
	_main.screen.step_pressed.emit()
	await t.create_timer(0.4).timeout
	var count: int = _main._run_commands
	await t.create_timer(0.2).timeout
	t._expect(_main._running and count < 10 and _main._run_commands == count, "game: a step in a run makes it wait")
	_main.screen.fast_pressed.emit()
	await _until_done(t)
	t._expect(_main._run_commands == 10, "game: and the fast button ends it")


## The program is over by then, so there is nothing to go on with.
func test_keys_in_the_celebration(t: SceneTree) -> void:
	await _start(t, "celebration")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	for key: Key in [KEY_F5, KEY_F6]:
		_main.start_run(true)
		while _main._interpreting:
			_main.screen.step_pressed.emit()
			await t.process_frame
		t._expect(_main._running and _main.screen._run.disabled, "game: nothing to go on with in the celebration")
		_press(t, key)
		t._expect(_main.screen.code.log_text().begins_with("성공!") and _main.screen._run.disabled, "game: %s there keeps the message -> %s" % [OS.get_keycode_string(key), _main.screen.code.log_text()])
		await _until_done(t)


func test_reset_in_a_move(t: SceneTree) -> void:
	await _start(t, "reset")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main.screen.speed = 0.5
	_main.start_run(false)
	await t.create_timer(0.2).timeout
	_main.screen.reset_pressed.emit()
	t._expect(not _main._running and _at_start() and _main.screen.stage.trails().is_empty(), "game: back at once, in the middle of a move")
	t._expect(_main.screen.code._running_line == -1 and _main.screen.code.editable, "game: and ready again")
	t._expect(_main.screen.star_lines()[2][1] == "지금 0번", "game: the count starts anew")
	_main.screen.speed = 10.0
	await _main.start_run(false)
	t._expect(_main.progress.star_mask(STEP_3) == 7, "game: the next run is a whole one")


func test_finish_quickly(t: SceneTree) -> void:
	await _start(t, "quickly")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main.screen.speed = 0.5
	_main.start_run(false)
	await t.create_timer(0.2).timeout
	_main.screen.fast_pressed.emit()
	await _frames(t, 2)
	t._expect(not _main._running and _main.progress.star_mask(STEP_3) == 7, "game: the rest without movement")
	_main.screen.speed = 10.0
	_main.start_run(false)
	while _robot().face_kind != "happy":
		await t.process_frame
	_main.screen.reset_pressed.emit()
	await _frames(t, 1)
	t._expect(not _main._running and _at_start(), "game: the start button cuts the celebration")


func test_finish_in_a_turn(t: SceneTree) -> void:
	await _start(t, "turn")
	await _open(t, STEP_3, "face('W')\n")
	_main.screen.speed = 0.5
	_main.start_run(false)
	await t.create_timer(0.1).timeout
	t._expect(_main._running and _robot().direction == 2, "game: in the first of two turns")
	_main.screen.fast_pressed.emit()
	await _frames(t, 2)
	t._expect(not _main._running and _robot().direction == 3, "game: the second turn without movement")


func test_step_in_a_fast_run(t: SceneTree) -> void:
	await _start(t, "faststep")
	await _open(t, STEP_3, "for i in range(900):\n    turn_left()\n")
	_main.start_run(false, true)
	await _frames(t, 2)
	t._expect(_main._running and _main._run_commands >= 25, "game: a fast run is on")
	var shown := true
	var turned := {}
	for i in 8:
		var before: int = _main._run_commands
		_main.screen.step_pressed.emit()
		await t.create_timer(0.08).timeout
		shown = shown and _main._run_commands - before <= 1 and _robot().direction == _main._world.dirs[0]
		turned[_robot().direction] = true
	t._expect(shown and turned.size() == 4, "game: a step in it goes one by one, and each is seen %s" % [turned.keys()])
	_main.screen.fast_pressed.emit()
	await _until_done(t)
	t._expect(_main._run_commands == 900, "game: and the fast button ends it again")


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


func test_closed_in_a_run(t: SceneTree) -> void:
	await _start(t, "closed")
	await _open(t, STEP_3, "move()\n# 끝\n")
	_main.start_run(false)
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._expect(_saved("closed", STEP_3) == "move()\n# 끝\n", "game: closed in a run, the code is there")
	await _until_done(t)
	_main.screen.code.text = "turn_left()\n"
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._expect(_saved("closed", STEP_3) == "turn_left()\n", "game: also code that never ran")


func _saved(folder: String, index: int) -> String:
	var p := Progress.new(ROOT.path_join(folder))
	p.open_student(p.students()[0]["id"])
	return p.code(index)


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


func test_not_saved(t: SceneTree) -> void:
	await _start(t, "blocked")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	# A folder where the unfinished file goes: nothing can be written.
	var path: String = ROOT.path_join("blocked/students/%s.cfg.tmp" % _main.progress.student_id())
	DirAccess.make_dir_recursive_absolute(path.path_join("x"))
	var count := [0]
	_main.progress.save_failed.connect(func() -> void: count[0] += 1)
	await _main.start_run(false)
	t._expect(count[0] >= 2 and _log().count(NOT_SAVED) == 1, "game: %d failed writes, one message" % count[0])
	t._expect(_robot().cell == Vector2(_main._world.goal) and _main.progress.star_mask(STEP_3) == 7, "game: and the run goes on")
	DirAccess.remove_absolute(path.path_join("x"))
	DirAccess.remove_absolute(path)
	await _main.start_run(false, true)
	t._expect(_log().count(NOT_SAVED) == 1 and _saved("blocked", STEP_3) == Levels.ALL[STEP_3]["solution"], "game: later it is saved after all")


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


## The record of the student cannot be read when the game starts.
func test_locked_at_the_start(t: SceneTree) -> void:
	await _start(t, "locked")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	await _main.start_run(false, true)
	await _close()
	var before := _bytes(ROOT.path_join("locked"))
	var path := ROOT.path_join("locked/students/s001.cfg")
	var lock := FileLock.new(path, 60000)
	await _start(t, "locked")
	t._expect(_main.progress.student_id() == "" and _log().contains("저장된 기록을 지금 열 수 없어요"), "game: a locked record is told -> %s" % _main.screen.code.log_text())
	t._expect(_main.screen.code.log_text().contains("선생님"), "game: and that is the last message")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	await _main.start_run(false, true)
	t._expect(_robot().cell == Vector2(_main._world.goal) and _log().count(NOT_SAVED) == 1, "game: it can be played, and says that it does not save")
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await _close()
	lock.free_it(path)
	t._expect(_bytes(ROOT.path_join("locked")) == before, "game: nothing was written")
	await _start(t, "locked")
	t._expect(_main.progress.students().size() == 1 and _main.progress.star_mask(STEP_3) == 7 and _main.screen.code.text == Levels.ALL[STEP_3]["solution"], "game: the next start has the student with everything")
	lock = FileLock.new(path, 500)
	await _start(t, "locked")
	t._expect(_main.progress.star_mask(STEP_3) == 7, "game: a short lock is not noticed")
	lock.free_it(path)


func test_saved_while_typing(t: SceneTree) -> void:
	await _start(t, "typing")
	await _open(t, STEP_3, "")
	var edit: CodeEdit = _main.screen.code.edit
	edit.insert_text_at_caret("move()")
	await _frames(t, 2)
	t._expect(_saved("typing", STEP_3) == "", "game: not saved with every letter")
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t._expect(_saved("typing", STEP_3) == "move()", "game: saved when the window loses the focus")
	var file: String = ROOT.path_join("typing/students/s001.cfg.bak")
	var backup := FileAccess.get_file_as_bytes(file)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t._expect(FileAccess.get_file_as_bytes(file) == backup, "game: but not again without a change")
	edit.insert_text_at_caret("\npick()")
	await t.create_timer(1.5).timeout
	edit.insert_text_at_caret("\nmove()")
	await t.create_timer(_main.AUTOSAVE_SECONDS - 1.0).timeout
	t._expect(_saved("typing", STEP_3) == "move()", "game: not while the player types")
	await t.create_timer(1.5).timeout
	t._expect(_saved("typing", STEP_3) == "move()\npick()\nmove()", "game: some seconds after the last letter")
	# On the way to #unlock, which gives the code back afterwards.
	for text: String in ["", "#unl"]:
		edit.select_all()
		edit.insert_text_at_caret(text) if text != "" else edit.delete_selection()
		await _frames(t, 2)
		_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		t._expect(_saved("typing", STEP_3) == "move()\npick()\nmove()", "game: \"%s\" is not saved by itself" % text)
	_main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._expect(_saved("typing", STEP_3) == "#unl", "game: but on closing")


## A save that failed while nobody types is tried again by itself.
func test_saved_again(t: SceneTree) -> void:
	await _start(t, "again")
	await _open(t, STEP_3, "")
	var path: String = ROOT.path_join("again/students/%s.cfg.tmp" % _main.progress.student_id())
	DirAccess.make_dir_recursive_absolute(path.path_join("x"))
	var count := [0]
	_main.progress.save_failed.connect(func() -> void: count[0] += 1)
	_main.screen.code.edit.insert_text_at_caret("move()")
	await t.create_timer(_main.AUTOSAVE_SECONDS * 2.0 + 0.5).timeout
	t._expect(count[0] >= 2 and _log().count(NOT_SAVED) == 1, "game: tried %d times, one message" % count[0])
	DirAccess.remove_absolute(path.path_join("x"))
	DirAccess.remove_absolute(path)
	await t.create_timer(_main.RETRY_SECONDS[1] + 0.5).timeout
	t._expect(_saved("again", STEP_3) == "move()", "game: saved without another letter")


## Every failed write of the record is tried again, not only the autosave's.
func test_run_save_tried_again(t: SceneTree) -> void:
	await _start(t, "rerun")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	var path := _block_saves("rerun")
	await _main.start_run(false, true)
	_unblock_saves(path)
	_main.screen.code.text = ""  # what is waiting is written, not what the editor shows now
	await t.create_timer(_main.RETRY_SECONDS[0] + 0.5).timeout
	t._expect(_saved("rerun", STEP_3) == Levels.ALL[STEP_3]["solution"], "game: the code of a run is saved later")
	t._expect(_stars("rerun", STEP_3) == 7, "game: and its stars")
	# Only the stars fail: the code is on the disk already.
	await _start(t, "stars")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main._save_code()
	path = _block_saves("stars")
	await _main.start_run(false, true)
	_unblock_saves(path)
	t._expect(_stars("stars", STEP_3) == 0, "game: the stars are not on the disk")
	await t.create_timer(_main.RETRY_SECONDS[0] + 0.5).timeout
	t._expect(_stars("stars", STEP_3) == 7, "game: the stars are saved later")


func test_retries_get_rarer(t: SceneTree) -> void:
	await _start(t, "rarer")
	await _open(t, STEP_3, "")
	var path := _block_saves("rarer")
	_main.screen.code.text = "move()"
	_main._save_code()
	await _frames(t, 2)
	var waits: Array = []
	for i in 5:
		waits.append(roundi((_main._retry_at - Time.get_ticks_msec()) / 1000.0))
		_main._retry_at = 1  # now
		await _frames(t, 2)
	t._expect(waits == [3, 6, 12, 24, 24], "game: retries after %s s" % [waits])
	_unblock_saves(path)
	_main._retry_at = 1
	await _frames(t, 3)
	t._expect(_saved("rarer", STEP_3) == "move()" and _main._retry_at == 0, "game: written, and nothing more to try")
	path = _block_saves("rarer")
	_main.screen.code.text = "pick()"
	_main._save_code()
	await _frames(t, 2)
	t._expect(roundi((_main._retry_at - Time.get_ticks_msec()) / 1000.0) == 3, "game: the next failure starts with 3 s again")
	_unblock_saves(path)


## A folder where the unfinished file goes: nothing can be written. Returns its path.
func _block_saves(folder: String) -> String:
	var path: String = ROOT.path_join("%s/students/%s.cfg.tmp" % [folder, _main.progress.student_id()])
	DirAccess.make_dir_recursive_absolute(path.path_join("x"))
	return path


func _unblock_saves(path: String) -> void:
	DirAccess.remove_absolute(path.path_join("x"))
	DirAccess.remove_absolute(path)


func _stars(folder: String, index: int) -> int:
	var p := Progress.new(ROOT.path_join(folder))
	p.open_student(p.students()[0]["id"])
	return p.star_mask(index)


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


func test_selection_goes_away(t: SceneTree) -> void:
	await _start(t, "selection")
	await _open(t, STEP_3, "move()\nmove()")
	var edit: CodeEdit = _main.screen.code.edit
	for code: String in ["move()\nmove()", "move("]:
		_main.screen.code.text = code
		edit.grab_focus()
		_press(t, KEY_A, true)
		t._expect(edit.has_selection(), "game: Ctrl+A selects")
		_press(t, KEY_F5)
		t._expect(not edit.has_selection(), "game: a run ends the selection")
		await _until_done(t)


func test_focus_after_a_click(t: SceneTree) -> void:
	await _start(t, "focus")
	var edit: CodeEdit = _main.screen.code.edit
	for button: Button in [_main.screen._run, _main.screen._step, _main.screen._fast]:
		await _open(t, STEP_3, "move()")
		_main.screen.speed = 10.0
		button.grab_focus()  # as a click does
		button.pressed.emit()
		t._expect(edit.has_focus(), "game: after a click on [%s] the keyboard is in the code" % button.text)
		if button == _main.screen._step:
			_main.screen.fast_pressed.emit()
		await _until_done(t)
		var runs := _log().count("실행!") + _log().count("한 단계씩")
		_press(t, KEY_SPACE)
		_press(t, KEY_ENTER)
		await _frames(t, 2)
		t._expect(not _main._running and _log().count("실행!") + _log().count("한 단계씩") == runs, "game: and Space or Enter start nothing")
	for code: String in ["move(", "move()\nmove()\nmove()"]:
		await _open(t, STEP_3, code)
		_main.screen._hint.grab_focus()
		await _main.start_run(false, true)
		t._expect(edit.has_focus(), "game: after a mistake the keyboard is in the code")


## Starts the game itself with dev flags, in a user folder of its own.
func test_dev_flags(t: SceneTree) -> void:
	var folder := ProjectSettings.globalize_path(ROOT.path_join("dev"))
	var out := []
	var before := {}
	for name: String in ["APPDATA", "XDG_DATA_HOME"]:
		before[name] = OS.get_environment(name)
		OS.set_environment(name, folder)
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit-after", "400", "--",
			"--level=3", "--solve", "--fast"], out, true)
	for name: String in before:
		if before[name] == "":
			OS.unset_environment(name)
		else:
			OS.set_environment(name, before[name])
	t._expect(out[0].contains("DEV solved=true"), "game: runs with dev flags")
	var saved := _bytes(folder).keys().filter(func(path: String) -> bool: return path.get_extension() in ["cfg", "bak", "tmp", "broken"])
	t._expect(saved.is_empty(), "game: and writes no save %s" % [saved])
	t._expect(not out[0].contains("ObjectDB instances"), "game: nothing is left over when it closes")


func _click(t: SceneTree, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.pressed = down
		click.position = at
		click.global_position = at
		t.root.push_input(click, true)


func test_result_card(t: SceneTree) -> void:
	await _start(t, "result")
	var sol_3: String = Levels.ALL[STEP_3]["solution"]
	await _open(t, STEP_3, sol_3)

	# Normal run: stars save before celebration ends, card opens only after celebration.
	_main.start_run(false)
	while _robot().face_kind != "happy":
		await t.process_frame
	t._expect(_main.progress.star_mask(STEP_3) == 7 and not _main.screen.result.visible,
			"result: stars saved before card appears in celebration")
	await _until_done(t)
	var card: ResultCard = _main.screen.result
	t._expect(card.visible and card.title_text() == "레벨 클리어!", "result: card appears after celebration")
	t._expect(card.has_next_button() and card.next_button_focused(), "result: next button shown and focused")
	t._expect(_main.screen.request.shown_text().contains(Dialogue.for_level(STEP_3)["success"]), "result: request keeps success words")

	# [다시 하기] closes card, resets board, keeps code.
	card.press_again()
	t._expect(not card.visible and _at_start() and _main.screen.code.text == sol_3, "result: [다시 하기] closes, resets board, keeps code")

	# Fast run opens card right away; Esc closes and resets board.
	await _main.start_run(false, true)
	t._expect(card.visible, "result: fast run opens card right away")
	_press(t, KEY_ESCAPE)
	t._expect(not card.visible and _at_start() and _main.screen.code.text == sol_3, "result: Esc closes and resets board")

	# Clicking on the village closes and resets board without opening a hint.
	await _main.start_run(false, true)
	var tag_before: String = _main.screen.request.tag_text()
	_click(t, _main.screen.stage.area.position + Vector2(20, 20))
	t._expect(not card.visible and _at_start() and _main.screen.request.tag_text() == tag_before,
			"result: village click closes and resets board")

	# [지도] closes card and opens the level list.
	await _main.start_run(false, true)
	card.press_list()
	t._expect(not card.visible and _main._list.visible, "result: [지도] opens level list")
	_main._list.close()

	# [▶ 다음 레벨] opens the next one in REVIEW_LEVELS.
	await _main.start_run(false, true)
	card.press_next()
	t._expect(not card.visible and _main._level_index == STEP_4, "result: [▶ 다음 레벨] opens the next level")

	# Hidden map failure never opens the result card.
	await _open(t, STEP_6, FIRST_MAP_ONLY)
	var opened := [false]
	card.visibility_changed.connect(func() -> void: opened[0] = opened[0] or card.visible)
	await _main.start_run(false, true)
	await _until_done(t)
	t._expect(not card.visible and not opened[0], "result: hidden map failure does not show card")

	# Level 24 (last in REVIEW_LEVELS) has no next button.
	await _open(t, STEP_24, Levels.ALL[STEP_24]["solution"])
	await _main.start_run(false, true)
	t._expect(card.visible and not card.has_next_button(), "result: level 24 hides next button")

	# I2: STEP_3 already has 3 kept stars; a longer 1-star solution shows the kept-stars line and no missed-star tip.
	var success_3 := String(Dialogue.for_level(STEP_3)["success"])
	await _open(t, STEP_3, "turn_left()\nturn_right()\n" + sol_3)
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(card.visible and card.star_rows().map(func(r: Array) -> bool: return r[2]) == [true, false, false],
			"result: one star shown for this run on card")
	t._expect(card.has_kept_row() and card.kept_stars() == [true, true, true],
			"result: kept stars line shows all three gold stars -> %s" % [card.kept_stars()])
	t._expect(card.shown_text() == success_3, "result: no missed-star tip when all stars are already kept -> %s" % card.shown_text())
	t._expect(_main.screen.request.tag_text() == "부탁 해결" and _main.screen.request.shown_text() == success_3,
			"result: top villager line also keeps success words -> %s / %s" % [_main.screen.request.tag_text(), _main.screen.request.shown_text()])

	# I2: fresh level 4 — 1-star clear hides kept row and shows missed-star tips; partial kept stars only tip missing ones.
	await _start(t, "result_kept")
	card = _main.screen.result
	var sol_4: String = Levels.ALL[STEP_4]["solution"]
	var long_4 := "move()\npick()\n".repeat(7) + "move()\n"
	await _open(t, STEP_4, long_4 + "turn_left()\nturn_right()\n")
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(card.visible and not card.has_kept_row(), "result: fresh 1-star run hides kept row")
	t._expect(card.shown_text().contains(Dialogue.star_hint(STEP_4, "lines")) and card.shown_text().contains(Dialogue.star_hint(STEP_4, "steps")),
			"result: fresh 1-star run tips both missing stars -> %s" % card.shown_text())
	# Now earn the steps star (mask = 0b101, kept = 0b101) with 14 lines (exact steps, over par lines).
	await _open(t, STEP_4, long_4)
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(card.visible and not card.has_kept_row(), "result: new best (kept == mask) hides kept row")
	t._expect(card.shown_text().contains(Dialogue.star_hint(STEP_4, "lines")) and not card.shown_text().contains(Dialogue.star_hint(STEP_4, "steps")),
			"result: only still-missing lines star tipped -> %s" % card.shown_text())
	# Re-run the 1-star code (mask = 0b001, kept = 0b101): shows kept row [true, false, true] and tips ONLY lines (not steps).
	await _open(t, STEP_4, long_4 + "turn_left()\nturn_right()\n")
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(card.visible and card.has_kept_row() and card.kept_stars() == [true, false, true],
			"result: partial kept stars shown in goal order -> %s" % [card.kept_stars()])
	t._expect(card.shown_text().contains(Dialogue.star_hint(STEP_4, "lines")) and not card.shown_text().contains(Dialogue.star_hint(STEP_4, "steps")),
			"result: partial kept stars tip only missing star -> %s" % card.shown_text())
	t._expect(_main.screen.request.tag_text() == "다시 볼까요"
			and _main.screen.request.shown_text().contains(Dialogue.star_hint(STEP_4, "lines"))
			and not _main.screen.request.shown_text().contains(Dialogue.star_hint(STEP_4, "steps")),
			"result: top request also tips only missing star -> %s" % _main.screen.request.shown_text())
	# Solve with reference (3 stars, mask = 7, kept = 7): kept row hidden again.
	await _open(t, STEP_4, sol_4)
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(card.visible and not card.has_kept_row(), "result: 3-star run hides kept row")

	# M1: apples vs mixed items failure lines use exact Korean particle (사과가 / 물건이), no 이(가).
	await _open(t, STEP_24, "while not at_goal():\n    move()\n")
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(_main.screen.code.log_text() == "목표에 도착했지만 물건이 6개 남았어요.",
			"m1: level 24 mixed items log -> %s" % _main.screen.code.log_text())
	t._expect(_main.screen.request.shown_text() == "물건이 6개 남았어요. 모두 주워 주세요!",
			"m1: level 24 mixed items villager -> %s" % _main.screen.request.shown_text())
	# Pick non-apples on level 24 so only apples remain: names 사과가.
	await _open(t, STEP_24, "while not at_goal():\n    move()\n    if item_here() is not None and item_here() != 'apple':\n        pick()\n")
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(_main.screen.code.log_text() == "목표에 도착했지만 사과가 2개 남았어요.",
			"m1: level 24 only apples left log -> %s" % _main.screen.code.log_text())
	t._expect(_main.screen.request.shown_text() == "사과가 2개 남았어요. 모두 주워 주세요!",
			"m1: level 24 only apples left villager -> %s" % _main.screen.request.shown_text())
	# Level 2 (apple-only level, granny style): names 사과가, no 이(가).
	await _open(t, 1, "repeat 4:\n    move()\n")
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(_main.screen.code.log_text() == "목표에 도착했지만 사과가 1개 남았어요.",
			"m1: level 2 apple log -> %s" % _main.screen.code.log_text())
	t._expect(_main.screen.request.shown_text().begins_with("사과가 1개 남았구나."),
			"m1: level 2 apple villager -> %s" % _main.screen.request.shown_text())

	# M7: unused CardPanel.has_book property is removed.
	t._expect(not ("has_book" in _main.screen.cards), "m7: CardPanel.has_book removed")

	# Clearing the 46th level shows "모든 레벨 완료!".
	await _start(t, "all_done")
	for i in Levels.ALL.size():
		if i != STEP_3:
			_main.progress.add_stars(i, 1)
	await _open(t, STEP_3, sol_3)
	await _main.start_run(false, true)
	t._expect(_main.screen.result.visible and _main.screen.result.title_text() == "모든 레벨 완료!",
			"result: clearing all 46 shows all-done title")


func test_result_card_cancelled_in_celebration(t: SceneTree) -> void:
	var sol_3: String = Levels.ALL[STEP_3]["solution"]

	# [처음으로] during the 1.2 s celebration: stars saved, card never appears.
	await _start(t, "cancel_reset")
	await _open(t, STEP_3, sol_3)
	_main.start_run(false)
	while _robot().face_kind != "happy":
		await t.process_frame
	_main.screen.reset_pressed.emit()
	await _until_done(t)
	await t.create_timer(1.3).timeout
	t._expect(_main.progress.star_mask(STEP_3) == 7 and not _main.screen.result.visible,
			"result: [처음으로] during celebration saves stars and never shows card")

	# Leaving the level during the 1.2 s celebration: card never appears.
	await _start(t, "cancel_leave")
	await _open(t, STEP_3, sol_3)
	_main.start_run(false)
	while _robot().face_kind != "happy":
		await t.process_frame
	_main._load_level(STEP_6)
	await t.create_timer(1.3).timeout
	t._expect(_main._level_index == STEP_6 and not _main.screen.result.visible,
			"result: leaving level during celebration never shows card")

	# Closing the game during the 1.2 s celebration: exits cleanly without showing card.
	await _start(t, "cancel_close")
	await _open(t, STEP_3, sol_3)
	_main.start_run(false)
	while _robot().face_kind != "happy":
		await t.process_frame
	var card: ResultCard = _main.screen.result
	t.root.remove_child(_main)
	await t.process_frame
	t._expect(not _main._running and not card.visible, "result: closing during celebration does not show card")
	_main.free()
	_main = null


func test_result_card_held_enter(t: SceneTree) -> void:
	await _start(t, "held_enter")
	await _open(t, STEP_3, Levels.ALL[STEP_3]["solution"])
	_main.screen.code.edit.grab_focus()

	# Student starts run with Ctrl+Enter and keeps holding Enter until after the card appears.
	var down := InputEventKey.new()
	down.keycode = KEY_ENTER
	down.physical_keycode = KEY_ENTER
	down.ctrl_pressed = true
	down.pressed = true
	t.root.push_input(down)
	t._expect(_main._running, "result: Ctrl+Enter starts run")
	await _until_done(t)
	t._expect(_main.screen.result.visible and _main._level_index == STEP_3, "result: card opens on level 3")

	# Held-key repeats (even after 0.6 s) do not jump to the next level.
	var echo := InputEventKey.new()
	echo.keycode = KEY_ENTER
	echo.physical_keycode = KEY_ENTER
	echo.pressed = true
	echo.echo = true
	t.root.push_input(echo)
	await t.create_timer(0.65).timeout
	t.root.push_input(echo)
	t._expect(_main._level_index == STEP_3 and _main.screen.result.visible, "result: held Enter never jumps to next level")

	# Releasing and pressing Enter fresh after 0.6 s advances to the next level.
	var up := InputEventKey.new()
	up.keycode = KEY_ENTER
	up.physical_keycode = KEY_ENTER
	up.pressed = false
	t.root.push_input(up)
	_press(t, KEY_ENTER)
	t._expect(_main._level_index == STEP_4 and not _main.screen.result.visible, "result: fresh Enter after release advances to the next level")


func test_result_card_focus_and_hotkeys(t: SceneTree) -> void:
	await _start(t, "focus_hotkeys")
	var sol_3: String = Levels.ALL[STEP_3]["solution"]
	await _open(t, STEP_3, sol_3)
	var edit: CodeEdit = _main.screen.code.edit
	var card: ResultCard = _main.screen.result

	# Finding 1: focus goes to the code editor after Esc, [다시 하기], village click, and [▶ 다음 레벨].
	await _main.start_run(false, true)
	_press(t, KEY_ESCAPE)
	t._expect(not card.visible and edit.has_focus(), "result: Esc returns focus to code editor")

	await _main.start_run(false, true)
	card.press_again()
	t._expect(not card.visible and edit.has_focus(), "result: [다시 하기] returns focus to code editor")

	await _main.start_run(false, true)
	_click(t, _main.screen.stage.area.position + Vector2(20, 20))
	t._expect(not card.visible and edit.has_focus(), "result: village click returns focus to code editor")

	await _main.start_run(false, true)
	card.press_next()
	t._expect(_main._level_index == STEP_4 and edit.has_focus(), "result: [▶ 다음 레벨] focuses code editor")

	# Finding 6: left half closes card without resetting board and reaches target; request/values keep card open.
	await _open(t, STEP_24, Levels.ALL[STEP_24]["solution"])
	await _main.start_run(false, true)
	_click(t, _main.screen.request._back.get_global_rect().get_center())
	t._expect(card.visible and _main.screen.request.tag_text() == "", "result: [부탁 보기] works and card stays")
	var hist_before: bool = _main.screen.values.shows_log()
	_click(t, _main.screen.values._button.get_global_rect().get_center())
	t._expect(card.visible and _main.screen.values.shows_log() != hist_before, "result: [실행 기록] works and card stays")
	_click(t, _main.screen._hint.get_global_rect().get_center())
	t._expect(not card.visible and _robot().cell == Vector2(_main._world.goal) and _main.screen.request.tag_text().begins_with("힌트"),
			"result: left-half click closes card without reset and reaches [힌트]")

	# Finding 3: right, middle and wheel buttons do not close the card.
	await _main.start_run(false, true)
	for mb: MouseButton in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_DOWN]:
		_click(t, _main.screen.stage.area.position + Vector2(20, 20), mb)
	t._expect(card.visible, "result: right, middle and wheel clicks leave card open")

	# Finding 5: F5, F6, F7, Ctrl+Enter respect 0.6 s guard and echo, then close card and start a run.
	for case: Array in [[KEY_F5, false], [KEY_F6, false], [KEY_F7, false], [KEY_ENTER, true]]:
		await _open(t, STEP_3, sol_3)
		await _main.start_run(false, true)
		t._expect(card.visible, "hotkey %s: card open" % OS.get_keycode_string(case[0]))
		# Within 0.6 s guard: ignored.
		_press(t, case[0], case[1])
		t._expect(card.visible and not _main._running, "hotkey %s: blocked during 0.6 s guard" % OS.get_keycode_string(case[0]))
		await t.create_timer(0.65).timeout
		# Echo event even after 0.6 s: ignored.
		var echo := InputEventKey.new()
		echo.keycode = case[0]
		echo.physical_keycode = case[0]
		echo.ctrl_pressed = case[1]
		echo.pressed = true
		echo.echo = true
		t.root.push_input(echo)
		t._expect(card.visible and not _main._running, "hotkey %s: echo ignored after 0.6 s" % OS.get_keycode_string(case[0]))
		var release := echo.duplicate()
		release.pressed = false
		release.echo = false
		t.root.push_input(release)
		# Fresh press after 0.6 s: closes card and runs.
		var runs_before := _log().count("실행!") + _log().count("한 단계씩")
		_press(t, case[0], case[1])
		if case[0] == KEY_F7:
			await _until_done(t)
			t._expect(_log().count("실행!") + _log().count("한 단계씩") == runs_before + 1,
					"hotkey F7: closes card and runs fast")
		else:
			t._expect(not card.visible and _main._running and _main._step_mode == (case[0] == KEY_F6),
					"hotkey %s: closes card and starts run" % OS.get_keycode_string(case[0]))
			_press(t, KEY_ESCAPE)
			await _until_done(t)


func test_intro_and_first_steps(t: SceneTree) -> void:
	await _start(t, "intro_steps")
	var req: RequestPanel = _main.screen.request
	var edit: CodeEdit = _main.screen.code.edit
	var cards: CardPanel = _main.screen.cards
	var book: CommandBook = _main.screen.book

	# Level 1 opens with intro playing, editor focused, and initial first-step note.
	t._expect(_main._level_index == STEP_1 and req.in_intro(), "intro: level 1 starts in intro")
	t._expect(edit.has_focus(), "intro: editor has focus during intro")
	t._expect(cards.note == "눌러서 한 줄 더 넣어요." and not _main.screen._run.pulsing,
			"first_step: initial note on level 1 -> %s" % cards.note)

	# Typing a space in the editor during intro inserts a space and does not stop the intro.
	var before_line := req.shown_text()
	var before_code := edit.text
	var sp := InputEventKey.new()
	sp.keycode = KEY_SPACE
	sp.unicode = 32
	sp.pressed = true
	t.root.push_input(sp)
	await _frames(t, 1)
	t._expect(req.in_intro() and req.shown_text() == before_line and edit.text.length() == before_code.length() + 1,
			"intro: typing Space in editor keeps intro playing -> %s" % [edit.text])

	# Pressing move() card changes text -> "이제 [실행]을 눌러요." + pulsing teal ring.
	_main.screen.code.text = Levels.ALL[STEP_1]["starter"]
	_main._on_code_changed()
	t._expect(cards.note == "눌러서 한 줄 더 넣어요." and not _main.screen._run.pulsing, "first_step: starter text has no pulse")
	_click(t, cards._cards[0].get_global_rect().get_center())
	await _frames(t, 1)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing, "first_step: changed text starts pulse")

	# Running 2 moves ends short -> post-run note without pulse.
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(not req.in_intro() and not _main.screen._run.pulsing, "first_step: run ends intro and pulse")
	t._expect(cards.note == "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?", "first_step: post-run note -> %s" % cards.note)

	# I4: adding 2 more moves (4 moves = exact solution) switches back to "이제 [실행]을 눌러요." + pulse!
	_click(t, cards._cards[0].get_global_rect().get_center())
	_click(t, cards._cards[0].get_global_rect().get_center())
	await _frames(t, 1)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing,
			"i4: editing after short run prompts Run again -> %s" % cards.note)

	# I4: adding a 5th move and hitting the wall clears the note (error diagnostic guides instead),
	# even after the editor's deferred text_changed arrives (N1).
	_click(t, cards._cards[0].get_global_rect().get_center())
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	await _frames(t, 4)
	t._expect(cards.note == "" and not _main.screen._run.pulsing, "i4: wall error clears note -> %s" % cards.note)

	# I4: undoing the 5th move back to 4 moves prompts Run with pulse again.
	edit.undo()
	await _frames(t, 1)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing,
			"i4: undo after error prompts Run again -> %s" % cards.note)

	# I4: stepping hides note/pulse, and stopping with [처음으로] leaves note empty.
	_click(t, _main.screen._step.get_global_rect().get_center())
	await _frames(t, 2)
	t._expect(_main._running and cards.note == "" and not _main.screen._run.pulsing,
			"i4: note empty while stepping -> %s" % cards.note)
	_click(t, _main.screen._reset.get_global_rect().get_center())
	await _until_done(t)
	t._expect(not _main._running and cards.note == "" and not _main.screen._run.pulsing,
			"i4: stopping with [처음으로] leaves note empty -> %s" % cards.note)

	# I4: syntax error leaves note empty.
	edit.select_all()
	edit.insert_text_at_caret("move(")
	await _frames(t, 1)
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(cards.note == "" and not _main.screen._run.pulsing, "i4: syntax error clears note -> %s" % cards.note)

	# I4: running starter code short -> post-run note; editing then undoing back to starter -> first sentence again.
	_main.open_level(STEP_1)
	_main.screen.code.text = Levels.ALL[STEP_1]["starter"]
	_main._on_code_changed()
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	t._expect(cards.note == "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?", "i4: starter run short shows post-run note")
	_click(t, cards._cards[0].get_global_rect().get_center())
	await _frames(t, 1)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing, "i4: edit after starter run prompts Run")
	edit.undo()
	await _frames(t, 1)
	t._expect(cards.note == "눌러서 한 줄 더 넣어요." and not _main.screen._run.pulsing,
			"i4: undo back to starter returns to first sentence -> %s" % cards.note)

	# I4: reopening level 1 with saved non-starter code starts anew with Run prompt.
	_click(t, cards._cards[0].get_global_rect().get_center())
	_main.open_level(1)
	_main.open_level(STEP_1)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing,
			"i4: reopening level 1 with saved non-starter code starts anew -> %s" % cards.note)

	# N1: edit + F7 / F6 queued without a frame in between keep the settled run outcome after text_changed arrives.
	_main.open_level(STEP_1)
	_main.screen.code.text = Levels.ALL[STEP_1]["starter"]
	_main._on_code_changed()
	_click(t, cards._cards[0].get_global_rect().get_center())
	await _frames(t, 4)
	edit.grab_focus()
	# Typing 'x' + F7 in the same frame -> syntax/name error -> settled note empty, no pulse.
	_press(t, KEY_X, false, false, 120)
	_press(t, KEY_F7)
	await _until_done(t)
	await _frames(t, 4)
	t._expect(cards.note == "" and not _main.screen._run.pulsing,
			"n1: typing x + F7 same frame keeps empty note -> %s" % [cards.note])
	# Ctrl+Z (back to 2 moves) + F7 in the same frame -> short run -> settled post-run note, no pulse.
	_press(t, KEY_Z, true)
	_press(t, KEY_F7)
	await _until_done(t)
	await _frames(t, 4)
	t._expect(cards.note == "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?" and not _main.screen._run.pulsing,
			"n1: Ctrl+Z + F7 same frame keeps short-run note -> %s" % [cards.note])
	# Ctrl+Shift+Z (redo 'x') + F7 in the same frame -> error -> settled note empty, no pulse.
	_press(t, KEY_Z, true, true)
	_press(t, KEY_F7)
	await _until_done(t)
	await _frames(t, 4)
	t._expect(cards.note == "" and not _main.screen._run.pulsing,
			"n1: Ctrl+Shift+Z + F7 same frame keeps empty note -> %s" % [cards.note])
	# Card + F6 (step mode) in the same frame -> note stays empty during stepping and after [처음으로].
	_press(t, KEY_Z, true)
	await _frames(t, 2)
	_click(t, cards._cards[0].get_global_rect().get_center())
	_press(t, KEY_F6)
	await _frames(t, 4)
	t._expect(_main._running and cards.note == "" and not _main.screen._run.pulsing,
			"n1: card + F6 same frame stays empty while stepping -> %s" % [cards.note])
	_click(t, _main.screen._reset.get_global_rect().get_center())
	await _until_done(t)
	await _frames(t, 4)
	t._expect(not _main._running and cards.note == "" and not _main.screen._run.pulsing,
			"n1: after stopping same-frame step run, note stays empty -> %s" % [cards.note])
	# Coming back to the same text by hand after a real change (separate frames) prompts Run again.
	_click(t, _main.screen._fast.get_global_rect().get_center())
	await _until_done(t)
	await _frames(t, 2)
	t._expect(cards.note == "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?", "n1: 3 moves short run settled")
	_press(t, KEY_X, false, false, 120)
	await _frames(t, 2)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing, "n1: real edit clears short outcome")
	_press(t, KEY_BACKSPACE)
	await _frames(t, 2)
	t._expect(cards.note == "이제 [실행]을 눌러요." and _main.screen._run.pulsing,
			"n1: deleting back to previous text by hand still prompts Run -> %s" % [cards.note])

	# Solving level 1 clears the note; reopening level 1 keeps it empty; level 2 has none.
	_main.screen.code.text = Levels.ALL[STEP_1]["solution"]
	await _main.start_run(false, true)
	t._expect(cards.note == "" and not _main.screen._run.pulsing, "first_step: solved clears note")
	_main.open_level(1)
	t._expect(cards.note == "", "first_step: none on level 2")
	_main.open_level(STEP_1)
	t._expect(cards.note == "", "first_step: already solved level 1 has no note")

	# Level 3: intro line 1 -> line 2 -> request -> new-command card opens AFTER intro finishes.
	_main.open_level(STEP_3)
	var intro_3: Array = Dialogue.for_level(STEP_3)["intro"]
	t._expect(req.in_intro() and req.shown_text() == intro_3[0] and book.showing() == "",
			"intro: level 3 starts at line 1, card waits")
	_click(t, req.global_position + Vector2(200, 50))
	t._expect(req.in_intro() and req.shown_text() == intro_3[1] and book.showing() == "",
			"intro: click goes to line 2, card still waits")
	_click(t, req.global_position + Vector2(200, 50))
	t._expect(not req.in_intro() and book.showing() == "card" and book.label() == "turn_right()",
			"intro: request then new-command card opens")
	book.close()

	# Hints on level 3: 4 presses give 1/3, 2/3, 3/3, 3/3; running returns to request with no tag.
	var tags: Array = []
	for i in 4:
		_main.screen.hint_pressed.emit()
		tags.append(req.tag_text())
	t._expect(tags == ["힌트 1/3", "힌트 2/3", "힌트 3/3", "힌트 3/3"], "hints: level 3 stays at 3/3 %s" % [tags])
	_main.screen.code.text = "move()"
	_main.start_run(true)
	t._expect(req.tag_text() == "", "hints: running clears tag")
	_main._on_reset_pressed()
	await _until_done(t)

	# F5 during intro on level 4 (unseen card): ends intro, runs, no card; reopening shows card after intro.
	_main.open_level(STEP_4)
	t._expect(req.in_intro() and book.showing() == "", "intro: level 4 starts in intro")
	_main.screen.code.text = "move()"
	_press(t, KEY_F5)
	t._expect(_main._running and not req.in_intro() and book.showing() == "", "intro: F5 ends intro and runs without card")
	await _until_done(t)
	t._expect(book.showing() == "" and not _main.progress.seen_card(STEP_4), "intro: card skipped this visit")
	_main.open_level(STEP_4)
	req.skip_intro()
	t._expect(book.showing() == "card" and book.label() == "repeat N:", "intro: card shows on next visit after intro")
	book.close()

	# Hint during intro on level 6: ends intro, keeps hint, no card, and no later intro line overwrites it.
	_main.open_level(STEP_6)
	t._expect(req.in_intro(), "intro: level 6 in intro")
	_main.screen.hint_pressed.emit()
	t._expect(not req.in_intro() and req.tag_text() == "힌트 1/3" and book.showing() == "",
			"intro: hint stops intro without opening card")

	# Changing level during intro: old level's intro and card do not appear on the new level.
	_main.open_level(STEP_6)
	t._expect(req.in_intro(), "intro: level 6 in intro again")
	_main.open_level(STEP_24)
	t._expect(req.in_intro() and req.shown_text() == Dialogue.for_level(STEP_24)["intro"][0] and book.showing() == "",
			"intro: switching level cancels old intro")

	# After [▶ 다음 레벨] and [지도] the new level's intro plays with editor focused.
	_main.open_level(STEP_3)
	_main.screen.code.text = Levels.ALL[STEP_3]["solution"]
	await _main.start_run(false, true)
	_main.screen.result.press_next()
	t._expect(_main._level_index == STEP_4 and req.in_intro() and edit.has_focus(),
			"intro: plays after [▶ 다음 레벨] with editor focused")
	_main.screen.list_pressed.emit()
	_main._list._choose(STEP_24)
	t._expect(_main._level_index == STEP_24 and req.in_intro() and edit.has_focus(),
			"intro: plays after [지도] with editor focused")

	# Leaving tree during intro leaves no running timer or error.
	t.root.remove_child(_main)
	t._expect(not req.in_intro(), "intro: stops cleanly on exit tree")
	_main.free()
	_main = null

	# Dev flags (--level / --shot) open the level with the request at once, not waiting for an intro.
	await _start(t, "intro_dev")
	var dev := DevTools.new(_main, {"level": "3"})
	await dev.run()
	t._expect(_main._level_index == STEP_3 and not _main.screen.request.in_intro() and _main.screen.request.shown_text().contains("방향을 바꾸며"),
			"intro: dev --level shows request immediately without intro")


func test_focus_after_blank_click(t: SceneTree) -> void:
	await _start(t, "focus_extra")
	var edit: CodeEdit = _main.screen.code.edit
	var card: ResultCard = _main.screen.result
	var sol_3: String = Levels.ALL[STEP_3]["solution"]

	# Review point (a): left press on blank paper, level title, or star row with result card open focuses editor.
	await _open(t, STEP_3, sol_3)
	for spot: Array in [
		["blank paper", Vector2(10, 860)],
		["level title", _main.screen._title.get_global_rect().get_center()],
		["star row", _main.screen._stars.get_global_rect().get_center()],
	]:
		await _main.start_run(false, true)
		_click(t, spot[1])
		t._expect(not card.visible and edit.has_focus(), "focus: left press on %s closes card and focuses editor" % spot[0])
