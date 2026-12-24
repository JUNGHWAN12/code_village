extends "res://tests/game_kit.gd"
## The whole game in its real scene: keys and buttons in and after a run, result card, intro.

const STEP_4 := 3


func run(t: SceneTree) -> void:
	await _begin(t)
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
	await test_selection_goes_away(t)
	await test_focus_after_a_click(t)
	await test_result_card(t)
	await test_result_card_cancelled_in_celebration(t)
	await test_result_card_held_enter(t)
	await test_result_card_focus_and_hotkeys(t)
	await test_intro_and_first_steps(t)
	await test_focus_after_blank_click(t)
	await _end(t)
	t.done()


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
