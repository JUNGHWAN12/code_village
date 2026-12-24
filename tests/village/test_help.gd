extends RefCounted
## Run the examples with the real interpreter and check the little board against it.

class PrintingHost extends WorldHost:
	var printed := PackedStringArray()

	func print_line(text: String) -> void:
		printed.append(text)


func run(t: SceneTree) -> void:
	_value_view(t)
	await _book(t)
	var cards := {}
	for number in [1, 2, 3, 4, 5, 6, 7, 8, 24]:
		for card in CommandCards.for_level(Levels.ALL[Levels.order()[number - 1]]):
			cards[card.label] = card
			t._expect(not CommandHelp.page(card.label).is_empty(), "help: level %d has %s" % [number, card.label])
	t._expect(cards.size() == 23 and CommandHelp.PAGES.size() == 23, "help: all 23 pages")
	_labels(t)
	await _new_cards(t)
	var speed := Engine.time_scale
	Engine.time_scale = 8.0
	await _reattach(t, cards)
	_turns(t, cards)
	var learned := {}
	var page := CommandPage.new()
	t.root.add_child(page)
	for index in Levels.order():
		var fresh := CommandCards.new_labels(index)
		for label in fresh:
			learned[label] = true
		for label in fresh:
			if cards.has(label):
				await _example(t, cards[label], learned, page)
	page.queue_free()
	await _play(t)
	await _leave(t)
	await _restart(t)
	await _replay(t, cards)
	Engine.time_scale = speed
	t.done()


func _book(t: SceneTree) -> void:
	RobotView._load_ahead()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # finish background loads before drawing with the headless renderer
	var screen := LevelScreen.new()
	t.root.add_child(screen)
	var book := screen.book
	var old := t.root.size
	await _resize_open_card(t, screen)
	await _long_names(t, book)
	_value_sheet(t, screen)
	var world := GridWorld.new()
	world.load_level(Levels.for_map(Levels.ALL[5], 0))
	screen.show_level(5, [], 0)
	screen.stage.show_map(world, 5, 0)
	screen.stage.skin = Color.CORAL
	for window: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1600, 1280)]:
		t.root.size = window
		await t.process_frame
		await t.process_frame
		book.open_card(5)
		await t.process_frame
		var page: CommandPage = book._page
		t._expect(page.replay_button().focus_mode == Control.FOCUS_NONE, "help: replay leaves card focus in the code")
		t._expect(book.size == Vector2(688, 44 + page.height()), "help: card fits its page at %s" % window)
		t._expect(book.position.y == 192 and page._board.skin == Color.CORAL, "help: top edge and the student's robot")
		var plan := screen.stage.plan
		var tile := Vector2(1, StageLayout.TILT) * float(plan.cell)
		for cell: Vector2i in plan.path:
			var rect := Rect2(StageLayout.point(plan, cell) - tile / 2, tile)
			t._expect(not book.get_rect().intersects(rect), "help: level 6 path clear at %s, %s" % [window, cell])
		for mode in ["card", "book"]:
			if mode == "book":
				book.open_book(5)
				t._expect(book.get_rect() == screen.stage.area, "help: book fills the village")
			t._expect(screen.get_rect().encloses(book.get_rect()) and not screen.code.get_rect().intersects(book.get_rect()),
					"help: %s fits at %s" % [mode, window])
		t._expect(book._buttons.size() == 8 and book.label() == "if ...:", "help: level 6 opens at if with eight entries")
		book._buttons["at_goal()"].pressed.emit()
		t._expect(book.label() == "at_goal()" and page._board._host == null, "help: selected page waits for replay")
		t._expect(page.replay_button().focus_mode == Control.FOCUS_ALL, "help: replay takes keyboard focus in the book")
		page.replay_button().pressed.emit()
		t._expect(page._board._host != null, "help: replay starts")
		book.hide()
		t._expect(page._board._host == null, "help: hiding stops replay")
	book.open_card(4)
	t._expect(book.showing() == "", "help: level 5 has no card")
	book.open_book(8)
	t._expect(book._banned.is_visible_in_tree() and "at_goal()" in book._banned.text, "help: level 9 names the banned command")
	t._expect(book.label() == "move()" and not book._buttons.has("at_goal()"), "help: first command, without banned entries")
	book.open_book(23)
	await t.process_frame
	await t.process_frame
	t._expect(book._list.get_global_rect().encloses(book._buttons["d[키]"].get_global_rect()), "help: selected command scrolled into view")
	# Review point (b): first open via open_banned() on levels 22 and 23 after a shorter book shows the entire wrapped label.
	for window: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720)]:
		t.root.size = window
		await t.process_frame
		for number: int in [22, 23]:
			var fresh := LevelScreen.new()
			t.root.add_child(fresh)
			await t.process_frame
			fresh.show_level(2, [], 0)
			fresh.book.open_book(2)
			await t.process_frame
			await t.process_frame
			fresh.book.close()
			await t.process_frame
			var idx: int = Levels.order()[number - 1]
			fresh.show_level(idx, [], 0)
			fresh.book.open_banned(idx)
			for f in 5:
				await t.process_frame
			var list_rect := fresh.book._list.get_global_rect()
			var banned_rect := fresh.book._banned.get_global_rect()
			t._expect(list_rect.encloses(banned_rect),
					"help: level %d at %s first open_banned shows full label (%s in %s)" % [number, window, banned_rect, list_rect])
			fresh.queue_free()
			await t.process_frame
	book.open_book(20, "robots()")
	t._expect(book.label() == "robots()" and not book._page.replay_button().visible and not book._page._box.has_area()
			and not book._page._tip.text.is_empty(), "help: just the label and meaning until the example is ready")
	screen.stage.area = Rect2(672, 206, 905, 160)
	book.open_card(5)
	await t.process_frame
	await t.process_frame
	t._expect(book.size.y <= 174 and book._scroll.get_v_scroll_bar().visible, "help: scroll the page in a small village")
	var other := PaperSheet.new()
	screen.add_child(other)
	screen.share(other)
	other.open()
	t._expect(book.showing() == "" and book._page._board._host == null, "help: another sheet stops the card")
	book.open_book(5)
	t._expect(not other.visible, "help: book dismisses a previous sheet")
	book.close()
	other.open()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = Vector2(30, 30)
	t.root.push_input(wheel, true)
	t._expect(other.visible, "help: wheel never closes a sheet even without a beside control")
	screen.queue_free()
	t.root.size = old
	await t.process_frame


func _resize_open_card(t: SceneTree, screen: LevelScreen) -> void:
	var base := Vector2i(1600, 900)
	t.root.size = base
	await t.process_frame
	for index: int in [2, 6, 23]:
		var world := GridWorld.new()
		world.load_level(Levels.for_map(Levels.ALL[index], 0))
		screen.show_level(index, [], 0)
		screen.stage.show_map(world, index, 0)
		screen.book.open_card(index)
		for window: Vector2i in [Vector2i(1600, 1280), base, Vector2i(1280, 720), base]:
			t.root.size = window
			await t.process_frame
			await t.process_frame
			var area := screen.stage.area
			var top := screen.book.get_rect()
			top.position.y = area.position.y - 14
			var bottom := Rect2(Vector2(top.position.x, area.end.y - top.size.y), top.size)
			var plan := screen.stage.plan
			var tile := Vector2(1, StageLayout.TILT) * float(plan.cell)
			var covered := 0
			for cell: Vector2i in plan.path:
				var rect := Rect2(StageLayout.point(plan, cell) - tile / 2, tile)
				covered += int(top.intersects(rect)) - int(bottom.intersects(rect))
			var best := top if covered <= 0 else bottom
			t._expect(screen.book.showing() == "card" and screen.book.get_rect() == best,
					"help: level %d after resize to %s uses the new path" % [index + 1, window])
		screen.book.close()


func _long_names(t: SceneTree, book: CommandBook) -> void:
	for index: int in [20, 43]:
		var label := "def __init__(self, robot):" if index == 20 else "from collections import deque"
		book.open_book(index, label)
		await t.process_frame
		await t.process_frame
		var button: PaperButton = book._buttons[label]
		var font := button.get_theme_font("font")
		var px := button.get_theme_font_size("font_size")
		var high := font.get_multiline_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, button.size.x - 10, px).y
		t._expect(px >= 16 and button.size.y >= high + 8, "help: margin around a wrapped %s, %s vs %s" % [label, button.size.y, high])
	book.close()


func _value_sheet(t: SceneTree, screen: LevelScreen) -> void:
	var values := []
	for i in 60:
		values.append({"name": "number_%d" % i, "value": i})
	screen.values.show_values({"scope": "", "values": values})
	for card: bool in [true, false]:
		if card:
			screen.book.open_card(5)
		else:
			screen.book.open_book(5)
			screen.book._page.replay_button().pressed.emit()
		screen.values._rest.pressed.emit()
		t._expect(screen.values.all_text() != "" and not screen.book.visible and screen.book._page._board._host == null,
				"help: all values stop and replace the command sheet")
		if card:
			screen.book.open_card(5)
		else:
			screen.book.open_book(5)
		t._expect(screen.values.all_text() == "" and screen.book.visible, "help: command sheet replaces all values")
		screen.book.close()


func _new_cards(t: SceneTree) -> void:
	t._expect(CommandHelp.LEVEL_CARD == {2: "turn_right()", 3: "repeat N:", 5: "if ...:", 6: "while ...:", 23: "d[키]"},
			"help: automatic introductions")
	for index: int in CommandHelp.LEVEL_CARD:
		var label: String = CommandHelp.LEVEL_CARD[index]
		t._expect(label in CommandCards.new_labels(index), "help: %s is new here" % label)
		var level: Dictionary = Levels.ALL[index]
		var parsed := CodeInterpreter.new().parse(CommandHelp.page(label).code)
		for i in Levels.maps(level).size():
			var run := await WorldHost.run_on_map(level, i, parsed.program)
			t._expect(not run.world.is_solved(), "help: %s gives no solution on map %d" % [label, i])


func _labels(t: SceneTree) -> void:
	t._expect(CommandHelp.page("unknown").is_empty(), "help: no page yet")
	for test: Array in [
		["    if on_aple():", 5, "if ...:"], ["move(", 0, "move()"], ["abc", 0, ""],
		["pick()", 0, ""], ["remove()", 0, ""], ["if on_apple():", 5, "if ...:"],
		["turn_right()", 2, "turn_right()"], ["n += 1", 23, "n += 1"], ["count['apple'] = 1", 23, "d[키]"],
		["count.get('apple', 0)", 23, ".get(키, 0)"], ["item is not None", 23, "is not None"],
		["# move()", 0, ""], ["'move()'", 0, ""],
		["move", 0, "move()"], ["    move)", 0, "move()"], ["turn_left", 2, "turn_left()"],
		["pick", 1, "pick()"], ["not_move()", 0, ""], ["movement", 0, ""],
		["move = 3", 0, ""], ["move=1", 0, ""], ["move = pick()", 1, "pick()"],
		["for x in [1, 2]:", 23, ""], ["in[1]", 23, ""], ["2[0]", 23, ""],
		["count [1]", 23, ""], ["in[0] or count[1]", 23, "d[키]"],
		["x = 'move(", 0, ""], ["x = \"move(", 0, ""], ["x = 'can\\'t move()", 0, ""],
		["'move()' + pick", 1, "pick()"],
	]:
		t._expect(CommandHelp.label_in(test[0], test[1]) == test[2], "help: %s -> %s" % [test[0], test[2]])


func _reattach(t: SceneTree, cards: Dictionary) -> void:
	var page := CommandPage.new()
	page.show_command(cards["move()"], true)
	t.root.add_child(page)
	t._expect(page._line == 0 and page._again.disabled, "help: autoplay on first entry")
	t.root.remove_child(page)
	t.root.add_child(page)
	t._expect(page._line == -1 and not page._again.disabled, "help: reattached page is at rest")
	t.root.remove_child(page)
	page.show_command(cards["turn_left()"], true)
	t.root.add_child(page)
	t._expect(page._line == 0 and page._again.disabled, "help: autoplay on re-entry")
	await t.create_timer(2.5).timeout
	t._expect(page._line == -1 and not page._again.disabled and page._board._robots[0].cell == Vector2(1, 1),
			"help: new command played to the end after re-entry")
	page.queue_free()


func _turns(t: SceneTree, cards: Dictionary) -> void:
	var page := CommandPage.new()
	t.root.add_child(page)
	for label: String in ["turn_left()", "turn_right()", "is_blocked()"]:
		page.show_command(cards[label], false)
		var board := page._board
		var robot := board._robots[0]
		t._expect(robot.cell_size == 64 and board.size.y == page._box.size.y and page.height() <= 400,
				"help: %s has full-size tiles" % label)
		var arrow := Sprites.info("arrow_000")
		var rise: float = (arrow.foot.y - arrow.box.position.y) * robot.cell_size * RobotView.SIZE / arrow.cell
		var top := robot.to_screen.call(Vector2(1, 1)) as Vector2
		t._expect(top.y - rise * robot.scale.y >= 30, "help: %s arrow clears the heading" % label)
		if label == "turn_left()":
			var north := StageLayout.point(board._plan, Vector2(1, 1), 0.0)
			var tile := Sprites.info("tile_3")
			var tile_top: float = north.y - (tile.foot.y - tile.box.position.y) * robot.cell_size / tile.cell
			t._expect(robot.position.y - rise * robot.scale.y >= tile_top + 8, "help: north tile visible above robot")
	var style := page._code_style
	t._expect(style != null and style.corner_radius_top_left == 7 and style.corner_radius_top_right == 7
			and style.corner_radius_bottom_left == 7 and style.corner_radius_bottom_right == 7, "help: editor corners")
	page.queue_free()


func _example(t: SceneTree, card: Dictionary, learned: Dictionary, page: CommandPage) -> void:
	var label: String = card.label
	var data: Dictionary = CommandHelp.page(label)
	var code: String = data.code
	var lines := code.split("\n")
	t._expect(lines.size() <= 5, "help: %s at most five lines" % label)
	var word: String = {"d[키]": "count[", ".get(키, 0)": ".get(", "print()": "print(",
			"report()": "report("}.get(label, label.get_slice(" ", 0) if label.ends_with(":") else label)
	t._expect(code.contains(word) and (label != "n" or "repeat n:" in code), "help: uses %s" % label)
	var calls := RegEx.create_from_string("\\b(\\w+)\\s*\\(")
	for hit in calls.search_all(code):
		var name := hit.get_string(1)
		var call: String = {"get": ".get(키, 0)", "items": ".items()"}.get(name, name + "()")
		t._expect(learned.has(call), "help: %s already knows %s" % [label, name])
	var flow := {"repeat": "repeat N:", "if": "if ...:", "else": "else:", "while": "while ...:",
			"not": "not", "is not None": "is not None", "for": "for x in 목록:"}
	for keyword: String in flow:
		if RegEx.create_from_string("\\b%s\\b" % keyword).search(code):
			t._expect(learned.has(flow[keyword]), "help: %s already knows %s" % [label, keyword])
	var wide := 330 if data.has("maps") else 640
	for line in lines:
		t._expect(_width(line, "code", 19) + 32 <= wide, "help: %s fits the code box" % line)
	t._expect(_width(label, "code_bold", 24) + 24 <= 640 and Paper.line_count(card.tip, 640, 18) <= 1,
			"help: %s and its meaning fit in two lines" % label)
	t._expect(not data.note.is_empty() and Paper.line_count(data.note, 520, 18) <= 2, "help: %s note fits" % label)
	page.show_command(card, false)
	t._expect(page.label() == label and page.size == Vector2(640, page.height()) and page.height() <= 400,
			"help: %s page fits" % label)
	var parsed := CodeInterpreter.new().parse(code)
	t._expect(parsed.ok, "help: %s parses" % label)
	if not parsed.ok:
		return
	var world: GridWorld
	for i in data.get("maps", [[]]).size():
		world = CommandHelp.world(label, i)
		t._expect(world.width <= 7 and world.height <= 5, "help: %s small map" % label)
		var host := PrintingHost.new(world)
		var interpreter := CodeInterpreter.new()
		var result := await interpreter.run(parsed.program, host)
		t._expect(result.ok, "help: %s map %d runs: %s" % [label, i, result])
		var state := interpreter.visible_values()
		var values := {}
		for one: Dictionary in state.values:
			values[one.name] = CodeInterpreter.short_repr(one.value)
		t._expect(values.keys() == data.ends.keys() and values == data.ends, "help: %s final values %s" % [label, values])
		t._expect(host.printed == data.get("prints", PackedStringArray()), "help: %s printed %s" % [label, host.printed])
	page.show_command(card, true)
	await page._board.finished
	t._expect(page._board.visible == data.has("maps") and page._values.visible == not data.ends.is_empty(),
			"help: %s shows the right parts" % label)
	if data.has("maps"):
		var robot := page._board._robots[0]
		t._expect(robot.cell == Vector2(world.robot) and robot.direction == world.dir, "help: %s ends on the right square" % label)
	var fitted: Array[String] = []
	for key: String in data.ends:
		fitted.append("%s = %s" % [key, data.ends[key]])
	t._expect(page._values.hidden_count() == 0 and page._values.fitted() == fitted, "help: %s shows every value" % label)
	t._expect(page._output == "\n".join(data.get("prints", [])), "help: %s shows its output" % label)


func _width(text: String, role: String, size: int) -> float:
	return Paper.font(role).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _value_view(t: SceneTree) -> void:
	var view := ValueView.new()
	view.size = Vector2(640, 104)
	t.root.add_child(view)
	var changes: Array[int] = []
	view.hidden_changed.connect(func(count: int) -> void: changes.append(count))
	var values := []
	var all_text: Array[String] = []
	for i in 24:
		values.append({"name": "number%d" % i, "value": i})
		all_text.append("number%d = %d" % [i, i])
	view.show_values({"scope": "", "values": values})
	var hidden := view.hidden_count()
	t._expect(hidden > 0 and view.fitted().back() == "외 %d개" % hidden and view.line_count() <= 3, "help: overflow at 640")
	for rect: Rect2 in view.line_rects():
		t._expect(Rect2(Vector2.ZERO, view.size).encloses(rect), "help: value fits at 640")
	t._expect(view.rest_spot().x + 78 <= 640 and view.text_of_all() == "\n".join(all_text), "help: room for hidden count and all text")
	view.size.x = 2000
	t._expect(view.fitted() == all_text, "help: all values fit again")
	view.size.x = 640
	view.clear()
	t._expect(changes == [hidden, 0, hidden, 0] and view.text_of_all() == "" and view.fitted().is_empty(),
			"help: hidden count follows resizing and clear")
	view.queue_free()


func _play(t: SceneTree) -> void:
	var board := DemoBoard.new()
	t.root.add_child(board)
	board.show_example("if ...:")
	var lines := []
	var ends := []
	board.line_changed.connect(func(line: int) -> void: lines.append(line))
	board.finished.connect(func() -> void: ends.append(true))
	board.play()
	board.play()
	await board.finished
	t._expect(lines == [0, 1, 2, 0, 1, -1] and ends == [true], "help: both branches once %s" % [lines])
	var world: GridWorld = CommandHelp.world("if ...:", 1)
	var parsed := CodeInterpreter.new().parse(CommandHelp.page("if ...:").code)
	await CodeInterpreter.new().run(parsed.program, WorldHost.new(world))
	t._expect(board._robots[0].cell == Vector2(world.robot), "help: robot stopped on the interpreter's cell")
	var sequences := {
		"repeat N:": [0, 1, 1, 1, 2, -1],
		"while ...:": [0, 1, 0, 1, 0, 1, 0, -1],
		"else:": [0, 1, 2, 0, 1, 4, -1],
	}
	for label: String in sequences:
		lines.clear()
		board.show_example(label)
		await board.play()
		t._expect(lines == sequences[label], "help: %s line order %s" % [label, lines])
	board.queue_free()


func _leave(t: SceneTree) -> void:
	for action: String in ["stop", "change", "free", "values", "between"]:
		var board := DemoBoard.new()
		t.root.add_child(board)
		var events := []
		board.line_changed.connect(func(line: int) -> void: events.append(line))
		board.values_changed.connect(func(state: Dictionary) -> void: events.append(state))
		board.printed.connect(func(text: String) -> void: events.append(text))
		board.finished.connect(func() -> void: events.append("finished"))
		board.show_example("d[키]" if action == "values" else "if ...:")
		board.play()
		if action == "between":
			for frame in 300:
				if 2 in events:
					break
				await t.process_frame
			await t.create_timer(0.76).timeout
		else:
			await t.process_frame
		t._expect(not events.is_empty() and "finished" not in events, "help: leaving during " + action)
		match action:
			"change": board.show_example("turn_right()")
			"free": board.queue_free()
			_: board.stop()
		events.clear()
		await t.create_timer(4.6).timeout
		t._expect(events.is_empty(), "help: no stray signals after " + action)
		if action == "free":
			t._expect(not is_instance_valid(board), "help: moving board was freed")
		else:
			if action == "change":
				t._expect(board._robots[0].cell == Vector2(1, 1), "help: replacement stays put")
			board.queue_free()


## The last line's listener can replace the page before play() returns.
func _restart(t: SceneTree) -> void:
	var board := DemoBoard.new()
	t.root.add_child(board)
	var lines := []
	var ends := []
	board.line_changed.connect(func(line: int) -> void:
		lines.append(line)
		if line == -1 and lines.count(-1) == 1:
			board.show_example("move()")
			board.play())
	board.finished.connect(func() -> void: ends.append(lines.size()))
	board.show_example("n = 0")
	board.play()
	await t.create_timer(3.5).timeout
	t._expect(lines == [0, -1, 0, 1, -1] and ends == [5], "help: only replacement finishes %s %s" % [lines, ends])
	board.queue_free()


func _replay(t: SceneTree, cards: Dictionary) -> void:
	var page := CommandPage.new()
	t.root.add_child(page)
	page.show_command(cards["move()"], true)
	t._expect(page._again.disabled, "help: no double replay")
	page.show_command(cards[".items()"], true)
	await page._board.finished
	t._expect(not page._again.disabled and page._output == "apple 2"
			and page._values.fitted() == ["count = {'apple': 2}", "name = 'apple'", "n = 2"],
			"help: switch to a values-only page while moving")
	page._again.pressed.emit()
	t._expect(page._again.disabled, "help: replay starts")
	page.queue_free()
	await t.create_timer(2.5).timeout
