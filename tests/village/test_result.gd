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
	await test_focus_trap_and_mouse_zones(t)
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


func _click(t: SceneTree, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.factor = 1.0
		click.pressed = down
		click.position = at
		click.global_position = at
		t.root.push_input(click, true)


func _key_tap(t: SceneTree, keycode: Key, shift: bool = false, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.pressed = true
	t.root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	t.root.push_input(event)


func _result(index: int, goals: Array[Dictionary], mask: int, lines: int, count: int,
		tips: Array[String] = [], next: int = -1, all_done: bool = false, kept: int = -1) -> Dictionary:
	var out := {
		"index": index,
		"goals": goals,
		"mask": mask,
		"lines": lines,
		"count": count,
		"tips": tips,
		"next": next,
		"all_done": all_done,
	}
	if kept >= 0:
		out["kept"] = kept
	return out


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
	t._expect(ResultCard.next_in(2, now) == 3 and ResultCard.next_in(7, now) == 23 and ResultCard.next_in(23, now) == -1,
			"next: the list of the review build (3 -> 4, 8 -> 24 -> none)")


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
		t._expect(not card.has_kept_row() and card.kept_stars().is_empty(), "kept: omitted/equal hides kept row (mask %d)" % mask)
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

	# I2: kept-stars line appears iff kept differs from this run's mask, in goal order.
	for kcase: Array in [
		[0b001, 0b001, false, []],
		[0b111, 0b111, false, []],
		[0b001, 0b111, true, [true, true, true]],
		[0b001, 0b011, true, [true, true, false]],
		[0b001, 0b101, true, [true, false, true]],
		[0b101, 0b111, true, [true, true, true]],
	]:
		card.open_result(_result(2, goals_3, kcase[0], 14, 14, [], 3, false, kcase[1]))
		t._expect(card.has_kept_row() == kcase[2] and card.kept_stars() == kcase[3],
				"kept: mask=%d kept=%d -> shown=%s stars=%s" % [kcase[0], kcase[1], card.has_kept_row(), card.kept_stars()])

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


func test_focus_trap_and_mouse_zones(t: SceneTree) -> void:
	var screen := LevelScreen.new()
	t.root.add_child(screen)
	await t.process_frame
	var goals := Levels.star_goals(Levels.ALL[2], 0, 10)
	screen.show_level(2, goals, 7)
	screen.code.text = "move()\n".repeat(25)
	screen.request.say("부탁 해결", Dialogue.for_level(2)["success"], "happy")
	await t.process_frame

	# Shared RunButton class for both the screen's run button and the card's next button.
	t._expect(screen._run is RunButton and screen.result._next is RunButton, "run_button: one shared RunButton class")

	# Finding 2: Tab, Shift+Tab and arrows stay inside the open card (with next button).
	screen.result.open_result(_result(2, goals, 7, 10, 10, [], 5, false))
	var btns := screen.result.visible_buttons()
	var left_card := false
	for tap: Array in [
		[KEY_TAB, false], [KEY_TAB, false], [KEY_TAB, false],
		[KEY_TAB, true], [KEY_BACKTAB, true],
		[KEY_RIGHT, false], [KEY_DOWN, false], [KEY_LEFT, false], [KEY_UP, false],
	]:
		_key_tap(t, tap[0], tap[1])
		var owner := t.root.gui_get_focus_owner()
		if not owner in btns:
			left_card = true
	t._expect(not left_card, "focus: Tab, Shift+Tab and arrows stay among card buttons (with next)")

	# Finding 2: without next button, nothing takes focus on open and Enter does not reset; Tab cycles inside card.
	var again_count := [0]
	screen.result.again_pressed.connect(func() -> void: again_count[0] += 1)
	screen.result.open_result(_result(23, Levels.star_goals(Levels.ALL[23], 0, 0), 7, 8, 60, [], -1, false))
	t._expect(t.root.gui_get_focus_owner() == null, "focus: no button focused on open without next")
	await t.create_timer(0.65).timeout
	_key_tap(t, KEY_ENTER)
	t._expect(screen.result.visible and again_count[0] == 0, "focus: Enter without focus does not reset")
	var btns_no_next := screen.result.visible_buttons()
	_key_tap(t, KEY_TAB)
	t._expect(t.root.gui_get_focus_owner() == btns_no_next[0], "focus: first Tab focuses first card button")
	_key_tap(t, KEY_TAB)
	t._expect(t.root.gui_get_focus_owner() == btns_no_next[1], "focus: second Tab focuses second card button")
	_key_tap(t, KEY_TAB)
	t._expect(t.root.gui_get_focus_owner() == btns_no_next[0], "focus: Tab wraps back inside card")
	_key_tap(t, KEY_LEFT)
	t._expect(t.root.gui_get_focus_owner() == btns_no_next[1], "focus: Left wraps back inside card")

	# Finding 3: wheel, right and middle buttons do not close the card; wheel still scrolls editor.
	screen.result.open_result(_result(2, goals, 7, 10, 10, [], 5, false))
	screen.code.edit.scroll_vertical = 0.0
	await t.process_frame
	var ed_center := screen.code.edit.get_global_rect().get_center()
	var scroll_before := screen.code.edit.scroll_vertical
	_click(t, ed_center, MOUSE_BUTTON_WHEEL_DOWN)
	await t.process_frame
	t._expect(screen.result.visible and screen.code.edit.scroll_vertical > scroll_before,
			"mouse: wheel scrolls editor while card stays open (%.1f -> %.1f)" % [scroll_before, screen.code.edit.scroll_vertical])
	_click(t, ed_center, MOUSE_BUTTON_WHEEL_UP)
	var village_spot := screen.stage.area.position + Vector2(20, 20)
	for mb: MouseButton in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_click(t, village_spot, mb)
	t._expect(screen.result.visible, "mouse: right, middle and wheel do not close card")

	# Finding 6: left click on request [부탁 보기] and values [실행 기록] reaches them and card stays open.
	screen.values.show_values({"scope": "", "values": [{"name": "n", "value": 1}]})
	await t.process_frame
	var back_btn: Button = screen.request._back
	_click(t, back_btn.get_global_rect().get_center())
	t._expect(screen.result.visible and screen.request.tag_text() == "", "mouse: request [부탁 보기] works and card stays")
	var log_btn: Button = screen.values._button
	var hist_before: bool = screen.values.shows_log()
	_click(t, log_btn.get_global_rect().get_center())
	t._expect(screen.result.visible and screen.values.shows_log() != hist_before, "mouse: values [실행 기록] works and card stays")

	# Finding 6: left click on left half closes card without emitting again_pressed and reaches the pressed control.
	again_count[0] = 0
	var hint_fired := [0]
	screen.hint_pressed.connect(func() -> void: hint_fired[0] += 1)
	_click(t, screen._hint.get_global_rect().get_center())
	t._expect(not screen.result.visible and again_count[0] == 0 and hint_fired[0] == 1,
			"mouse: left-half click closes card without reset and reaches [힌트]")

	# Finding 6: left click on village closes card and emits again_pressed.
	screen.result.open_result(_result(2, goals, 7, 10, 10, [], 5, false))
	_click(t, screen.stage.area.position + Vector2(20, 20))
	t._expect(not screen.result.visible and again_count[0] == 1, "mouse: village click closes card and emits again_pressed")

	screen.queue_free()
	await t.process_frame


func test_layout_windows_and_style(t: SceneTree) -> void:
	var screen := LevelScreen.new()
	t.root.add_child(screen)
	await t.process_frame
	var goals_24 := Levels.star_goals(Levels.ALL[23], 0, 0)
	var tips_24 := _tips_for(23, goals_24, 1)

	var no_tips: Array[String] = []
	var one_tip_24 := _tips_for(23, goals_24, 0b011)
	for window: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1600, 1280)]:
		t.root.size = window
		await t.process_frame
		# [mask, kept, tips]
		for case: Array in [[7, 7, no_tips], [1, 1, tips_24], [1, 7, no_tips], [1, 3, one_tip_24]]:
			var case_tips: Array[String] = case[2]
			screen.show_level(23, goals_24, case[1])
			screen.result.open_result(_result(23, goals_24, case[0], 12, 80, case_tips, 5, false, case[1]))
			await t.process_frame
			var all := Rect2(Vector2.ZERO, screen.size).grow(0.5)
			var rect := screen.result.get_global_rect()
			t._expect(all.encloses(rect), "layout %s mask %d kept %d: inside screen %s in %s" % [window, case[0], case[1], rect, all])
			t._expect(screen.stage.area.grow(0.5).encloses(rect),
					"layout %s mask %d kept %d: inside village area %s in %s" % [window, case[0], case[1], rect, screen.stage.area])
			t._expect(rect.size.x == ResultCard.WIDTH and rect.size.y >= ResultCard.HEIGHT,
					"layout %s mask %d kept %d: card size %s" % [window, case[0], case[1], rect.size])
			var center_diff := rect.get_center().distance_to(screen.stage.area.get_center())
			t._expect(center_diff < 2.0, "layout %s mask %d kept %d: centered in village (off by %.1f)" % [window, case[0], case[1], center_diff])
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
			# Finding 8: inspect the real visible controls of the open card (font sizes, contrast, content height).
			var small_fonts: Array = []
			var low_contrast: Array = []
			var clipped: Array = []
			for child: Control in screen.result.find_children("*", "Control", true, false):
				if not child.is_visible_in_tree():
					continue
				if child is Label:
					var fs := child.get_theme_font_size("font_size")
					if fs < 16:
						small_fonts.append("%s:%d" % [child.text, fs])
					var col := child.get_theme_color("font_color")
					if Paper.contrast(col, Paper.PAPER) < 4.5:
						low_contrast.append("%s:%.1f" % [child.text, Paper.contrast(col, Paper.PAPER)])
				elif child is RichTextLabel:
					for key in ["normal_font_size", "bold_font_size", "mono_font_size"]:
						var fs := child.get_theme_font_size(key)
						if fs < 16:
							small_fonts.append("rich/%s:%d" % [key, fs])
					var col := child.get_theme_color("default_color")
					if Paper.contrast(col, Paper.PAPER) < 4.5:
						low_contrast.append("rich:%.1f" % Paper.contrast(col, Paper.PAPER))
					if child.size.y < child.get_content_height():
						clipped.append("rich %.0f < %d" % [child.size.y, child.get_content_height()])
				elif child is Button:
					var fs := child.get_theme_font_size("font_size")
					if fs < 16:
						small_fonts.append("btn/%s:%d" % [child.text, fs])
					if not child is RunButton:
						var col := child.get_theme_color("font_color")
						if Paper.contrast(col, Paper.PAPER) < 4.5:
							low_contrast.append("btn/%s:%.1f" % [child.text, Paper.contrast(col, Paper.PAPER)])
			t._expect(small_fonts.is_empty(), "style %s mask %d: real control fonts >= 16 %s" % [window, case[0], small_fonts])
			t._expect(low_contrast.is_empty(), "style %s mask %d: real control contrast >= 4.5 %s" % [window, case[0], low_contrast])
			t._expect(clipped.is_empty(), "style %s mask %d: text fits box %s" % [window, case[0], clipped])

	# Also verify text fits its box and card stays inside village across all 46 levels (with and without kept row).
	var clipped_levels: Array = []
	var overflow_levels: Array = []
	for window: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1600, 1280)]:
		t.root.size = window
		await t.process_frame
		for i in Levels.ALL.size():
			var g := Levels.star_goals(Levels.ALL[i], 0, 10)
			for kcase: Array in [[1, 1], [1, 0b011], [1, 0b111]]:
				var tips := _tips_for(i, g, kcase[1])
				screen.show_level(i, g, kcase[1])
				screen.result.open_result(_result(i, g, kcase[0], 99, 99, tips, -1, false, kcase[1]))
				await t.process_frame
				var rect := screen.result.get_global_rect()
				if screen.result._words.size.y < screen.result._words.get_content_height():
					clipped_levels.append("%s/%d/%d" % [window, Levels.number(i), kcase[1]])
				if not screen.stage.area.grow(0.5).encloses(rect):
					overflow_levels.append("%s/%d/%d (%s vs %s)" % [window, Levels.number(i), kcase[1], rect, screen.stage.area])
	t._expect(clipped_levels.is_empty(), "style: all 46 levels fit dialogue box %s" % [clipped_levels])
	t._expect(overflow_levels.is_empty(), "layout: all 46 levels with kept row stay inside village %s" % [overflow_levels])

	# Custom-drawn star row font sizes and colors.
	t._expect(ResultCard.STAR_FONT >= 16 and ResultCard.COUNT_FONT >= 16 and ResultCard.KEPT_FONT >= 16, "style: star row fonts >= 16")
	for color: Color in [Paper.INK, Paper.SOFT, Paper.CORAL]:
		t._expect(Paper.contrast(color, Paper.PAPER) >= 4.5, "contrast: %s on paper %.1f" % [color.to_html(false), Paper.contrast(color, Paper.PAPER)])

	screen.queue_free()
	await t.process_frame
