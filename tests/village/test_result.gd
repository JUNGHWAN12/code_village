extends RefCounted
## ResultCard: star rows, villager words, next-level order, held-Enter guard and layout across window sizes.


func run(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)
	var window := t.root.size
	t.root.size = Vector2i(1600, 900)
	test_next_in(t)
	await test_star_rows_and_words(t)
	await test_buttons_and_signals(t)
	await test_held_enter_guard(t)
	await test_layout_windows_and_style(t)
	t.root.size = window
	await t.process_frame
	t.done()


func _key(t: SceneTree, keycode: Key, pressed: bool, echo: bool = false, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.echo = echo
	event.ctrl_pressed = ctrl
	t.root.push_input(event)


func _click(t: SceneTree, at: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		t.root.push_input(click, true)


func _result(index: int, goals: Array[Dictionary], mask: int, lines: int, count: int,
		tips: Array[String] = [], next: int = -1, all_done: bool = false) -> Dictionary:
	return {
		"index": index,
		"goals": goals,
		"mask": mask,
		"lines": lines,
		"count": count,
		"tips": tips,
		"next": next,
		"all_done": all_done,
	}


func _tips_for(index: int, goals: Array[Dictionary], mask: int) -> Array[String]:
	var out: Array[String] = []
	for i in goals.size():
		var tip := "" if mask & (1 << i) else Dialogue.star_hint(index, goals[i]["kind"])
		if tip != "" and not tip in out:
			out.append(tip)
	return out


func test_next_in(t: SceneTree) -> void:
	var stage2: Array = [0, 1, 2, 3, 4, 5, 6, 7, 23]
	t._expect(ResultCard.next_in(23, stage2) == -1, "next: 24 has no next in 1..8+24")
	t._expect(ResultCard.next_in(2, stage2) == 3, "next: 3 -> 4 in 1..8+24")
	t._expect(ResultCard.next_in(7, stage2) == 23, "next: 8 -> 24 in 1..8+24")
	t._expect(ResultCard.next_in(0, stage2) == 1, "next: 1 -> 2 in 1..8+24")
	var unsorted: Array = [23, 2, 7, 3]
	t._expect(ResultCard.next_in(2, unsorted) == 3 and ResultCard.next_in(7, unsorted) == 23 and ResultCard.next_in(23, unsorted) == -1,
			"next: follows display number order regardless of list order")
	t._expect(ResultCard.next_in(-1, stage2) == -1 and ResultCard.next_in(999, stage2) == -1, "next: unknown index -> -1")
	var now: Array = load("res://scripts/main.gd").REVIEW_LEVELS
	t._expect(ResultCard.next_in(2, now) == 5 and ResultCard.next_in(5, now) == 23 and ResultCard.next_in(23, now) == -1,
			"next: current review list (3 -> 6 -> 24 -> none)")


func test_star_rows_and_words(t: SceneTree) -> void:
	var card := ResultCard.new()
	t.root.add_child(card)
	await t.process_frame

	# All 8 star-mask combinations on level 24 (clear, lines, ops).
	var goals_24 := Levels.star_goals(Levels.ALL[23], 0, 0)
	var success_24 := String(Dialogue.for_level(23)["success"]).replace("[code]", "").replace("[/code]", "")
	for mask in 8:
		var tips := _tips_for(23, goals_24, mask)
		card.open_result(_result(23, goals_24, mask, 9, 71, tips, -1, false))
		var expected := [
			["부탁 해결", "", (mask & 1) != 0],
			[Levels.star_text(goals_24[1]), "지금 9줄", (mask & 2) != 0],
			[Levels.star_text(goals_24[2]), "지금 71번", (mask & 4) != 0],
		]
		t._expect(card.star_rows() == expected, "rows: level 24 mask %d -> %s" % [mask, card.star_rows()])
		var words := card.shown_text()
		var has_all := words.contains(success_24)
		for tip in tips:
			has_all = has_all and words.contains(tip.replace("[code]", "").replace("[/code]", ""))
		t._expect(has_all, "words: level 24 mask %d has success and %d tips -> %s" % [mask, tips.size(), words])
		if tips.is_empty():
			t._expect(words == success_24, "words: mask %d has only success line -> %s" % [mask, words])

	t._expect(card.title_text() == "레벨 클리어!", "title: normal clear")
	t._expect(card.face_name() == "olga_happy", "face: olga happy")
	card.open_result(_result(23, goals_24, 7, 8, 60, [], -1, true))
	t._expect(card.title_text() == "모든 레벨 완료!", "title: all 46 cleared")

	# Non-par star kinds: steps (with known and unknown target) and ops, plus seeded two-lines level.
	var goals_3 := Levels.star_goals(Levels.ALL[2], 0, 10)
	card.open_result(_result(2, goals_3, 0b101, 12, 10, _tips_for(2, goals_3, 0b101), 3, false))
	t._expect(card.star_rows() == [
		["부탁 해결", "", true],
		["코드 10줄 이하", "지금 12줄", false],
		["명령 10번 이하", "지금 10번", true],
	], "rows: steps star -> %s" % [card.star_rows()])
	t._expect(card.face_name() == "granny_happy", "face: granny happy")

	var goals_unknown := Levels.star_goals(Levels.ALL[2], 0, -1)
	card.open_result(_result(2, goals_unknown, 0b011, 10, 14, [], 3, false))
	t._expect(card.star_rows()[2] == ["명령 수 줄이기", "지금 14번", false], "rows: unknown steps target -> %s" % [card.star_rows()[2]])

	var seeded_idx := Levels.ALL.find_custom(func(lv: Dictionary) -> bool: return lv.has("seeds") and not lv.has("star_steps"))
	var goals_seed := Levels.star_goals(Levels.ALL[seeded_idx], 0, -1)
	card.open_result(_result(seeded_idx, goals_seed, 0b011, int(Levels.ALL[seeded_idx]["par"]) + 2, 0, [], -1, false))
	t._expect(card.star_rows()[1][1].ends_with("줄") and card.star_rows()[2][1].ends_with("줄"),
			"rows: seeded level has two line stars -> %s" % [card.star_rows()])

	card.free()


func test_buttons_and_signals(t: SceneTree) -> void:
	var card := ResultCard.new()
	t.root.add_child(card)
	card.position = Vector2(200, 150)
	await t.process_frame

	var heard: Array = []
	card.again_pressed.connect(func() -> void: heard.append("again"))
	card.list_pressed.connect(func() -> void: heard.append("list"))
	card.next_pressed.connect(func() -> void: heard.append("next"))

	var goals := Levels.star_goals(Levels.ALL[2], 0, 10)
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	t._expect(card.visible and card.has_next_button() and card.next_button_focused(), "buttons: next visible and focused")
	card.press_next()
	t._expect(not card.visible and heard == ["next"], "buttons: next emits next_pressed only -> %s" % [heard])

	heard.clear()
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	card.press_list()
	t._expect(not card.visible and heard == ["list"], "buttons: list emits list_pressed only -> %s" % [heard])

	heard.clear()
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	card.press_again()
	t._expect(not card.visible and heard == ["again"], "buttons: again emits again_pressed -> %s" % [heard])

	heard.clear()
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	_key(t, KEY_ESCAPE, true)
	_key(t, KEY_ESCAPE, false)
	t._expect(not card.visible and heard == ["again"], "keys: Esc closes and emits again_pressed -> %s" % [heard])

	heard.clear()
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	_click(t, Vector2(10, 10))
	t._expect(not card.visible and heard == ["again"], "mouse: click outside closes and emits again_pressed -> %s" % [heard])

	# No next level: next button is hidden, Enter does nothing.
	heard.clear()
	card.open_result(_result(23, Levels.star_goals(Levels.ALL[23], 0, 0), 7, 8, 60, [], -1, false))
	t._expect(not card.has_next_button(), "buttons: hidden when next == -1")
	await t.create_timer(0.65).timeout
	_key(t, KEY_ENTER, true)
	_key(t, KEY_ENTER, false)
	t._expect(card.visible and heard.is_empty(), "keys: Enter does nothing without a next level")

	card.free()


func test_held_enter_guard(t: SceneTree) -> void:
	var card := ResultCard.new()
	t.root.add_child(card)
	await t.process_frame

	var fired := [0]
	card.next_pressed.connect(func() -> void: fired[0] += 1)
	var goals := Levels.star_goals(Levels.ALL[2], 0, 10)

	# Enter held down BEFORE the card opens (e.g. student ran with Ctrl+Enter and kept holding Enter).
	_key(t, KEY_ENTER, true, false, true)
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	_key(t, KEY_ENTER, true, true, false)
	t._expect(fired[0] == 0 and card.visible, "enter: echo right after open ignored")
	await t.create_timer(0.65).timeout
	_key(t, KEY_ENTER, true, true, false)
	t._expect(fired[0] == 0 and card.visible, "enter: held echo even past 0.6 s ignored")
	_key(t, KEY_ENTER, false)
	_key(t, KEY_ENTER, true, false, true)
	_key(t, KEY_ENTER, false, false, true)
	t._expect(fired[0] == 0 and card.visible, "enter: Ctrl+Enter does not advance")
	_key(t, KEY_ENTER, true)
	_key(t, KEY_ENTER, false)
	t._expect(fired[0] == 1 and not card.visible, "enter: fresh Enter after release and 0.6 s advances")

	# Clean open: Enter pressed before 0.6 s is ignored; after 0.6 s it works.
	fired[0] = 0
	card.open_result(_result(2, goals, 7, 10, 10, [], 3, false))
	await t.create_timer(0.15).timeout
	_key(t, KEY_ENTER, true)
	_key(t, KEY_ENTER, false)
	t._expect(fired[0] == 0 and card.visible, "enter: Enter at 0.15 s is ignored")
	await t.create_timer(0.55).timeout
	_key(t, KEY_ENTER, true)
	_key(t, KEY_ENTER, false)
	t._expect(fired[0] == 1 and not card.visible, "enter: Enter after 0.6 s advances")

	card.free()


func test_layout_windows_and_style(t: SceneTree) -> void:
	var screen := LevelScreen.new()
	t.root.add_child(screen)
	await t.process_frame
	var goals_24 := Levels.star_goals(Levels.ALL[23], 0, 0)
	var tips_24 := _tips_for(23, goals_24, 1)

	var no_tips: Array[String] = []
	for window: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1600, 1280)]:
		t.root.size = window
		await t.process_frame
		for case: Array in [[7, no_tips], [1, tips_24]]:
			var case_tips: Array[String] = case[1]
			screen.show_level(23, goals_24, case[0])
			screen.result.open_result(_result(23, goals_24, case[0], 12, 80, case_tips, 5, false))
			await t.process_frame
			var all := Rect2(Vector2.ZERO, screen.size).grow(0.5)
			var rect := screen.result.get_global_rect()
			t._expect(all.encloses(rect), "layout %s mask %d: inside screen %s in %s" % [window, case[0], rect, all])
			t._expect(rect.size.x == ResultCard.WIDTH and rect.size.y >= ResultCard.HEIGHT,
					"layout %s mask %d: card size %s" % [window, case[0], rect.size])
			var center_diff := rect.get_center().distance_to(screen.stage.area.get_center())
			t._expect(center_diff < 2.0, "layout %s mask %d: centered in village (off by %.1f)" % [window, case[0], center_diff])
			var buttons := screen.result.visible_buttons()
			var bad: Array = []
			for i in buttons.size():
				var br: Rect2 = buttons[i].get_global_rect()
				if not rect.grow(0.5).encloses(br):
					bad.append("button %s outside card" % buttons[i].text)
				for other: Button in buttons.slice(i + 1):
					if br.grow(-0.5).intersects(other.get_global_rect()):
						bad.append("%s overlaps %s" % [buttons[i].text, other.text])
			t._expect(bad.is_empty(), "layout %s mask %d: buttons clean %s" % [window, case[0], bad])
			t._expect(screen.result.smallest_font_size() >= 16, "style: no font under 16 px (%d)" % screen.result.smallest_font_size())

	# Contrast of every text color used on the card against paper.
	for color: Color in [Paper.INK, Paper.SOFT, Paper.CORAL]:
		t._expect(Paper.contrast(color, Paper.PAPER) >= 4.5, "contrast: %s on paper %.1f" % [color.to_html(false), Paper.contrast(color, Paper.PAPER)])

	screen.queue_free()
	await t.process_frame
