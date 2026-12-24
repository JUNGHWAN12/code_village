extends "res://tests/screen_kit.gd"
## The code editor of the level screen: command cards, slots, undo, the way out of a block, marks and completion.


func run(t: SceneTree) -> void:
	await _begin(t)
	await test_insert(t)
	await test_slots(t)
	await test_not_slot(t)
	await test_slot_keys(t)
	await test_slot_ends(t)
	await test_slot_continues(t)
	await test_enter_before_colon(t)
	await test_undo_selection(t)
	await test_else_cards(t)
	await test_tabs(t)
	await test_empty_steps(t)
	await test_undo_closes_the_list(t)
	await test_random_walk(t)
	await test_card_lines(t)
	await test_way_out(t)
	await test_way_out_hidden(t)
	await test_way_out_steps(t)
	await test_way_out_undo(t)
	await test_way_out_drag(t)
	await test_way_out_held(t)
	await test_number_note(t)
	await test_value_cards(t)
	await test_flash(t)
	await test_marks(t)
	await test_follow(t)
	await test_completion(t)
	test_code_colors(t)
	await _end(t)
	t.done()


## Selecting asks for the place of the mouse, which the window has not without a display. A view of its own takes it
## from the events.
func _into_view(t: SceneTree) -> void:
	var view := SubViewport.new()
	view.size = t.root.size
	t.root.add_child(view)
	_screen.reparent(view, false)


func _out_of_view(t: SceneTree) -> void:
	var view := _screen.get_viewport()
	_screen.reparent(t.root, false)
	view.queue_free()
	await t.process_frame


## The left button goes down at `from`, the mouse moves to `to` in steps and lets go there unless `hold`.
func _drag(t: SceneTree, from: Vector2, to: Vector2, hold: bool = false, steps: int = 4) -> void:
	_left(t, from, true)
	for i in steps:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = from.lerp(to, (i + 1.0) / steps)
		motion.global_position = motion.position
		motion.relative = (to - from) / steps
		_screen.get_viewport().push_input(motion, true)
	if not hold:
		_left(t, to, false)


func _left(t: SceneTree, at: Vector2, down: bool, double: bool = false, shift: bool = false, ctrl: bool = false, alt: bool = false) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.double_click = double
	click.shift_pressed = shift
	click.ctrl_pressed = ctrl
	click.alt_pressed = alt
	click.position = at
	click.global_position = at
	_screen.get_viewport().push_input(click, true)


# --- Editor ---------------------------------------------------------------------


func test_insert(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	code.text = "while not at_goal():\n    move()"
	code.insert("if is_blocked():\n    ", false)
	t._expect(code.text == "while not at_goal():\n    move()\n    if is_blocked():\n        ", "insert: a block inside a block -> %s" % [code.text])
	code.insert("turn_left()", false)
	t._expect(code.text.ends_with("if is_blocked():\n        turn_left()"), "insert: into the empty line -> %s" % [code.text])
	code.text = "if "
	code.insert("not ", true)
	code.insert("at_goal()", true)
	t._expect(code.text == "if not at_goal()", "insert: into the line -> %s" % [code.text])
	_screen.set_running(true, false)
	code.insert("pick()", false)
	t._expect(code.text == "if not at_goal()", "insert: not while running")
	_screen.set_running(false, false)
	code.text = ""
	_button("move()").pressed.emit()
	await t.process_frame
	t._expect(code.text == "move()", "insert: from a card -> %s" % code.text)


# --- Cards one after another -----------------------------------------------------


## A press on a card, by its label in the palette: CardPanel.picked -> LevelScreen -> CodePanel.insert.
func _card(label: String) -> void:
	for groups: Dictionary in [CommandCards.PALETTE, CommandCards.PALETTE_MORE]:
		for cards: Array in groups.values():
			for card: Array in cards:
				if card[0] == label:
					_screen.cards.picked.emit(card[1], card[4], CommandCards.SLOTS.get(label, ""))
					return
	push_error("no card " + label)


## Letter by letter, with a frame after each so that completion can open as it does for a player.
func _type(t: SceneTree, text: String) -> void:
	for ch in text:
		_key(t, KEY_NONE, ch.unicode_at(0))
		await t.process_frame


func _start(t: SceneTree, text: String = "") -> void:
	_screen.code.text = text
	_screen.code.edit.grab_focus()
	await t.process_frame


func _cards_give(t: SceneTree, start: String, labels: Array, expected: String) -> void:
	await _start(t, start)
	for label: String in labels:
		_card(label)
		await t.process_frame
	t._expect(_screen.code.text == expected, "slots: %s %s -> %s" % [[start], labels, [_screen.code.text]])


func test_slots(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	for card: Dictionary in CommandCards.for_level(Levels.ALL[_index(8)]):
		t._expect(card["slot"] == CommandCards.SLOTS.get(card["label"], ""), "slots: card %s" % card["label"])
	for label: String in CommandCards.SLOTS:
		await _start(t)
		_card(label)
		t._expect(code.slot_text() == CommandCards.SLOTS[label], "slots: %s selects %s" % [label, [code.slot_text()]])
		t._expect(code.edit.get_caret_line() == 0, "slots: %s on its first line" % label)
	await _cards_give(t, "", ["if ...:", "on_apple()", "pick()"], "if on_apple():\n    pick()")
	await _cards_give(t, "", ["if ...:", "not", "is_blocked()", "move()"], "if not is_blocked():\n    move()")
	await _cards_give(t, "", ["while ...:", "not"], "while not at_goal():\n    ")
	t._expect(code.slot_text() == "not at_goal()", "slots: not keeps a not -> %s" % code.slot_text())
	await _cards_give(t, "", ["if ...:", "not", "not"], "if not is_blocked():\n    ")
	t._expect(code.slot_text() == "is_blocked()", "slots: the condition stays selected -> %s" % code.slot_text())
	await _cards_give(t, "", ["while ...:", "is_blocked()"], "while is_blocked():\n    ")
	t._expect(code.slot_text() == "" and code.edit.get_caret_line() == 1 and code.edit.get_caret_column() == 4, "slots: filled, caret in the body")
	await _cards_give(t, "", ["if ...:", "pick()"], "if is_blocked():\n    pick()")
	await _cards_give(t, "", ["repeat N:", "if ...:", "on_apple()", "pick()"], "repeat 3:\n    if on_apple():\n        pick()")
	await _cards_give(t, "", ["for x in 목록:", "segments()", "move()"], "for step in segments():\n    move()")
	await _cards_give(t, "", ["for x in 목록:", "move()"], "for step in route():\n    move()")
	# A second card on a line goes in at the caret, as before.
	await _cards_give(t, "", ["if ...:", "on_apple()", "n", "n"], "if on_apple():\n    n")
	# Above other code: the body line is still the one under the header.
	await _start(t, "move()\n")
	code.edit.set_caret_line(0)
	code.edit.set_caret_column(0)
	_card("if ...:")
	_card("on_apple()")
	_card("pick()")
	t._expect(code.text == "move()\nif on_apple():\n    pick()\n", "slots: before a blank line -> %s" % [code.text])
	# The buttons themselves.
	_open(4)
	await _start(t)
	for label: String in ["repeat N:", "move()"]:
		_button(label.replace("...", "…")).pressed.emit()
		await t.process_frame
	t._expect(code.text == "repeat 3:\n    move()", "slots: from the buttons -> %s" % [code.text])
	# One press, one step back.
	await _start(t)
	_card("if ...:")
	_card("on_apple()")
	code.edit.undo()
	t._expect(code.text == "if is_blocked():\n    ", "slots: undo of a filled slot -> %s" % [code.text])
	code.edit.undo()
	t._expect(code.text == "", "slots: undo of a block -> %s" % [code.text])


## Pressing the matching condition card over a waiting "not <condition>" slot keeps it and finishes the slot.
func test_not_slot(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	var errors := ErrorCount.new()
	OS.add_logger(errors)
	# Real mouse clicks on the card buttons: while …: then at_goal().
	await _start(t)
	_press(t, _button("while …:").get_global_rect().get_center())
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    " and code.slot_text() == "not at_goal()", "not slot: while waits on not at_goal()")
	_press(t, _button("at_goal()").get_global_rect().get_center())
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    ", "not slot: at_goal() keeps not at_goal() -> %s" % [code.text])
	t._expect(code.slot_text() == "" and not edit.has_selection(), "not slot: slot is finished")
	t._expect(edit.get_caret_line() == 1 and edit.get_caret_column() == 4, "not slot: caret in body -> %d:%d" % [edit.get_caret_line(), edit.get_caret_column()])
	t._expect(edit.has_focus() and code.flashed_line() == 0, "not slot: focus and flash -> %s %d" % [edit.has_focus(), code.flashed_line()])
	t._expect(code.way_out_text() == "여기를 누르면 반복 밖에 써요", "not slot: way out open -> %s" % [code.way_out_text()])
	# Next line card goes into the body.
	_press(t, _button("move()").get_global_rect().get_center())
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    move()", "not slot: next card in body -> %s" % [code.text])
	# Undo and redo stay right (after body card, and right after the kept slot).
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    " and edit.get_caret_line() == 1 and edit.get_caret_column() == 4,
			"not slot: undo body card -> %s %d:%d" % [[code.text], edit.get_caret_line(), edit.get_caret_column()])
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.text == "", "not slot: undo while -> %s" % [code.text])
	_key(t, KEY_Y, 0, false, true)
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    " and code.slot_text() == "not at_goal()", "not slot: redo while brings slot back")
	_key(t, KEY_Y, 0, false, true)
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    move()", "not slot: redo body card -> %s" % [code.text])
	# Continuing card right after counts as behind the filled slot, just like any other fill.
	await _start(t)
	_press(t, _button("while …:").get_global_rect().get_center())
	await t.process_frame
	_press(t, _button("at_goal()").get_global_rect().get_center())
	await t.process_frame
	_card("is not None")
	await t.process_frame
	t._expect(code.text == "while not at_goal() is not None:\n    " and edit.get_caret_line() == 1 and edit.get_caret_column() == 4,
			"not slot: continuing card goes behind it -> %s" % [code.text])
	# Nested inside a block: caret and flash follow the header line.
	await _start(t, "repeat 3:\n    ")
	_press(t, _button("while …:").get_global_rect().get_center())
	await t.process_frame
	_press(t, _button("at_goal()").get_global_rect().get_center())
	await t.process_frame
	t._expect(code.text == "repeat 3:\n    while not at_goal():\n        " and edit.get_caret_line() == 2 and edit.get_caret_column() == 8
			and code.flashed_line() == 1, "not slot: nested caret and flash -> %d:%d flash %d" % [edit.get_caret_line(), edit.get_caret_column(), code.flashed_line()])
	# Redo safety when a redo step already exists before pressing at_goal().
	await _start(t)
	_press(t, _button("while …:").get_global_rect().get_center())
	await t.process_frame
	_press(t, _button("is_blocked()").get_global_rect().get_center())
	await t.process_frame
	_key(t, KEY_Z, 0, false, true)
	_press(t, _button("at_goal()").get_global_rect().get_center())
	await t.process_frame
	t._expect(code.text == "while not at_goal():\n    " and code.slot_text() == "" and edit.get_caret_line() == 1 and edit.has_redo(),
			"not slot: keeps redo intact")
	_key(t, KEY_Y, 0, false, true)
	await t.process_frame
	t._expect(code.text == "while is_blocked():\n    ", "not slot: redo works afterwards -> %s" % [code.text])
	# Any other card still replaces the slot, and typing still replaces it.
	for other: String in ["is_blocked()", "on_apple()"]:
		await _start(t)
		_press(t, _button("while …:").get_global_rect().get_center())
		await t.process_frame
		_press(t, _button(other).get_global_rect().get_center())
		await t.process_frame
		t._expect(code.text == "while %s:\n    " % other and code.slot_text() == "" and edit.get_caret_line() == 1,
				"not slot: %s replaces it -> %s" % [other, [code.text]])
	await _start(t)
	_press(t, _button("while …:").get_global_rect().get_center())
	await t.process_frame
	await _type(t, "at_goal()")
	t._expect(code.text == "while at_goal():\n    " and code.slot_text() == "", "not slot: typing still replaces -> %s" % [code.text])
	# Applies to while, if, elif, and also robot conditions (r.at_goal(), r.is_blocked(), r.on_apple()).
	for header: String in ["while", "if", "elif"]:
		for cond: String in ["at_goal()", "is_blocked()", "on_apple()"]:
			await _start(t)
			var slot := "not " + cond
			code.insert("%s %s:\n    " % [header, slot], false, slot)
			await t.process_frame
			_press(t, _button(cond).get_global_rect().get_center())
			await t.process_frame
			t._expect(code.text == "%s %s:\n    " % [header, slot] and code.slot_text() == "" and edit.get_caret_line() == 1 and edit.get_caret_column() == 4,
					"not slot: %s %s kept -> %s" % [header, cond, [code.text]])
	_open(Levels.number(18))
	await t.process_frame
	for header: String in ["while", "if", "elif"]:
		for cond: String in ["r.at_goal()", "r.is_blocked()", "r.on_apple()"]:
			await _start(t)
			var slot := "not " + cond
			code.insert("%s %s:\n    " % [header, slot], false, slot)
			await t.process_frame
			_press(t, _button(cond).get_global_rect().get_center())
			await t.process_frame
			t._expect(code.text == "%s %s:\n    " % [header, slot] and code.slot_text() == "" and edit.get_caret_line() == 1 and edit.get_caret_column() == 4,
					"not slot: robot %s %s kept -> %s" % [header, cond, [code.text]])
	# Mismatch between plain and robot condition still replaces.
	await _start(t)
	_press(t, _button("while …:").get_global_rect().get_center())
	await t.process_frame
	_press(t, _button("r.at_goal()").get_global_rect().get_center())
	await t.process_frame
	t._expect(code.text == "while r.at_goal():\n    " and edit.get_caret_line() == 1, "not slot: r.at_goal() replaces not at_goal() -> %s" % [code.text])
	await _start(t)
	code.insert("while not r.at_goal():\n    ", false, "not r.at_goal()")
	_card("at_goal()")
	await t.process_frame
	t._expect(code.text == "while at_goal():\n    " and edit.get_caret_line() == 1, "not slot: at_goal() replaces not r.at_goal() -> %s" % [code.text])
	OS.remove_logger(errors)
	t._expect(errors.seen.is_empty(), "not slot: no engine errors %s" % [errors.seen])


## Typing, Enter, Tab and Backspace while a part waits.
func test_slot_keys(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	await _start(t)
	_card("repeat N:")
	await _type(t, "7")
	t._expect(code.slot_text() == "", "keys: typing ends the slot")
	_card("move()")
	t._expect(code.text == "repeat 7:\n    move()", "keys: a card after typing -> %s" % [code.text])
	await _start(t)
	_card("if ...:")
	_key(t, KEY_ENTER)
	await t.process_frame
	t._expect(code.text == "if is_blocked():\n    " and code.slot_text() == "", "keys: Enter keeps the condition -> %s" % [code.text])
	await _type(t, "move()")
	t._expect(code.text == "if is_blocked():\n    move()", "keys: typed in the body -> %s" % [code.text])
	for key: Array in [[KEY_KP_ENTER, false], [KEY_ENTER, true], [KEY_TAB, false], [KEY_TAB, true], [KEY_BACKTAB, true]]:
		await _start(t)
		_card("if ...:")
		_key(t, key[0], 0, key[1])
		await t.process_frame
		t._expect(code.text == "if is_blocked():\n    " and code.edit.get_caret_line() == 1 and code.edit.get_caret_column() == 4,
				"keys: %s %s goes to the body -> %s" % [OS.get_keycode_string(key[0]), key[1], [code.text]])
	for key: Key in [KEY_BACKSPACE, KEY_DELETE]:
		await _start(t)
		_card("if ...:")
		_key(t, key)
		await t.process_frame
		t._expect(code.text == "if :\n    " and code.slot_text() == "", "keys: erases the part -> %s" % [code.text])
		_card("on_apple()")
		t._expect(code.text == "if on_apple():\n    ", "keys: a card where it was -> %s" % [code.text])
	# Korean letters, as the IME commits them.
	await _start(t)
	_card("if ...:")
	await _type(t, "사과")
	t._expect(code.text == "if 사과:\n    " and code.slot_text() == "", "keys: Korean -> %s" % [code.text])
	# A typed word over the part, and the completion that goes with it.
	await _start(t)
	_card("if ...:")
	await _type(t, "on")
	t._expect(code.completing(), "keys: completion for a typed word")
	_key(t, KEY_ENTER)
	await t.process_frame
	t._expect(code.text == "if on_apple():\n    ", "keys: an accepted completion -> %s" % [code.text])
	# Asked for while the part waits: nothing to accept, so nothing can break it.
	await _start(t)
	_card("if ...:")
	code.edit.request_code_completion(true)
	await t.process_frame
	t._expect(not code.completing() and code.slot_text() == "is_blocked()", "keys: no completion list over a part")
	# A list that is open when a card is pressed does not stay.
	await _start(t)
	await _type(t, "mo")
	t._expect(code.completing(), "keys: a list is open")
	_card("if ...:")
	await t.process_frame
	t._expect(not code.completing(), "keys: a card closes it")
	# A card that ends in a word does not open one.
	await _start(t, "n = 0\nif n ")
	_card("is not None")
	await t.process_frame
	t._expect(not code.completing(), "keys: no list after a card")


func test_slot_ends(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	await _start(t, "move()\n")
	_card("if ...:")
	edit.undo()
	t._expect(code.slot_text() == "", "ends: undo")
	_card("on_apple()")
	t._expect(code.text == "move()\nif on_apple():\n    \n", "ends: the next card goes to the caret -> %s" % [code.text])
	await _start(t, "move()\n")
	_card("if ...:")
	await t.process_frame
	_press(t, edit.global_position + Vector2(CodePanel.NUMBERS + 200, CodePanel.TOP + CodePanel.LINE * 0.5))
	await t.process_frame
	t._expect(code.slot_text() == "" and edit.get_caret_line() == 0, "ends: a click on another line")
	_card("on_apple()")
	t._expect(code.text == "move()\nif on_apple():\n    \nif is_blocked():\n    \n", "ends: and the card goes there -> %s" % [code.text])
	# A caret that leaves and comes back does not bring the slot back.
	await _start(t)
	_card("if ...:")
	edit.deselect()
	edit.set_caret_column(0)
	await t.process_frame
	edit.select(0, 3, 0, 15)
	t._expect(code.slot_text() == "", "ends: gone for good")
	await _start(t)
	_card("if ...:")
	code.text = "if is_blocked():\n    "
	edit.select(0, 3, 0, 15)
	t._expect(code.slot_text() == "", "ends: another text")
	await _start(t)
	_card("if ...:")
	_screen.set_running(true, false)
	_screen.set_running(false, false)
	t._expect(code.slot_text() == "", "ends: a run")
	# A button that takes the focus does not end it.
	await _start(t)
	_card("if ...:")
	edit.release_focus()
	await t.process_frame
	t._expect(code.slot_text() == "is_blocked()", "ends: not with the focus")
	_card("on_apple()")
	t._expect(code.text == "if on_apple():\n    ", "ends: filled after it -> %s" % [code.text])
	# A line card never eats what is selected.
	await _start(t, "move()")
	edit.select(0, 0, 0, 6)
	_card("pick()")
	t._expect(code.text == "move()\npick()", "ends: a selection stays -> %s" % [code.text])


func test_card_lines(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	_open(4)
	code.text = Levels.ALL[_index(4)]["starter"]
	_card("pick()")
	t._expect(code.text == "repeat 7:\n    move()\n    pick()\n", "lines: the starter of 4 -> %s" % [code.text])
	code.text = Levels.ALL[_index(1)]["starter"]
	_card("move()")
	t._expect(code.text == "# 한 줄에 명령 하나씩 적어요.\nmove()\nmove()\n", "lines: the starter of 1 -> %s" % [code.text])
	for case: Array in [
		["repeat 7:\n    move()\n", 0, "repeat 7:\n    pick()\n    move()\n"],
		["repeat 7:  # 일곱 번: \n    move()", 0, "repeat 7:  # 일곱 번: \n    pick()\n    move()"],
		["repeat 7:   ", 0, "repeat 7:   \n    pick()"],
		["if on_apple():\n    \nmove()", 0, "if on_apple():\n    pick()\nmove()"],
		["if on_apple():\n\nmove()", 0, "if on_apple():\n    pick()\n\nmove()"],
		["repeat 2:\n    if on_apple():\n    ", 1, "repeat 2:\n    if on_apple():\n        pick()\n    "],
		["move()  # 먼저:", 0, "move()  # 먼저:\npick()"],
		["say(\"#\" + \":\")", 0, "say(\"#\" + \":\")\npick()"],
		["if a == \"#\":", 0, "if a == \"#\":\n    pick()"],
	]:
		code.text = case[0]
		code.edit.set_caret_line(case[1])
		code.edit.set_caret_column(2)
		_card("pick()")
		t._expect(code.text == case[2], "lines: %s -> %s" % [[case[0]], [code.text]])
	# Saved code as it comes back: CRLF, comments and blank lines at the end. The caret is after the last words.
	for case: Array in [
		["move()\r\nmove()\r\n", "move()\nmove()\npick()\n"],
		["repeat 2:\r\n    move()\r\n\r\n", "repeat 2:\n    move()\n    pick()\n\n"],
		["move()\n# 끝\n\n   \n", "move()\n# 끝\npick()\n\n   \n"],
		["# 적어요\n", "# 적어요\npick()\n"],
		["repeat 2:\n    \n\n", "repeat 2:\n    pick()\n\n"],
		["\n\n", "\n\npick()"],
	]:
		code.text = case[0]
		_card("pick()")
		t._expect(code.text == case[1], "lines: saved %s -> %s" % [[case[0]], [code.text]])
	await t.process_frame


## A place in the editor under its last line, as far down as it goes.
func _under() -> Vector2:
	var edit := _screen.code.edit
	return edit.global_position + Vector2(300, edit.size.y - 6)


## The help under a program that ends in a block: one line for every block around its end, from the inside to the
## outside, and the click and the arrow that go there.
func test_way_out(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	# The program; the block to leave, the row and the indentation of every line of help.
	for case: Array in [
		["repeat 3:\n    move()", ["반복", 2, ""]], ["for i in range(3):\n    move()", ["반복", 2, ""]], ["while not at_goal():\n    move()\n", ["반복", 2, ""]],
		["repeat 3:\n    if on_apple():\n        pick()", ["조건", 3, "    "], ["반복", 4, ""]], ["if on_apple():\n    pick()\nelse:\n    move()", ["조건", 4, ""]],
		["if a:\n    move()\nelif b:\n    # 여기\n    move()", ["조건", 5, ""]], ["def walk(n):\n    repeat n:\n        move()\n\n\n", ["반복", 3, "    "], ["함수", 4, ""]],
		["class A:\n    x = 1", ["묶음", 2, ""]], ["try:\n    move()\nexcept Blocked:\n    pass", ["묶음", 4, ""]], ["move()\nrepeat 3:", ["반복", 2, ""]],
		["repeat 3:\n    move()\n    ", ["반복", 3, ""]], ["repeat 3:\n    move()\n    # 끝", ["반복", 3, ""]],
		["while a:\n    for i in x:\n        if b:\n            pick()\n        else:\n            move()", ["조건", 6, "        "], ["반복", 7, "    "], ["반복", 8, ""]],
		["while a:\n\tif b:\n\t\tpick()", ["조건", 3, "\t"], ["반복", 4, ""]], ["repeat 3:\n    if a:", ["조건", 2, "    "], ["반복", 3, ""]],
		["while a:\n    if b:\n        pick()\n    move()", ["반복", 4, ""]], ["repeat 3:\n    x = [\n        1]", ["반복", 3, ""]],
	]:
		var program: String = case[0]
		var lines: Array = case.slice(1)
		await _start(t, program)
		await t.process_frame
		var words: Array = lines.map(func(one: Array) -> String: return "여기를 누르면 %s 밖에 써요" % one[0])
		t._expect(code.way_out_text() == "\n".join(words), "way: %s -> %s" % [[program], [code.way_out_text()]])
		for k in lines.size():
			var at: Rect2 = code.way_out_rect(k)
			var row: float = (at.get_center().y - edit.global_position.y - CodePanel.TOP) / CodePanel.LINE
			var indent: String = lines[k][2]
			var header := range(edit.get_line_count()).filter(func(i: int) -> bool: return CodePanel._indent_of(edit.get_line(i)) == indent)
			var before: Rect2i = edit.get_rect_at_line_column(header[0], indent.length())  # the letter in front of that place
			var goes_on: int = before.position.x if indent == "" else before.end.x
			t._expect(int(row) == lines[k][1] and absf(at.position.x - edit.global_position.x - goes_on) < 1.5,
					"way: %s in line %d where writing goes on -> %.1f %s" % [[program], lines[k][1], row, at])
		t._expect(code.text == program, "way: the help is not in the text")
		# A click on every line of the help, one far under it, and the arrow as often as there are blocks.
		for way: int in lines.size() + 2:
			await _start(t, program)
			var left := lines.size() - 1
			if way < lines.size():
				_press(t, code.way_out_rect(way).position + Vector2(4, 8))
				left = way
			elif way == lines.size():
				_press(t, _under())
			else:
				edit.set_caret_line(code._last_line())
				for k in lines.size():
					_key(t, KEY_DOWN)
					t._expect(edit.get_line(edit.get_caret_line()) == lines[k][2] and edit.get_caret_line() == lines[k][1], "way: %s, arrow %d leaves one block -> %s" % [[program], k + 1, [code.text]])
			await t.process_frame
			var indent: String = lines[left][2]
			var line := edit.get_caret_line()
			t._expect(edit.has_focus() and edit.get_line(line) == indent and edit.get_caret_column() == indent.length() and line == lines[left][1]
					and code.way_out_text() == "\n".join(words.slice(left + 1)),
					"way: %s, way %d: the caret is out of %d -> %d %s, still %s" % [[program], way, left + 1, line, [code.text], [code.way_out_text()]])
			_card("move()")
			t._expect(edit.get_line(edit.get_caret_line()) == indent + "move()" and code.text.begins_with(program.strip_edges(false)),
					"way: and the next card goes there -> %s" % [code.text])
	for text: String in ["", "move()", "move()\n", "repeat 3:\n    move()\nmove()", "x = [\n    1,\n    2]", "if a: move()", "repeat 3:\n    move()\n# 끝",
			"# 적어요:\n", "x = 'a:'"]:
		await _start(t, text)
		t._expect(code.way_out_text() == "", "way: none for %s -> %s" % [[text], code.way_out_text()])
		_press(t, _under())
		_key(t, KEY_DOWN)
		t._expect(code.text == text and not edit.has_undo(), "way: and nothing changes there -> %s" % [code.text])
	# Lines with text, also beside it, and the waiting line of a block, are as before.
	await _start(t, "repeat 3:\n    move()\n    ")
	for line in 3:
		_press(t, edit.global_position + Vector2(CodePanel.NUMBERS + 300, CodePanel.TOP + CodePanel.LINE * (line + 0.5)))
		t._expect(edit.get_caret_line() == line and edit.get_caret_column() == edit.get_line(line).length() and edit.get_line_count() == 3,
				"way: a click in line %d stays there -> %d" % [line + 1, edit.get_caret_line()])
	# Enter by hand.
	await _start(t, "repeat 3:\n    move()")
	_key(t, KEY_ENTER)
	t._expect(code.text == "repeat 3:\n    move()\n    ", "way: Enter stays in the block")
	_key(t, KEY_DOWN)
	t._expect(code.text == "repeat 3:\n    move()\n    \n" and edit.get_caret_line() == 3, "way: the arrow leaves it, the blank line stays -> %s" % [code.text])
	t._expect(CodePanel.HELP_SIZE >= 16 and Paper.contrast(CodePanel.COMMENT, Paper.CODE_BG) >= 4.5, "way: size and contrast")


func test_way_out_hidden(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	await _start(t)
	_card("repeat N:")
	t._expect(code.slot_text() == "3" and code.way_out_text() == "", "hidden: while a part waits")
	_press(t, _under())
	t._expect(code.text == "repeat 3:\n    " and edit.get_caret_line() == 1, "hidden: a click then goes to the body -> %s" % [code.text])
	_card("move()")
	t._expect(code.way_out_text() != "", "hidden: not after it")
	_screen.set_running(true, false)
	t._expect(code.way_out_text() == "", "hidden: in a run")
	_press(t, _under())
	_key(t, KEY_DOWN)
	t._expect(code.text == "repeat 3:\n    move()", "hidden: nothing is written in a run")
	_screen.set_running(false, false)
	_key(t, KEY_ENTER)
	await _type(t, "pi")
	t._expect(code.completing() and code.way_out_text() == "", "hidden: under the completion list")
	_key(t, KEY_DOWN)
	t._expect(code.text == "repeat 3:\n    move()\n    pi", "hidden: the arrow is for the list")
	edit.cancel_code_completion()
	# No room in what can be seen, and none scrolled away.
	var room := code.visible_lines()
	await _start(t, "repeat 3:\n" + "    move()\n".repeat(room - 2) + "    move()")
	t._expect(code.way_out_text() == "", "hidden: %d lines leave no room" % room)
	edit.set_caret_line(edit.get_line_count() - 1)
	_key(t, KEY_DOWN)
	await t.process_frame
	t._expect(edit.get_line_count() == room and not edit.has_undo(), "hidden: the arrow then only moves the caret -> %d" % edit.get_line_count())
	await _start(t, "repeat 3:\n" + "    move()\n".repeat(room - 3) + "    move()")
	t._expect(code.way_out_text() != "", "hidden: one line of room is enough")
	# Two blocks and room for one line: the inner one.
	var deep := "while a:\n    if b:\n" + "        pick()\n".repeat(room - 4) + "        pick()"
	await _start(t, deep)
	t._expect(code.way_out_text() == "여기를 누르면 조건 밖에 써요", "hidden: the lines that fit, from the inside -> %s" % [code.way_out_text()])
	_press(t, code.way_out_rect().get_center())
	t._expect(code.text == deep + "\n    ", "hidden: and it leads there -> %s" % [code.text.right(20)])


## Out of two blocks one after the other: what is there is used, and every step can be undone by itself.
func test_way_out_steps(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	var program := "while not at_goal():\n    if on_apple():\n        pick()"
	await _start(t, program)
	edit.set_caret_line(1)
	edit.set_caret_column(6)
	_press(t, code.way_out_rect(0).get_center())
	t._expect(code.text == program + "\n    " and edit.get_caret_line() == 3 and edit.get_caret_column() == 4, "steps: out of the if -> %s" % [code.text])
	var help: Rect2 = code.way_out_rect(0)
	t._expect(code.way_out_text() == "여기를 누르면 반복 밖에 써요" and int((help.get_center().y - edit.global_position.y - CodePanel.TOP) / CodePanel.LINE) == 4,
			"steps: the way out of the while stands below the caret -> %s %s" % [code.way_out_text(), help])
	_press(t, help.get_center())
	t._expect(code.text == program + "\n    \n" and edit.get_caret_line() == 4 and code.way_out_text() == "", "steps: out of the while -> %s" % [code.text])
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.text == program + "\n    " and edit.get_caret_line() == 3 and edit.get_caret_column() == 4, "steps: undo, back in the while -> %s" % [code.text])
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.text == program and edit.get_caret_line() == 1 and edit.get_caret_column() == 6, "steps: undo, back where the caret was -> %d:%d" % [edit.get_caret_line(), edit.get_caret_column()])
	_key(t, KEY_Y, 0, false, true)
	_key(t, KEY_Y, 0, false, true)
	await t.process_frame
	t._expect(code.text == program + "\n    \n", "steps: redo brings both -> %s" % [code.text])
	# Empty lines that are there already.
	await _start(t, program + "\n\n\n")
	_press(t, code.way_out_rect(0).get_center())
	t._expect(code.text == program + "\n    \n\n" and edit.get_caret_line() == 3 and edit.get_caret_column() == 4, "steps: an empty line gets the indentation -> %s" % [code.text])
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.text == program + "\n\n\n", "steps: which is one step of undo -> %s" % [code.text])
	_press(t, code.way_out_rect(1).get_center())
	t._expect(code.text == program + "\n\n\n" and edit.get_caret_line() == 4 and edit.get_caret_column() == 0, "steps: the outer one is there already -> %d" % edit.get_caret_line())
	await _start(t, program + "\n    ")
	_press(t, code.way_out_rect(0).get_center())
	t._expect(code.text == program + "\n    " and edit.get_caret_line() == 3 and edit.get_caret_column() == 4 and not edit.has_undo(), "steps: so is this one -> %s" % [code.text])
	# The help stays while the button is down, also where the editor puts the caret meanwhile.
	await _start(t, program + "\n    ")
	var shown := code.way_out_text()
	_left(t, _under(), true)
	t._expect(code.way_out_text() == shown, "steps: the help does not change under the finger -> %s" % [code.way_out_text()])
	_left(t, _under(), false)
	await _start(t, program)
	_press(t, code.way_out_rect(1).get_center())
	t._expect(code.text == program + "\n\n" and edit.get_caret_line() == 4, "steps: straight to the outer one, in the row of its help -> %s" % [code.text])
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.text == program, "steps: in one step of undo -> %s" % [code.text])
	# The arrow does what the click on the first line does, also with empty lines below.
	var three := "while a:\n    for i in x:\n        if b:\n            pick()"
	for case: Array in [[program + "\n", 2, program + "\n    ", 3, 4], [program + "\n    \n", 2, program + "\n    \n", 3, 4], [program + "\n    \n", 3, program + "\n    \n", 4, 0],
			[program + "\n        \n", 2, program + "\n        \n    ", 4, 4], [three + "\n        \n\n", 4, three + "\n        \n    \n", 5, 4],
			[program + "\n\n", 3, program + "\n\n", 4, 0], [program + "\n", 1, program + "\n", 2, 6]]:
		for way: String in ["down", "click"]:
			await _start(t, case[0])
			edit.set_caret_line(case[1])
			edit.set_caret_column(99 if case[1] != 1 else 6)
			var offered := code.way_out_lines()
			if way == "click":
				if offered.is_empty() or case[1] == 1:
					continue
				_press(t, offered[0]["rect"].get_center())
			else:
				_key(t, KEY_DOWN)
			t._expect(code.text == case[2] and edit.get_caret_line() == case[3] and edit.get_caret_column() == case[4],
					"steps: %s in line %d, %s -> %s %d:%d" % [[case[0]], case[1] + 1, way, [code.text], edit.get_caret_line(), edit.get_caret_column()])
	# Both ways out taken once: the first line of the help stands where its click leads, and a double-click is one click.
	await _start(t, program + "\n    \n")
	var first: Rect2 = code.way_out_rect(0)
	t._expect(int((first.get_center().y - edit.global_position.y - CodePanel.TOP) / CodePanel.LINE) == 3, "steps: the help stands on the line that is there -> %s" % first)
	for down: bool in [true, false]:
		_left(t, first.get_center(), down)
	for down: bool in [true, false]:
		_left(t, first.get_center(), down, down)
	t._expect(code.text == program + "\n    \n" and edit.get_caret_line() == 3 and edit.get_caret_column() == 4 and not edit.has_selection(),
			"steps: a double-click stays there -> %s %d:%d %s" % [[code.text], edit.get_caret_line(), edit.get_caret_column(), [edit.get_selected_text()]])
	await _start(t, program)
	first = code.way_out_rect(0)
	for down: bool in [true, false]:
		_left(t, first.get_center(), down)
	for down: bool in [true, false]:
		_left(t, first.get_center(), down, down)
	_card("move()")
	t._expect(code.text == program + "\n    move()", "steps: also where the line is new -> %s" % [code.text])
	# Level 8 with cards and clicks.
	await _start(t)
	for label: String in ["while ...:", "if ...:", "on_apple()", "pick()"]:  # "while ...:" brings its condition
		_card(label)
	_press(t, code.way_out_rect(0).get_center())
	for label: String in ["if ...:", "is_blocked()", "turn_left()", "else:", "move()"]:
		_card(label)
	t._expect(code.text == Levels.ALL[7]["solution"].strip_edges(), "steps: level 8 -> %s" % [code.text])


func test_way_out_undo(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	var before := "repeat 3:\n    move()\n    pick()"
	for way: String in ["under", "down"]:
		await _start(t)
		for label: String in ["repeat N:", "move()", "pick()"]:
			_card(label)
		await t.process_frame
		if way == "under":
			edit.set_caret_line(1)
			edit.set_caret_column(6)
			_press(t, _under())
			_press(t, _under())
		else:
			_key(t, KEY_DOWN)
		var caret := Vector2i(6, 1) if way == "under" else Vector2i(10, 2)
		t._expect(code.text == before + "\n", "way undo: %s, one line, also pressed twice -> %s" % [way, [code.text]])
		_card("move()")
		t._expect(code.text == before + "\nmove()", "way undo: a card outside")
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.text == before + "\n" and edit.get_caret_line() == 3, "way undo: the card goes first -> %s" % [code.text])
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.text == before and Vector2i(edit.get_caret_column(), edit.get_caret_line()) == caret,
				"way undo: then the line, with the caret -> %s %d:%d" % [[code.text], edit.get_caret_line(), edit.get_caret_column()])
		t._expect(code.way_out_text() != "", "way undo: the help is back")
		_key(t, KEY_Y, 0, false, true)
		_key(t, KEY_Y, 0, false, true)
		await t.process_frame
		t._expect(code.text == before + "\nmove()", "way undo: redo brings both back -> %s" % [code.text])


## Only a finished plain click leads out: the press alone and a drag are for selecting, as in any editor.
func test_way_out_drag(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	_into_view(t)
	var top := edit.global_position + edit.get_theme_stylebox("normal").get_offset() + Vector2(edit.get_total_gutter_width() + 1, CodePanel.LINE * 0.5)
	for text: String in ["move()\nmove()", "repeat 4:\n    move()", "repeat 4:\n    move()\n", "repeat 4:\n    move()\n    "]:
		await _start(t, text)
		edit.set_caret_line(1)
		edit.set_caret_column(edit.get_line(1).length())
		_card("pick()")
		var with_card := code.text
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.text == text and edit.has_redo(), "drag: %s with something to redo -> %s" % [[text], [code.text]])
		_drag(t, _under(), top, true)
		t._expect(code.text == text and edit.has_redo(), "drag: %s, nothing is written while it is held" % [[text]])
		_left(t, top, false)
		await t.process_frame
		t._expect(edit.get_selected_text() == text and code.text == text, "drag: %s is selected -> %s" % [[text], [edit.get_selected_text(), code.text]])
		_key(t, KEY_Y, 0, false, true)
		await t.process_frame
		t._expect(code.text == with_card, "drag: %s, redo still works -> %s" % [[text], [code.text]])
	var program := "repeat 4:\n    move()"
	# Out of the text and back to where it began, and a hand that trembles.
	await _start(t, program)
	_drag(t, _under(), top, true)
	_drag_on(t, top, _under())
	t._expect(code.text == program, "drag: there and back is no click -> %s" % [code.text])
	await _start(t, program)
	_drag(t, _under(), _under() - Vector2(3, 2), false, 2)
	t._expect(code.text == program + "\n" and edit.get_caret_line() == 2, "drag: two points are a click -> %s" % [code.text])
	# The press alone, a release of another place, keys that change what a click means.
	await _start(t, program)
	_left(t, _under(), true)
	t._expect(code.text == program and not edit.has_undo(), "press: writes nothing")
	_left(t, _under(), false)
	t._expect(code.text == program + "\n" and edit.get_caret_line() == 2, "press: letting go leads out -> %s" % [code.text])
	for mask: Array in [[true, false, false], [false, true, false], [false, false, true]]:
		await _start(t, program)
		_left(t, _under(), true, false, mask[0], mask[1], mask[2])
		_left(t, _under(), false, false, mask[0], mask[1], mask[2])
		t._expect(code.text == program and not edit.has_undo(), "press: with Shift, Ctrl, Alt %s nothing is written" % [mask])
		edit.remove_secondary_carets()
	await _start(t, program)
	_left(t, _under(), true)
	_key(t, KEY_NONE, "x".unicode_at(0))
	_left(t, _under(), false)
	t._expect(code.text == program + "x", "press: nor after a letter in between -> %s" % [code.text])
	await _start(t, program)
	_left(t, _under(), true)
	_screen.set_running(true, false)
	_left(t, _under(), false)
	_screen.set_running(false, false)
	t._expect(code.text == program, "press: nor in a run that has begun in between")
	# Everything selected before: the click ends that.
	await _start(t, program)
	edit.select_all()
	_press(t, _under())
	await t.process_frame
	t._expect(code.text == program + "\n" and not edit.has_selection() and edit.get_caret_line() == 2, "press: over a selection -> %s" % [code.text])
	# Two and three quick presses are for selecting.
	await _start(t, program)
	_left(t, _under(), true, true)
	_left(t, _under(), false)
	t._expect(code.text == program, "press: nor by the second press of a double-click")
	_left(t, _under(), true)
	_left(t, _under(), false)
	t._expect(code.text == program, "press: nor by the third -> %s" % [code.text])
	await _out_of_view(t)


## Moves on from a drag that is still held, and lets go.
func _drag_on(t: SceneTree, from: Vector2, to: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = to
	motion.global_position = to
	motion.relative = to - from
	_screen.get_viewport().push_input(motion, true)
	_left(t, to, false)


## A held arrow only moves the caret; a new press on the last line leads out.
func test_way_out_held(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	for text: String in ["repeat 4:\n    move()", "repeat 4:\n    move()\n    ", "repeat 4:\n" + "    move()\n".repeat(13) + "    move()"]:
		await _start(t, text)
		_card("pick()")
		var with_card := code.text
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		edit.set_caret_line(0)
		edit.set_caret_column(0)
		_hold(t, KEY_DOWN, 30)
		var last := edit.get_line_count() - 1
		t._expect(code.text == text and edit.has_redo() and edit.get_caret_line() == last, "held: %s, the arrow stops in the last line -> %d" % [[text.left(30)], edit.get_caret_line()])
		_key(t, KEY_Y, 0, false, true)
		await t.process_frame
		t._expect(code.text == with_card, "held: redo still works")
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		edit.set_caret_line(last)
		_hold(t, KEY_DOWN, 5)
		var made := 1 if last < code.visible_lines() - 1 else 0  # without room for the help the arrow makes none
		t._expect(code.text == text + "\n".repeat(made) and edit.get_caret_line() == last + made, "held: a new press makes %d line, its repeats none -> %s" % [made, code.text.right(20)])
		if made == 0:
			continue
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.text == text, "held: one step of undo")


## A press of a key and its repeats, until it is let go.
func _hold(t: SceneTree, keycode: Key, repeats: int) -> void:
	for i in repeats + 2:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = i <= repeats
		event.echo = i > 0 and i <= repeats
		_screen.get_viewport().push_input(event, true)


## A card with a number to choose says so on the last line of the editor.
func test_number_note(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	var words := "몇 번 할지 숫자를 적어요."
	for label: String in ["repeat N:", "for i in range(3):"]:
		await _start(t)
		_screen.log_line("앞의 말", "info")
		var history := _screen.values.history_text()
		_card(label)
		await t.process_frame
		await t.process_frame
		t._expect(code.log_text() == words and _screen.values.history_text() == history, "note: %s asks for a number, not in the log -> %s" % [label, code.log_text()])
		await _type(t, "8")
		t._expect(code.log_text() == "앞의 말", "note: gone with the first digit -> %s" % code.log_text())
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.slot_text() == "3" and code.log_text() == words, "note: undo selects the number again, and asks again -> %s" % code.log_text())
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.text == "" and code.log_text() == "앞의 말", "note: gone with the card -> %s" % code.log_text())
		_key(t, KEY_Y, 0, false, true)
		await t.process_frame
		t._expect(code.slot_text() == "3" and code.log_text() == words, "note: redo brings card and note -> %s" % code.log_text())
		_key(t, KEY_Y, 0, false, true)
		await t.process_frame
		t._expect(code.slot_text() == "" and code.log_text() == "앞의 말", "note: gone with the digit again -> %s" % code.log_text())
		_screen.log_line("새 말", "info")
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		await t.process_frame
		t._expect(code.slot_text() == "3" and code.log_text() == "새 말", "note: not over a newer message -> %s" % code.log_text())
		# It stands as long as the number is the selected part, whatever ends that.
		for way: String in ["Enter", "Tab", "right", "left", "down", "end", "under", "body", "all", "run", "button", "message"]:
			await _start(t)
			_screen.log_line("앞의 말", "info")
			_card(label)
			await t.process_frame
			await t.process_frame
			var now := "앞의 말"
			match way:
				"Enter": _key(t, KEY_ENTER)
				"Tab": _key(t, KEY_TAB)
				"right": _key(t, KEY_RIGHT)
				"left": _key(t, KEY_LEFT)
				"down": _key(t, KEY_DOWN)
				"end": _key(t, KEY_END)
				"under": _press(t, _under())
				"body": _press(t, edit.global_position + Vector2(CodePanel.NUMBERS + 200, CodePanel.TOP + CodePanel.LINE * 1.5))
				"all": edit.select_all()
				"run": code.leave_slot()
				"button":  # the focus alone does not end it
					_screen._hint.grab_focus()
					now = words
				"message":
					_screen.log_line("새 말", "info")
					_key(t, KEY_ENTER)
					now = "새 말"
			await t.process_frame
			t._expect((code.slot_text() != "") == (way == "button") and code.log_text() == now, "note: %s, then %s -> %s" % [label, way, code.log_text()])
	for label: String in ["if ...:", "for x in 목록:", "move()"]:
		await _start(t)
		_screen.log_line("앞의 말", "info")
		_card(label)
		await t.process_frame
		t._expect(code.log_text() == "앞의 말", "note: none for %s" % label)
	await _start(t)
	_card("repeat N:")
	_screen.log_line("실행!", "info")
	await t.process_frame
	t._expect(code.log_text() == "실행!", "note: a message of the game takes its place")
	# The same program from two presses of the card: the newer one counts.
	await _start(t)
	_card("repeat N:")
	await _type(t, "4")
	_screen.log_line("1번째 줄: 멈췄어요.", "error")
	for i in 2:
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
	t._expect(code.text == "", "note: empty again -> %s" % [code.text])
	_card("repeat N:")
	await _type(t, "5")
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	t._expect(code.slot_text() == "3" and code.log_text() == words, "note: the second card asks again after undo -> %s" % code.log_text())
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	_key(t, KEY_Y, 0, false, true)
	await t.process_frame
	t._expect(code.slot_text() == "3" and code.log_text() == words, "note: and after redo -> %s" % code.log_text())
	_screen.log_line("새 말", "error")
	_key(t, KEY_Z, 0, false, true)
	await t.process_frame
	_key(t, KEY_Y, 0, false, true)
	await t.process_frame
	t._expect(code.slot_text() == "3" and code.log_text() == "새 말", "note: but not over a newer message -> %s" % code.log_text())
	_card("repeat N:")
	_open(6)
	code.text = ""
	await t.process_frame
	t._expect(code.log_text() == "", "note: gone with the level")


## A value or a condition where the line is complete already.
func test_value_cards(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	var refused := "값은 = 뒤나 괄호 안에 넣어요."
	for case: Array in [
		["move()", "on_apple()", "move()\nif on_apple():\n    "], ["move() ", "at_goal()", "move() \nif at_goal():\n    "],
		["repeat 3:\n    move()", "on_apple()", "repeat 3:\n    move()\n    if on_apple():\n        "],
		["n = 1", "is_blocked()", "n = 1\nif is_blocked():\n    "], ["x = [1]", "on_apple()", "x = [1]\nif on_apple():\n    "],
		["for r in robots():\n    r.move()", "r.on_apple()", "for r in robots():\n    r.move()\n    if r.on_apple():\n        "],
	]:
		await _start(t, case[0])
		_card(case[1])
		t._expect(code.text == case[2] and edit.get_caret_line() == edit.get_line_count() - 1 and edit.get_caret_column() == edit.get_line(edit.get_caret_line()).length(),
				"value: %s + %s -> %s" % [[case[0]], case[1], [code.text]])
		_card("pick()")
		t._expect(code.text == case[2] + "pick()", "value: the next card goes below it")
		_key(t, KEY_Z, 0, false, true)
		_key(t, KEY_Z, 0, false, true)
		await t.process_frame
		t._expect(code.text == case[0], "value: undo in two steps -> %s" % [code.text])
	for case: Array in [["move()", "n"], ["n = 1", "n"], ["x = 'a'", "len()"], ["move() ", "get_x()"], ["x = n", "\"F\""], ["x = True", "n"], ["x = s[i]", "math.sqrt()"]]:
		await _start(t, case[0])
		_screen.log_line("앞의 말", "info")
		var history := _screen.values.history_text()
		_card(case[1])
		await t.process_frame
		t._expect(code.text == case[0] and not edit.has_undo() and code.log_text() == refused and _screen.values.history_text() == history,
				"value: %s + %s is refused -> %s, %s" % [[case[0]], case[1], [code.text], code.log_text()])
		_card("move()")
		await t.process_frame
		t._expect(code.log_text() == "앞의 말", "value: the words go with the next change")
	await _start(t, "move()")
	_card("not")
	t._expect(code.text == "move()" and code.log_text() == "not은 조건 앞에 넣어요.", "value: not -> %s %s" % [[code.text], code.log_text()])
	# As before.
	for case: Array in [
		["if ", "on_apple()", "if on_apple()"], ["if not ", "on_apple()", "if not on_apple()"], ["if at_goal() and ", "on_apple()", "if at_goal() and on_apple()"],
		["n = ", "n", "n = n"], ["print(", "n", "print(n"], ["print(1, ", "n", "print(1, n"], ["x = 7 // ", "n", "x = 7 // n"], ["n +", "n", "n +n"],
		["", "on_apple()", "on_apple()"], ["x = n", "//", "x = n // "], ["x = s", ".append()", "x = s.append()"], ["return ", "n", "return n"],
		["x = \"a", "n", "x = \"an"], ["# 말", "n", "# 말n"], ["while", "n", "whilen"], ["if x is", "n", "if x isn"], ["n = 1 if ", "on_apple()", "n = 1 if on_apple()"],
		["for i in ", "route()", "for i in route()"],
	]:
		await _start(t, case[0])
		_card(case[1])
		t._expect(code.text == case[2], "value: %s + %s as before -> %s" % [[case[0]], case[1], [code.text]])
	# What is selected gives way, as before.
	await _start(t, "x = n")
	edit.select(0, 4, 0, 5)
	_card("get_x()")
	t._expect(code.text == "x = get_x()", "value: over a selection -> %s" % [code.text])


func test_flash(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	await _start(t, "move()")
	t._expect(code.flashed_line() == -1, "flash: none for a text of the game")
	_card("if ...:")
	t._expect(code.flashed_line() == 1, "flash: the first line of the card -> %d" % code.flashed_line())
	_card("on_apple()")
	t._expect(code.flashed_line() == 1, "flash: the line of the filled part")
	await t.create_timer(1.0).timeout
	t._expect(code.flashed_line() == -1, "flash: gone after a second")
	await _start(t, "move()")
	_card("pick()")
	code.edit.set_caret_line(1)
	code.edit.set_caret_column(6)
	await _type(t, "a")
	t._expect(code.flashed_line() == 1, "flash: stays while its line is typed on")
	code.edit.set_caret_line(0)
	code.edit.set_caret_column(0)
	_key(t, KEY_ENTER)
	t._expect(code.flashed_line() == -1, "flash: not on the wrong line after a line above -> %d" % code.flashed_line())
	_card("pick()")
	code.text = "move()"
	t._expect(code.flashed_line() == -1, "flash: not in another text")


## A card that continues a value goes behind it instead of over it, and "not" only turns a condition around.
func test_slot_continues(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	var continuing: Array = []
	for groups: Dictionary in [CommandCards.PALETTE, CommandCards.PALETTE_MORE]:
		for cards: Array in groups.values():
			for card: Array in cards:
				if card[4] and CodePanel._continues(card[1]) and not card[0] in continuing:
					continuing.append(card[0])
	continuing.sort()
	var expected: Array = ["//", "%", ".append()", "is not None", ".get(키, 0)", ".items()", "[::-1]", ".lower()", ".add()", "not in",
			"% 26", ".isdigit()", "... if 조건]", ".most_common(1)", ".appendleft()", ".popleft()"]
	expected.sort()
	t._expect(continuing == expected, "continues: the cards %s" % [continuing])
	# Over a waiting part.
	await _cards_give(t, "", ["if ...:", "is not None"], "if is_blocked() is not None:\n    ")
	t._expect(code.slot_text() == "" and edit.get_caret_line() == 1 and edit.get_caret_column() == 4, "continues: then the body")
	await _cards_give(t, "", ["repeat N:", "//"], "repeat 3 // :\n    ")
	t._expect(code.slot_text() == "" and edit.get_caret_line() == 0 and edit.get_caret_column() == 12,
			"continues: a blank at the end waits for a value -> %d" % edit.get_caret_column())
	# Right after a card filled the part.
	await _cards_give(t, "", ["if ...:", "item_here()", "is not None", "pick()"], "if item_here() is not None:\n    pick()")
	await _cards_give(t, "", ["if ...:", "n", "%"], "if n % :\n    ")
	t._expect(edit.get_caret_line() == 0 and edit.get_caret_column() == 7, "continues: behind the %% -> %d" % edit.get_caret_column())
	await _cards_give(t, "", ["if ...:", "n", "%", "pick()"], "if n % :\n    pick()")
	await _cards_give(t, "", ["if ...:", "n", "%", "n"], "if n % n:\n    ")
	await _cards_give(t, "", ["for x in 목록:", "{}", ".items()", "[::-1]", "move()"], "for step in {}.items()[::-1]:\n    move()")
	await _cards_give(t, "", ["if ...:", "is not None", ".lower()"], "if is_blocked() is not None.lower():\n    ")
	await _cards_give(t, "", ["if ...:", "not", "on_apple()", "is not None"], "if not on_apple() is not None:\n    ")
	await _cards_give(t, "move()\nmove()", ["if ...:", "n", ".lower()"], "move()\nmove()\nif n.lower():\n    ")
	# One press is still one step of undo.
	await _cards_give(t, "", ["if ...:", "n", "%"], "if n % :\n    ")
	edit.undo()
	t._expect(code.text == "if n:\n    ", "continues: undo -> %s" % [code.text])
	# Anything in between, and the card goes to the caret.
	await _cards_give(t, "", ["if ...:", "item_here()", "pick()", "is not None"], "if item_here():\n    pick() is not None")
	await _start(t)
	_card("if ...:")
	_card("n")
	await _type(t, "a")
	_key(t, KEY_BACKSPACE)
	await t.process_frame
	_card("is not None")
	t._expect(code.text == "if n:\n     is not None", "continues: not after typing -> %s" % [code.text])
	await _start(t)
	_card("if ...:")
	_card("n")
	edit.undo()
	edit.redo()
	_card("is not None")
	t._expect(not code.text.begins_with("if n is not None"), "continues: not after undo -> %s" % [code.text])
	await _start(t)
	_card("if ...:")
	_card("n")
	await t.process_frame
	edit.set_caret_column(0)
	await t.process_frame
	edit.set_caret_column(4)
	_card("is not None")
	t._expect(code.text == "if n:\n     is not None", "continues: not after the caret moved -> %s" % [code.text])
	await _start(t)
	_card("if ...:")
	_card("n")
	_screen.set_running(true, false)
	_screen.set_running(false, false)
	_card("is not None")
	t._expect(code.text == "if n:\n     is not None", "continues: not after a run -> %s" % [code.text])
	# "not" over a number or a list does nothing, and the part keeps waiting.
	for case: Array in [["repeat N:", "3"], ["for i in range(3):", "3"], ["for x in 목록:", "route()"], ["for tx, ty in 목록:", "treasure_map()"]]:
		await _start(t)
		_card(case[0])
		var before := code.text
		_card("not")
		t._expect(code.text == before and code.slot_text() == case[1], "not: nothing over %s -> %s" % [case[0], [code.text]])
	for label: String in ["if ...:", "elif ...:", "while ...:"]:
		await _start(t)
		_card(label)
		_card("not")
		t._expect(code.text.contains(" not "), "not: turns around %s -> %s" % [label, [code.text]])


## Enter in front of the ":" that opens a block goes into the block; the header is not split.
func test_enter_before_colon(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	await _start(t)
	_card("repeat N:")
	await _type(t, "7")
	_key(t, KEY_ENTER)
	await t.process_frame
	await _type(t, "move()")
	t._expect(code.text == "repeat 7:\n    move()", "colon: a typed number, Enter -> %s" % [code.text])
	await _start(t)
	for label: String in ["if ...:", "n", "%"]:
		_card(label)
		await t.process_frame
	await _type(t, "2")
	_key(t, KEY_KP_ENTER)
	await t.process_frame
	t._expect(code.text == "if n % 2:\n    " and edit.get_caret_line() == 1 and edit.get_caret_column() == 4,
			"colon: behind a typed value -> %s" % [code.text])
	_open(4)
	await _start(t, Levels.ALL[_index(4)]["starter"])
	edit.set_caret_line(0)
	edit.set_caret_column(8)
	_key(t, KEY_ENTER)
	await t.process_frame
	t._expect(code.text == "repeat 7:\n    \n    move()\n" and edit.get_caret_line() == 1 and edit.get_caret_column() == 4,
			"colon: a new line above the body -> %s" % [code.text])
	edit.undo()
	t._expect(code.text == "repeat 7:\n    move()\n", "colon: one step of undo -> %s" % [code.text])
	# [text, caret line, caret column, text after, caret line after, caret column after]
	for case: Array in [
		["repeat 7:", 0, 8, "repeat 7:\n    ", 1, 4],
		["repeat 7  :  # 일곱 번: ", 0, 8, "repeat 7  :  # 일곱 번: \n    ", 1, 4],
		["repeat 7:\n    \nmove()", 0, 8, "repeat 7:\n    \nmove()", 1, 4],
		["if a:\n    repeat 2:", 1, 12, "if a:\n    repeat 2:\n        ", 2, 8],
		# The editor's own Enter.
		["if on_apple():", 0, 5, "if on\n_apple():", 1, 0],
		["if a:  # b:", 0, 10, "if a:  # b\n:", 1, 0],
		["say(\":\")", 0, 5, "say(\"\n:\")", 1, 0],
		["x = a[1:]", 0, 7, "x = a[1\n:]", 1, 0],
	]:
		await _start(t, case[0])
		edit.set_caret_line(case[1])
		edit.set_caret_column(case[2])
		_key(t, KEY_ENTER)
		await t.process_frame
		var got := [code.text, edit.get_caret_line(), edit.get_caret_column()]
		if case[3].contains("\n:"):  # the editor may indent what it splits off
			got = [code.text.replace("\n    ", "\n"), got[1], 0]
		t._expect(got == [case[3], case[4], case[5]], "colon: %s at %d -> %s" % [[case[0]], case[2], got])
	# With a selection, Enter writes over it as always.
	await _start(t, "repeat 7:")
	edit.select(0, 7, 0, 8)
	_key(t, KEY_ENTER)
	await t.process_frame
	t._expect(code.text.begins_with("repeat \n"), "colon: a selection -> %s" % [code.text])


## Undo and redo that bring back a state in which a card left a part waiting bring the waiting back. Any other
## selection that comes with them goes, so that nothing is written over.
func test_undo_selection(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	# [name, cards or typed text, undos, redos, the part]
	var ways: Array = [
		["a filled part", ["if ...:", "on_apple()"], 1, 0, "is_blocked()"],
		["a line card over a part", ["if ...:", "pick()"], 1, 0, "is_blocked()"],
		["two undos", ["if ...:", "on_apple()", "pick()"], 2, 0, "is_blocked()"],
		["a block again", ["if ...:"], 1, 1, "is_blocked()"],
		["all undone and one redone", ["if ...:", "on_apple()"], 2, 1, "is_blocked()"],
		["not", ["if ...:", "not"], 1, 0, "is_blocked()"],
		["a typed number", ["repeat N:", "7"], 1, 0, "3"],
	]
	for way: Array in ways:
		for keys: bool in [false, true]:
			for action: String in ["Enter", "Tab", "letter", "inline", "line"]:
				await _start(t)
				for step: String in way[1]:
					if step == "7":
						await _type(t, step)
					else:
						_card(step)
						await t.process_frame
				for i in way[2] + way[3]:
					var redo: bool = i >= way[2]
					if keys:
						_key(t, KEY_Z, 0, redo, true)
					elif redo:
						edit.redo()
					else:
						edit.undo()
				# No frame in between: a key may come at once.
				var before := code.text
				var part: String = way[4]
				var header := "repeat 3:" if part == "3" else "if is_blocked():"
				var waited := code.slot_text()
				match action:
					"Enter": _key(t, KEY_ENTER)
					"Tab": _key(t, KEY_TAB)
					"letter": _key(t, KEY_NONE, "x".unicode_at(0))
					"inline": _card("at_goal()")
					"line": _card("pick()")
				await t.process_frame
				var expected := before
				match action:
					"letter": expected = before.replace(part, "x")
					"inline": expected = before.replace(part, "at_goal()")
					"line": expected = before + "pick()"
				t._expect(before == header + "\n    " and waited == part and code.text == expected,
						"undo: %s (%s), then %s -> %s" % [way[0], "keys" if keys else "call", action, [code.text]])
	await _cards_give(t, "", ["if ...:", "on_apple()"], "if on_apple():\n    ")
	edit.undo()
	await t.process_frame
	t._expect(code.slot_text() == "is_blocked()", "undo: the part waits again")
	_card("at_goal()")
	t._expect(code.text == "if at_goal():\n    " and code.slot_text() == "" and edit.get_caret_line() == 1,
			"undo: and the next card replaces it -> %s" % [code.text])
	# A run in between does not matter.
	await _cards_give(t, "", ["if ...:", "on_apple()"], "if on_apple():\n    ")
	code.leave_slot()
	_screen.set_running(true, false)
	_screen.set_running(false, false)
	edit.undo()
	t._expect(code.slot_text() == "is_blocked()", "undo: after a run")
	# What the player selects afterwards stays theirs.
	edit.select(0, 0, 0, 2)
	await t.process_frame
	_key(t, KEY_SHIFT)
	t._expect(edit.has_selection() and code.slot_text() == "", "undo: a later selection stays")
	# The player's own selection comes back with no card behind it: gone.
	await _start(t, "move()")
	edit.select(0, 0, 0, 4)
	await _type(t, "a")
	edit.undo()
	await t.process_frame
	t._expect(code.text == "move()" and not edit.has_selection() and code.slot_text() == "", "undo: no other selection")
	# The same words, but the code around them is another.
	await _start(t)
	_card("if ...:")
	_card("pick()")
	edit.select(0, 3, 0, 15)
	await _type(t, "b")
	edit.undo()
	t._expect(code.slot_text() == "" and not edit.has_selection() and code.text == "if is_blocked():\n    pick()",
			"undo: not in another code -> %s" % code.text)
	# Another level in between: what cards left before is forgotten.
	await _start(t)
	_card("if ...:")
	_card("on_apple()")
	code.text = "if is_blocked():\n    "
	edit.undo()
	t._expect(code.text == "if is_blocked():\n    " and code.slot_text() == "", "undo: nothing to undo in a new text")
	edit.select(0, 3, 0, 15)
	await _type(t, "a")
	edit.undo()
	t._expect(code.slot_text() == "" and not edit.has_selection(), "undo: the cards of before are forgotten")


## else and elif go to the if they belong to.
func test_else_cards(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	await _cards_give(t, "", ["if ...:", "on_apple()", "pick()", "else:", "move()"], "if on_apple():\n    pick()\nelse:\n    move()")
	await _cards_give(t, "", ["repeat N:", "if ...:", "on_apple()", "pick()", "else:", "move()"],
			"repeat 3:\n    if on_apple():\n        pick()\n    else:\n        move()")
	await _cards_give(t, "", ["if ...:", "on_apple()", "if ...:", "at_goal()", "pick()", "else:", "move()"],
			"if on_apple():\n    if at_goal():\n        pick()\n    else:\n        move()")
	_card("else:")
	_card("turn_left()")
	t._expect(code.text == "if on_apple():\n    if at_goal():\n        pick()\n    else:\n        move()\nelse:\n    turn_left()",
			"else: the outer if -> %s" % [code.text])
	await _cards_give(t, "", ["if ...:", "on_apple()", "pick()", "elif ...:"], "if on_apple():\n    pick()\nelif is_blocked():\n    ")
	t._expect(code.slot_text() == "is_blocked()", "else: elif has its part -> %s" % code.slot_text())
	for label: String in ["at_goal()", "move()", "else:", "turn_left()"]:
		_card(label)
	t._expect(code.text == "if on_apple():\n    pick()\nelif at_goal():\n    move()\nelse:\n    turn_left()",
			"else: after elif -> %s" % [code.text])
	# An empty line in the body does not stay between.
	await _cards_give(t, "", ["if ...:", "on_apple()", "pick()"], "if on_apple():\n    pick()")
	_key(t, KEY_ENTER)
	await t.process_frame
	_card("else:")
	t._expect(code.text == "if on_apple():\n    pick()\nelse:\n    ", "else: after Enter -> %s" % [code.text])
	code.edit.undo()
	t._expect(code.text == "if on_apple():\n    pick()\n    ", "else: one step of undo -> %s" % [code.text])
	# [text, caret line, card, text after]
	for case: Array in [
		["if on_apple():\n    pick()\n", 2, "else:", "if on_apple():\n    pick()\nelse:\n    "],
		["repeat 2:\n    if on_apple():\n        pick()\n    ", 3, "else:",
				"repeat 2:\n    if on_apple():\n        pick()\n    else:\n        "],
		["if on_apple():\n    pick()\n    move()", 1, "else:", "if on_apple():\n    pick()\n    move()\nelse:\n    "],
		["if on_apple():\n    pick()\n    \n    move()", 2, "else:", "if on_apple():\n    pick()\n    move()\nelse:\n    "],
		["if on_apple():\n    pick()\nmove()", 0, "else:", "if on_apple():\n    pick()\nelse:\n    \nmove()"],
		["if on_apple():\n    pick()\nelif at_goal():\n    move()", 1, "else:",
				"if on_apple():\n    pick()\nelif at_goal():\n    move()\nelse:\n    "],
		["if on_apple():\n    pick()\nelse:\n    move()", 1, "elif ...:",
				"if on_apple():\n    pick()\nelif is_blocked():\n    \nelse:\n    move()"],
		# The only line of the body stays.
		["if on_apple():\n    ", 1, "else:", "if on_apple():\n    \nelse:\n    "],
		# No if to belong to: as any other card.
		["move()", 0, "else:", "move()\nelse:\n    "],
		["repeat 2:\n    if on_apple():\n        pick()\nrepeat 3:\n    move()", 4, "else:",
				"repeat 2:\n    if on_apple():\n        pick()\nrepeat 3:\n    move()\n    else:\n        "],
		["if a:\n    x()\nelse:\n    y()", 3, "else:", "if a:\n    x()\nelse:\n    y()\n    else:\n        "],
	]:
		await _start(t, case[0])
		code.edit.set_caret_line(case[1])
		code.edit.set_caret_column(code.edit.get_line(case[1]).length())
		_card(case[2])
		t._expect(code.text == case[3], "else: %s line %d -> %s" % [[case[0]], case[1], [code.text]])


## A body that is indented with tabs stays so.
func test_tabs(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	# [text, caret line, cards ("" = Enter before the ":"), text after]
	for case: Array in [
		["repeat 2:\n\tmove()", 0, ["pick()"], "repeat 2:\n\tpick()\n\tmove()"],
		["repeat 2:\n\tmove()", 0, [""], "repeat 2:\n\t\n\tmove()"],
		["repeat 2:\n\tmove()", 1, ["if ...:", "on_apple()", "pick()", "else:"],
				"repeat 2:\n\tmove()\n\tif on_apple():\n\t\tpick()\n\telse:\n\t\t"],
		["repeat 2:\n\tmove()\n", 2, ["if ...:"], "repeat 2:\n\tmove()\nif is_blocked():\n\t"],
		["repeat 2:\n  move()", 0, ["pick()"], "repeat 2:\n  pick()\n  move()"],
	]:
		await _start(t, case[0])
		code.edit.set_caret_line(case[1])
		code.edit.set_caret_column(code.edit.get_line(case[1]).length())
		for label: String in case[2]:
			if label == "":
				code.edit.set_caret_column(code.edit.get_line(case[1]).length() - 1)
				_key(t, KEY_ENTER)
			else:
				_card(label)
		await t.process_frame
		t._expect(code.text == case[3], "tabs: %s %s -> %s" % [[case[0]], case[2], [code.text]])


## A press that changes nothing leaves no step in the history: an empty one damages it (and ends the game).
func test_empty_steps(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	for way: Array in [["while ...:", "7"], ["while ...:", "n"], ["repeat N:", "7"]]:
		await _start(t)
		_card(way[0])
		if way[1] == "7":
			await _type(t, "7")
		else:
			_card(way[1])
		var after := code.text
		_key(t, KEY_Z, 0, false, true)
		_card("not")
		t._expect(edit.has_redo(), "empty: not over %s keeps the redo" % way[0])
		_key(t, KEY_Y, 0, false, true)
		await t.process_frame
		t._expect(code.text == after, "empty: redo behind not, %s %s -> %s" % [way[0], way[1], code.text])
	await _start(t)
	_card("if ...:")
	_card("not")
	_card("not")
	edit.undo()
	t._expect(code.text == "if is_blocked():\n    ", "empty: undo takes back the first not -> %s" % [code.text])
	# Enter before the ":" with the body line there already.
	await _start(t, "repeat 7:\n    \n")
	edit.set_caret_line(2)
	_card("pick()")
	edit.undo()
	edit.set_caret_line(0)
	edit.set_caret_column(8)
	_key(t, KEY_ENTER)
	t._expect(edit.get_caret_line() == 1 and edit.has_redo(), "empty: Enter to a waiting line keeps the redo")
	edit.redo()
	await t.process_frame
	t._expect(code.text == "repeat 7:\n    \npick()", "empty: redo behind Enter -> %s" % [code.text])


## A completion list is for the code it opened on: undo and redo close it.
func test_undo_closes_the_list(t: SceneTree) -> void:
	_open(8)
	var code := _screen.code
	var edit := code.edit
	for way: Array in [[["while ...:"], "is"], [["if ...:", "pick()", "if ...:"], "pr"]]:
		for keys: bool in [false, true]:
			for accept: Key in [KEY_ENTER, KEY_TAB]:
				await _start(t)
				for label: String in way[0]:
					_card(label)
					await t.process_frame
				await _type(t, way[1])
				t._expect(code.completing(), "list: open for %s" % way[1])
				if keys:
					_key(t, KEY_Z, 0, false, true)
				else:
					edit.undo()
				var before := code.text
				t._expect(not code.completing(), "list: closed by undo")
				_key(t, accept)
				await t.process_frame
				t._expect(not code.completing() and code.text.replace(" ", "") == before.replace(" ", ""),
						"list: %s, undo (%s), %s -> %s" % [way[1], "keys" if keys else "call", OS.get_keycode_string(accept), [code.text]])
	# Redo too, and the list does not open again by itself on the code that comes back.
	await _start(t)
	await _type(t, "pr")
	edit.undo()
	await t.process_frame
	await _type(t, "mo")
	edit.undo()
	edit.redo()
	t._expect(not code.completing(), "list: closed by redo")
	await t.process_frame
	t._expect(not code.completing(), "list: stays closed")
	await _type(t, "v")
	t._expect(code.completing(), "list: typing opens it again")
	# The caret is where it was before the Enter that went into the block.
	await _start(t)
	await _type(t, "repeat 7:")
	edit.cancel_code_completion()
	edit.set_caret_column(8)
	await t.process_frame
	_key(t, KEY_ENTER)
	edit.undo()
	t._expect(code.text == "repeat 7:" and edit.get_caret_line() == 0 and edit.get_caret_column() == 8,
			"list: undo of Enter puts the caret back -> %d:%d" % [edit.get_caret_line(), edit.get_caret_column()])


## Counts what the engine reports as an error.
class ErrorCount:
	extends Logger

	var seen: Array = []

	func _log_error(function: String, file: String, line: int, message: String, rationale: String, _editor: bool,
			_type: int, _traces: Array[ScriptBacktrace]) -> void:
		seen.append("%s:%d %s %s %s" % [file, line, function, message, rationale])


## Presses in any order. WALK_SEEDS=1500 in the environment walks longer.
func test_random_walk(t: SceneTree) -> void:
	_open(8)
	_into_view(t)
	var code := _screen.code
	var edit := code.edit
	var cards: Array = ["if ...:", "while ...:", "repeat N:", "for x in 목록:", "elif ...:", "else:", "on_apple()", "n",
			"is not None", "%", "not", "not", "move()", "pick()"]
	# Not here: Delete at the very end and Shift+Tab with nothing to unindent leave an empty step of undo in a
	# plain CodeEdit too.
	var keys: Array = ["Enter", "Enter", "Tab", "Tab", "Backspace", "7", "word", "word", "undo", "undo", "undo", "redo", "redo", "run", "caret",
			"under", "help", "help", "help", "down", "down", "hold", "drag", "drag"]
	var seeds: Array = range(maxi(OS.get_environment("WALK_SEEDS").to_int(), 40))
	var errors := ErrorCount.new()
	OS.add_logger(errors)
	var wrong: Array = []
	var began := Time.get_ticks_msec()
	for walk: int in seeds:
		var rng := RandomNumberGenerator.new()
		rng.seed = walk
		await _start(t)
		var been := {"": true}  # every text so far
		var done: Array = []
		for step in 30:
			var act: String = cards[rng.randi() % cards.size()] if rng.randf() < 0.55 else keys[rng.randi() % keys.size()]
			done.append(act)
			var before := code.text
			var waits := code.slot_text() != ""  # this also settles what undo has left selected
			var part := edit.get_selected_text()  # gives way to what is written
			edit.grab_focus()
			var listed := code.completing()
			var version := edit.get_version()
			var headless := _headless_lines(before)
			match act:
				"Enter": _key(t, KEY_ENTER)
				"Tab": _key(t, KEY_TAB)
				"Backspace": _key(t, KEY_BACKSPACE)
				"word":
					for ch: String in ["is", "pr", "mo", "on"][rng.randi() % 4]:
						_key(t, KEY_NONE, ch.unicode_at(0))
						been[code.text] = true
						await t.process_frame
				"7": _key(t, KEY_NONE, "7".unicode_at(0))
				"undo": _key(t, KEY_Z, 0, false, true)
				"redo": _key(t, KEY_Y, 0, false, true)
				"under": _press(t, _under())
				"help":
					var ways := code.way_out_lines().size()
					if ways > 0:
						_press(t, code.way_out_rect(rng.randi() % ways).get_center())
				"down": _key(t, KEY_DOWN)
				"hold":
					edit.cancel_code_completion()
					_hold(t, KEY_DOWN, 40)
				"drag":
					edit.cancel_code_completion()
					edit.deselect()  # else the editor moves the selected text, with errors of its own
					_drag(t, _under(), edit.global_position + Vector2(CodePanel.NUMBERS + rng.randi() % 200, CodePanel.TOP + rng.randi() % 100))
				"run":
					code.leave_slot()
					_screen.set_running(true, false)
					_screen.set_running(false, false)
				"caret":
					edit.cancel_code_completion()  # as a click does
					edit.deselect()
					edit.set_caret_line(rng.randi() % edit.get_line_count())
					edit.set_caret_column(rng.randi() % (edit.get_line(edit.get_caret_line()).length() + 1))
				_: _card(act)
			var bad := ""
			if act in ["undo", "redo"] and edit.get_version() != version and code.completing():
				bad = "a list over undone code"
			if rng.randf() < 0.3:
				await t.process_frame
				if act in ["undo", "redo"] and edit.get_version() != version and code.completing():
					bad = "a list over undone code"
			# Backspace may erase the word in front of a ":".
			if act != "Backspace" and _headless_lines(code.text) > headless:
				bad = "a split header"
			# What may have come and gone, not counting blanks.
			var grew := _letters(code.text) - _letters(before)
			match act:
				"undo", "redo":
					if not been.has(code.text):
						bad = "a text that never was"
				"Enter", "Tab" when listed:
					if grew < -4 - _letters(part) or grew > 30:
						bad = "letters of a completion"
				"Enter", "Tab" when part != "" and not waits:
					if grew > 0 or grew < -_letters(part):
						bad = "letters under a selection"
				"Enter", "Tab", "run", "caret", "under", "help", "down", "hold", "drag":
					if grew != 0:
						bad = "letters changed"
				"Backspace":
					if grew > 0 or grew < -maxi(_letters(part), 2):
						bad = "letters erased"
				"word":
					if grew > 2 or grew < 2 - _letters(part):
						bad = "letters of a word"
				"7":
					if grew > 1 or grew < 1 - _letters(part):
						bad = "letters of a digit"
				_:
					var most := _letters(CommandCards.SLOTS.get(act, "")) + act.length() + 4
					if grew > most or grew < -_letters(part):
						bad = "letters of a card"
			if not errors.seen.is_empty():
				bad = "engine: %s" % errors.seen[0]
			if act == "drag" and code.text != before:
				bad = "a drag that writes"
			if bad != "":
				wrong.append("seed %d %s: %s %s -> %s" % [walk, bad, done, [before], [code.text]])
				break
			been[code.text] = true
		if wrong.size() >= 3:
			break
	OS.remove_logger(errors)
	await _out_of_view(t)
	var took := (Time.get_ticks_msec() - began) / 1000.0
	t._expect(wrong.is_empty(), "walk: %d seeds x 30 in %.1f s %s" % [seeds.size(), took, "\n".join(wrong)])


## How many lines begin with the ":" of a header.
static func _headless_lines(text: String) -> int:
	return Array(text.split("\n")).filter(func(line: String) -> bool: return line.strip_edges().begins_with(":")).size()


static func _letters(text: String) -> int:
	return text.replace(" ", "").replace("\n", "").replace("\t", "").length()


func test_marks(t: SceneTree) -> void:
	_open(24)
	var code := _screen.code
	var edit := code.edit
	code.mark_running(3)
	t._expect(edit.get_line_background_color(3) == Paper.RUN_LINE, "marks: the running line")
	code.mark_result(3, true)
	t._expect(code.result_text() == "참", "marks: true")
	code.mark_running(5)
	t._expect(edit.get_line_background_color(3).a == 0.0 and edit.get_line_background_color(5) == Paper.RUN_LINE, "marks: only one line")
	t._expect(code.result_text() == "", "marks: the result goes with its line")
	code.mark_result(4, false)
	t._expect(code.result_text() == "", "marks: a result of another line is not shown")
	code.mark_result(5, false)
	t._expect(code.result_text() == "거짓", "marks: false")
	code.mark_error(2)
	code.mark_running(-1)
	t._expect(edit.get_line_background_color(2) == CodePanel.ERROR_LINE and edit.get_line_background_color(5).a == 0.0, "marks: the error stays")
	code.insert("pick()", false)
	await t.process_frame
	t._expect(edit.get_line_background_color(2).a == 0.0, "marks: a change of the code takes it away")
	code.mark_error(1)
	code.mark_running(0)
	code.clear_marks()
	t._expect(range(edit.get_line_count()).all(func(i: int) -> bool: return edit.get_line_background_color(i).a == 0.0), "marks: cleared")
	# A program that stops with an error: only the red band is left, on whichever line it is.
	for line in [5, 2]:
		code.mark_running(5)
		code.mark_result(5, true)
		code.mark_error(line)
		var bands: Array = range(edit.get_line_count()).filter(func(i: int) -> bool: return edit.get_line_background_color(i).a > 0.0)
		t._expect(bands == [line] and edit.get_line_background_color(line) == CodePanel.ERROR_LINE and code.result_text() == "" and code._running_line == -1,
				"marks: running line 5, error in line %d -> %s" % [line, bands])
		code.clear_marks()
	code.mark_running(400)
	code.mark_error(400)
	code.mark_running(-1)
	code.clear_marks()


func test_follow(t: SceneTree) -> void:
	_open(22)
	_screen.code.set_folded(false)
	await t.process_frame
	var edit := _screen.code.edit
	var hidden: Array = []
	for line in [0, 15, 19, 2, 11, 10]:
		_screen.code.mark_running(line)
		var y: float = (line - edit.scroll_vertical) * CodePanel.LINE
		if y < -0.5 or CodePanel.TOP + y + CodePanel.LINE > edit.size.y + 0.5:
			hidden.append(line)
	t._expect(hidden.is_empty(), "follow: the running line can be seen %s" % [hidden])
	_screen.code.clear_marks()


func _offers(text: String) -> Array:
	var edit := _screen.code.edit
	_screen.code.text = text
	edit.grab_focus()
	edit.request_code_completion(true)
	return edit.get_code_completion_options().map(func(o: Dictionary) -> String: return o["display_text"])


func test_completion(t: SceneTree) -> void:
	_open(24)
	await t.process_frame
	t._expect("item_here()" in _offers("it"), "completion: item_here() %s" % [_offers("it")])
	t._expect("append()" in _offers("a = []\na.ap") and not "move()" in _offers("a = []\na.mo"), "completion: members")
	t._expect("count" in _offers("count = 0\nco"), "completion: names in the code")
	_screen.code.text = "move()"
	t._expect(_screen.code.edit.get_code_completion_options().is_empty(), "completion: closed when other code comes")
	_offers("it")
	_screen.code.editable = false
	t._expect(_screen.code.edit.get_code_completion_options().is_empty(), "completion: closed when a run starts")
	_screen.code.editable = true
	_open(9)
	t._expect("is_blocked()" in _offers("is") and not "at_goal()" in _offers("at"), "completion: no banned commands")
	_screen.code.edit.cancel_code_completion()
	_screen.code.text = "\"it"
	t._expect(not CodePanel._in_code("say(\"it") and not CodePanel._in_code("n = 1  # it") and CodePanel._in_code("say(\"a\", it"), "completion: not in texts and comments")


func test_code_colors(t: SceneTree) -> void:
	_open(24)
	_screen.code.text = "while not at_goal():\n    n = count.get(item, 0)\n    report({})\n    index = [None]\nprint(\"a\")  # n"
	var kind := Paper.CODE_KIND
	var wrong: Array = []
	for one: Array in [[0, 0, kind["flow"]], [0, 6, kind["flow"]], [0, 10, kind["check"]], [0, 17, Paper.CODE_TEXT], [1, 8, Paper.CODE_TEXT],
			[1, 14, kind["value"]], [1, 24, kind["value"]], [2, 4, kind["command"]], [2, 11, kind["value"]], [3, 4, Paper.CODE_TEXT], [3, 13, kind["value"]],
			[4, 0, kind["command"]], [4, 6, kind["value"]], [4, 12, CodePanel.COMMENT]]:
		var found := Color.TRANSPARENT
		var changes: Dictionary = _screen.code.edit.syntax_highlighter.get_line_syntax_highlighting(one[0])
		for column: int in changes:
			if column <= one[1]:
				found = changes[column]["color"]
		if not found.is_equal_approx(one[2]):
			wrong.append(one)
	t._expect(wrong.is_empty(), "colors: words as on their cards %s" % [wrong])
