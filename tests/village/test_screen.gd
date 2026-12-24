extends "res://tests/screen_kit.gd"
## The level screen: where its parts are, the command cards and their meanings, the request, the values and the log.

const LEFT := 28.0
const MARK := "형광펜"


func run(t: SceneTree) -> void:
	await _begin(t)
	await test_places(t)
	await test_every_level(t)
	await test_windows(t)
	await test_fold(t)
	await test_meaning_places(t)
	await test_meanings(t)
	await test_meaning_over_log(t)
	await test_slip_follows_log(t)
	await test_room_under_cards(t)
	await test_new_dots(t)
	test_run_buttons(t)
	test_counts(t)
	test_meter(t)
	await test_signals(t)
	await test_log(t)
	await test_request(t)
	await test_intro(t)
	test_messages_fit(t)
	await test_first_step(t)
	await test_villager(t)
	await test_values(t)
	await test_value_pictures(t)
	await test_long_values(t)
	await test_marker(t)
	await test_history(t)
	await test_level_list(t)
	test_contrast(t)
	await _end(t, true)
	t.done()


## What is wrong with the places of everything on the screen, empty when nothing is.
func _problems() -> Array:
	var out: Array = []
	var all := Rect2(Vector2.ZERO, _screen.size).grow(0.5)
	var parts := _pressables(_screen)
	for i in parts.size():
		var one: Control = parts[i]
		var rect := one.get_global_rect()
		var name: String = one.text if one is Button else one.get_class()
		if not all.encloses(rect):
			out.append("%s outside %s" % [name, rect])
		if one is Button and one.get_minimum_size().x > one.size.x + 0.5:
			out.append("%s cut: %.0f in %.0f" % [name, one.get_minimum_size().x, one.size.x])
		for other: Control in parts.slice(i + 1):
			if rect.grow(-0.5).intersects(other.get_global_rect()):
				out.append("%s on %s" % [name, other.text if other is Button else other.get_class()])
	var blocks := {"code": _screen.code, "cards": _screen.cards, "request": _screen.request, "values": _screen.values}
	for a in blocks:
		if not all.encloses(blocks[a].get_global_rect()):
			out.append("%s outside" % a)
		for b in blocks:
			if a < b and blocks[a].get_global_rect().grow(-0.5).intersects(blocks[b].get_global_rect()):
				out.append("%s on %s" % [a, b])
	# Roofs stand out above the village.
	var village := _screen.stage.area.grow_side(SIDE_TOP, StageLayout.ROOF_OVER)
	var written := Rect2(_screen.request.global_position, Vector2(_screen.request.size.x, _screen.request.text_bottom()))
	for part: Rect2 in [_screen.code.get_global_rect(), _screen.values.get_global_rect(), written]:
		if village.intersects(part):
			out.append("village %s on %s" % [village, part])
	if not all.encloses(_screen.stage.area):
		out.append("village outside %s" % _screen.stage.area)
	return out


func _near(rect: Rect2, x: float, y: float, w: float, h: float) -> bool:
	return rect.position.distance_to(Vector2(x, y)) < 1.0 and rect.size.distance_to(Vector2(w, h)) < 1.0


func _dict(from: Dictionary) -> Dictionary:
	var data := {}
	for key in from:
		data[key] = [key, from[key]]
	return {"kind": "dict", "data": data}


func _state(values: Dictionary, scope: String = "") -> Dictionary:
	var out: Array = []
	for name in values:
		out.append({"name": name, "value": values[name]})
	return {"scope": scope, "values": out}


# --- Places ---------------------------------------------------------------------


func test_places(t: SceneTree) -> void:
	for number in [3, 6, 24]:
		_open(number)
		await t.process_frame
		var s := _screen
		t._expect(_near(s.code.get_global_rect(), LEFT, 152, 592, 414), "%d: editor %s" % [number, s.code.get_global_rect()])
		t._expect(s.cards.global_position == Vector2(LEFT, 584), "%d: cards %s" % [number, s.cards.global_position])
		t._expect(_near(_button("실행").get_global_rect(), LEFT, 776, 142, 64), "%d: run button %s" % [number, _button("실행").get_global_rect()])
		t._expect(s.stage.area == Rect2(672, 206, 905, 560), "%d: village %s" % [number, s.stage.area])
		t._expect(_near(s.values.get_global_rect(), 668, 776, 904, 104), "%d: values %s" % [number, s.values.get_global_rect()])
		t._expect(_near(s.request.face_rect(), 664, 28, 116, 122), "%d: face %s" % [number, s.request.face_rect()])
		t._expect(_problems().is_empty(), "%d: nothing overlaps or is cut %s" % [number, _problems()])
	t._expect(_screen.code.visible_lines() == 11, "editor: 11 lines -> %d" % _screen.code.visible_lines())


## All 46 at the smallest shape, buttons only: names, stars and cards of every length.
func test_every_level(t: SceneTree) -> void:
	var wrong := {}
	var folded: Array = []
	for number in range(1, Levels.ALL.size() + 1):
		_open(number)
		await t.process_frame
		if not _problems().is_empty():
			wrong[number] = _problems()
		if _screen.cards.folded:
			folded.append(number)
	t._expect(wrong.is_empty(), "places: every level %s" % [wrong])
	t._expect(folded == [20, 23, 39, 41, 42, 43, 45, 46], "cards: levels that start folded %s" % [folded])
	_open(43)
	await t.process_frame
	t._expect(_screen.stage.area == Rect2(672, 234, 905, 532), "43: a request of five lines moves the village down %s" % _screen.stage.area)


func test_windows(t: SceneTree) -> void:
	for window: Vector2i in [Vector2i(1600, 1280), Vector2i(1707, 900), Vector2i(1280, 720)]:
		t.root.size = window
		await t.process_frame
		for number in [3, 6, 24, 43]:
			_open(number)
			await t.process_frame
			t._expect(_problems().is_empty(), "%s %d: nothing overlaps %s" % [window, number, _problems()])
	t.root.size = Vector2i(1600, 1280)
	_open(24)
	await t.process_frame
	t._expect(_near(_screen.code.get_global_rect(), LEFT, 152, 592, 794) and _screen.stage.area == Rect2(672, 206, 905, 940),
			"5:4: editor and village take the height %s %s" % [_screen.code.get_global_rect(), _screen.stage.area])
	t._expect(_button("실행").global_position.y == 1156 and _screen.values.global_position.y == 1156, "5:4: buttons and values at the foot")
	# A screen that opens in such a window looks like one that was resized to it.
	for window: Vector2i in [Vector2i(1707, 900), Vector2i(1600, 1280)]:
		t.root.size = window
		await t.process_frame
		var fresh := LevelScreen.new()
		t.root.add_child(fresh)
		await t.process_frame
		var places: Array = []
		for screen: LevelScreen in [_screen, fresh]:
			screen.show_level(23, Levels.star_goals(Levels.ALL[23], 0, 0), 0)
			var found: Array = []
			for part: Control in screen.find_children("*", "Control", true, false):
				if part.is_visible_in_tree() and not screen.stage.is_ancestor_of(part):
					found.append([part.get_class(), part.get_global_rect()])
			places.append(found)
		t._expect(places[0] == places[1], "%s: a new screen has everything in the same place" % window)
		fresh.free()
	t.root.size = Vector2i(1600, 900)
	await t.process_frame


func test_fold(t: SceneTree) -> void:
	t._expect(_screen.code.edit.clip_contents, "a line that is cut off does not reach into the log line")
	_open(24)
	var text := _screen.code.text
	_button("접기").pressed.emit()
	await t.process_frame
	t._expect(_screen.cards.folded and _near(_screen.code.get_global_rect(), LEFT, 152, 592, 542) and _screen.cards.global_position.y == 712,
			"fold: editor %s" % _screen.code.get_global_rect())
	t._expect(_screen.code.visible_lines() == 15, "fold: 15 lines -> %d" % _screen.code.visible_lines())
	t._expect(_button("move()") == null and _button("명령") != null and _button("값") != null, "fold: only the names of the kinds")
	t._expect(_problems().is_empty(), "fold: nothing overlaps %s" % [_problems()])
	_button("흐름").pressed.emit()
	t._expect(_button("while …:") != null and _button("move()") == null, "fold: a name opens its cards")
	t._expect(_button("while …:").get_global_rect().end.y < _screen.cards.global_position.y, "fold: over the editor")
	_button("while …:").pressed.emit()
	await t.process_frame
	t._expect(_button("while …:") == null and _screen.code.text != text, "fold: picking one closes them")
	_button("펼치기").pressed.emit()
	t._expect(not _screen.cards.folded and _button("move()") != null, "fold: back again")

# --- Meanings of the cards ------------------------------------------------------

const LINE_LEVELS: Array = [5, 6, 7, 8, 9, 10, 11, 12, 13, 15, 17, 18, 21, 26, 28, 29, 30, 31, 32, 33, 37, 38]


## The pointer goes to the middle of `what`, or to `what` itself when it is a place.
func _point(t: SceneTree, what: Variant) -> void:
	var at: Vector2 = what.get_global_rect().get_center() if what is Control else what
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	t.root.push_input(motion, true)


## Away from every card.
func _point_away(t: SceneTree) -> void:
	_point(t, Vector2(1200, 100))


func _open_cards(t: SceneTree, number: int, village: bool = true) -> void:
	_point_away(t)
	_open(number, 0, 0, village)
	await t.process_frame


func test_meaning_places(t: SceneTree) -> void:
	var cards := _screen.cards
	var wrong := {}
	var too_tall: Array = []
	var too_wide: Array = []
	var lefts := {}
	for number in range(1, Levels.ALL.size() + 1):
		await _open_cards(t, number, false)
		var expected := CardPanel.Meaning.BESIDE if number <= 4 else \
				(CardPanel.Meaning.LINE if number in LINE_LEVELS else CardPanel.Meaning.ABOVE)
		if cards.meaning_place() != expected:
			wrong[number] = cards.meaning_place()
		if not cards.folded and cards._rows().size() > CardPanel.ROWS:
			too_tall.append(number)
		var level_cards := CommandCards.for_level(Levels.ALL[_index(number)])
		if number <= 4:
			var tips: Array = level_cards.map(func(c: Dictionary) -> String: return c["tip"])
			t._expect(cards.meaning_text() == "|".join(tips), "%d: every meaning is on show -> %s" % [number, cards.meaning_text()])
			t._expect(cards._cards.size() == level_cards.size() and cards._cards.all(
					func(b: PaperButton) -> bool: return b.position.x == 0.0), "%d: one card per row" % number)
			var rects := cards.beside_rects()
			for i in rects.size():
				var rect: Rect2 = rects[i]
				lefts[rect.position.x] = true
				var card: PaperButton = cards._cards[i]
				t._expect(absf(rect.get_center().y - card.get_rect().get_center().y) < 1.0 and rect.position.x >= card.size.x + 16.0,
						"%d: meaning %d beside its card %s" % [number, i, rect])
				for button: PaperButton in [cards._book, cards._fold]:
					t._expect(not rect.intersects(button.get_rect()), "%d: meaning %d not on %s" % [number, i, button.text])
				t._expect(rect.end.x <= 590.0, "%d: meaning %d ends at %.0f" % [number, i, rect.end.x])
		for card in level_cards:
			var wide := cards.words_width(card)
			var room := CardPanel.WIDTH if expected == CardPanel.Meaning.LINE else CardPanel.WIDTH - 2 * CardPanel.SLIP_SIDE
			if expected != CardPanel.Meaning.BESIDE and wide > room:
				too_wide.append([number, card["label"], wide])
	t._expect(wrong.is_empty(), "meaning: where it is, by level %s" % [wrong])
	t._expect(too_tall.is_empty(), "meaning: four rows at most %s" % [too_tall])
	t._expect(too_wide.is_empty(), "meaning: every one fits %s" % [too_wide])
	t._expect(lefts.size() == 1, "meaning: levels 1 to 4 begin at one x %s" % [lefts.keys()])


func test_meanings(t: SceneTree) -> void:
	var cards := _screen.cards
	await _open_cards(t, 6)
	t._expect(cards.meaning_text() == CardPanel.HINT, "line: the hint -> %s" % cards.meaning_text())
	t._expect(cards._cards.all(func(b: PaperButton) -> bool: return b.tooltip_text == ""), "meaning: no tooltips on the cards")
	_screen.log_line("기록", "info")
	_point(t, _button("on_apple()"))
	t._expect(cards.meaning_text() == "on_apple() 조건: 발밑에 사과가 있나요?", "line: pointed -> %s" % cards.meaning_text())
	t._expect(_screen.code.log_text() == "기록", "line: the log stays")
	_point_away(t)
	t._expect(cards.meaning_text() == CardPanel.HINT, "line: gone again -> %s" % cards.meaning_text())
	_screen.set_running(true, false)
	_point(t, _button("on_apple()"))
	t._expect(cards.meaning_text().contains("발밑에 사과가 있나요?"), "line: also while running -> %s" % cards.meaning_text())
	_point_away(t)
	t._expect(cards.meaning_text() == CardPanel.HINT, "line: gone while running")
	_screen.set_running(false, false)

	# Ways to lose the card under the pointer.
	_point(t, _button("on_apple()"))
	t.root.propagate_notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	t.root.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	t._expect(cards.meaning_text() == CardPanel.HINT, "gone: the pointer left the window -> %s" % cards.meaning_text())
	_point_away(t)
	_point(t, _button("on_apple()"))
	_open(7)
	t._expect(cards.meaning_text() == CardPanel.HINT, "gone: another level -> %s" % cards.meaning_text())
	await t.process_frame
	await _open_cards(t, 24)
	t._expect(cards.meaning_place() == CardPanel.Meaning.ABOVE and cards.meaning_text() == "", "above: nothing without the pointer")
	_point(t, _button("move()"))
	t._expect(cards.meaning_text() == "move() 앞으로 한 칸 가요", "above: pointed -> %s" % cards.meaning_text())
	cards.folded = true
	t._expect(cards.meaning_text() == "", "gone: the cards are built anew -> %s" % cards.meaning_text())
	await t.process_frame

	# A sheet of one kind: above its cards, inside the width of the cards.
	_point_away(t)
	_button("확인").pressed.emit()
	await t.process_frame
	var checks: Array = cards._sheet.get_children().filter(func(b: Node) -> bool: return b.visible)
	for card: PaperButton in [checks[0], checks[-1]]:
		_point(t, card)
		var slip := cards.slip_rect()
		t._expect(cards.meaning_text().begins_with(card.text + " "), "sheet: %s -> %s" % [card.text, cards.meaning_text()])
		t._expect(absf(slip.end.y - (card.get_global_rect().position.y - 6.0)) < 1.0, "sheet: 6 above %s %s" % [card.text, slip])
		t._expect(slip.position.x >= cards.global_position.x - 0.5 and slip.end.x <= cards.global_position.x + CardPanel.WIDTH + 0.5,
				"sheet: inside %s" % slip)
	cards._sheet.close()
	t._expect(cards.meaning_text() == "", "gone: the sheet closed -> %s" % cards.meaning_text())
	cards.folded = false

	# Every card of a full level, open: inside the width and above its card.
	await _open_cards(t, 24)
	var bad: Array = []
	for card: PaperButton in cards._cards:
		_point(t, card)
		var slip := cards.slip_rect()
		if not slip.has_area() or slip.position.x < cards.global_position.x - 0.5 or slip.end.x > cards.global_position.x + CardPanel.WIDTH + 0.5 \
				or absf(slip.end.y - (card.get_global_rect().position.y - 6.0)) > 1.0:
			bad.append([card.text, slip])
	t._expect(bad.is_empty(), "above: 24 %s" % [bad])
	_point_away(t)
	t._expect(cards.meaning_text() == "" and not cards.slip_rect().has_area(), "above: gone")

	# The free line under the cards.
	await _open_cards(t, 3)
	cards.note = "덧붙이는 말"
	t._expect(cards.note_rect().position.y >= cards._cards[-1].get_rect().end.y and cards.global_position.y + cards.note_rect().end.y <= 776.0,
			"note: under the cards %s" % cards.note_rect())
	await _open_cards(t, 6)
	t._expect(cards.note == "" and not cards.note_rect().has_area(), "note: not on another level")


func test_meaning_over_log(t: SceneTree) -> void:
	var cards := _screen.cards
	await _open_cards(t, 24)
	var card: PaperButton = cards._cards[0]
	var log_rect := Rect2(_screen.code.global_position + Vector2(0, _screen.code.size.y - 40.0), Vector2(_screen.code.size.x, 40))
	_point(t, card)
	t._expect(cards.slip_rect().end.y < card.get_global_rect().position.y, "log: above the card without an error")
	t._expect(cards.slip_rect().intersects(log_rect), "log: it lies over the log line %s %s" % [cards.slip_rect(), log_rect])
	_point_away(t)
	t._expect(not cards.slip_rect().has_area(), "log: and goes away at once")
	_screen.log_line("줄 1: 앞이 막혀 있어요.", "error")
	_point(t, card)
	t._expect(cards.slip_rect().position.y >= card.get_global_rect().end.y + 5.0, "log: under the card with an error %s" % cards.slip_rect())
	t._expect(not cards.slip_rect().intersects(log_rect), "log: the error stays readable")
	_point_away(t)
	_screen.code.clear_log()
	_point(t, card)
	t._expect(cards.slip_rect().end.y < card.get_global_rect().position.y, "log: above again")
	_point_away(t)


## The pointer rests on a card while the log changes.
func test_slip_follows_log(t: SceneTree) -> void:
	var cards := _screen.cards
	await _open_cards(t, 24)
	var card: PaperButton = cards._cards[0]
	_point(t, card)
	var above := cards.slip_rect()
	_screen.log_line("줄 1: 앞이 막혀 있어요.", "error")
	t._expect(cards.slip_rect().position.y >= card.get_global_rect().end.y + 5.0, "resting: a new error moves the slip away %s" % cards.slip_rect())
	_screen.code.clear_log()
	t._expect(cards.slip_rect() == above, "resting: and it comes back when the error is gone %s" % cards.slip_rect())
	_point_away(t)
	_screen.log_line("줄 1: 앞이 막혀 있어요.", "error")
	t._expect(not cards.slip_rect().has_area(), "resting: a log entry brings no slip back")
	_screen.code.clear_log()


## Whatever is pressed, on any level and in any shape of window, no card reaches the buttons that run the code.
func test_room_under_cards(t: SceneTree) -> void:
	var cards := _screen.cards
	var tall: Array = [20, 23, 39, 41, 42, 43, 45, 46]
	for window: Vector2i in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1600, 1280)]:
		t.root.size = window
		await t.process_frame
		var bad := {}
		var button_wrong: Array = []
		for number in range(1, Levels.ALL.size() + 1):
			await _open_cards(t, number, false)
			var found := _on_run_controls()
			for press in 2:  # fold or unfold, and back
				var fold: PaperButton = cards._fold
				if fold.is_visible_in_tree():
					_press(t, fold.get_global_rect().get_center())
					await t.process_frame
					found.append_array(_on_run_controls())
				if cards.folded:
					for name_button: PaperButton in cards._cards.duplicate():
						name_button.pressed.emit()
						found.append_array(_on_run_controls())
						name_button.pressed.emit()
			if cards._fold.is_visible_in_tree() == (number in tall):
				button_wrong.append(number)
			if number in tall:
				cards.folded = false
				if not cards.folded:
					found.append("unfolded")
			if not found.is_empty():
				bad[number] = found
		t._expect(bad.is_empty(), "%s room: no card on a run control, by level %s" % [window, bad])
		t._expect(button_wrong.is_empty(), "%s room: [펼치기] only where the cards fit, wrong on %s" % [window, button_wrong])
	t.root.size = Vector2i(1600, 900)
	await t.process_frame


## The cards on show that touch a button or the slider below them.
func _on_run_controls() -> Array:
	var cards := _screen.cards
	var shown: Array = cards._cards.duplicate()
	if cards._sheet.visible:
		shown.append_array(cards._sheet.get_children().filter(func(b: Node) -> bool: return b.visible))
	var controls: Array = [_screen._run, _screen._step, _screen._fast, _screen._reset, _screen._speed, _screen._speed_words]
	var out: Array = []
	for card: PaperButton in shown:
		for control: Control in controls:
			if card.get_global_rect().intersects(control.get_global_rect()):
				out.append("%s on %s" % [card.text, control.name if not control is Button else control.text])
	return out


func test_new_dots(t: SceneTree) -> void:
	for number in [1, 5, 6]:
		await _open_cards(t, number)
		var dotted: Array = _screen.cards._cards.filter(func(b: PaperButton) -> bool: return b.has_meta("new"))
		var wanted: Array = Array(CommandCards.new_labels(_index(number))).map(
				func(label: String) -> String: return label.replace("...", "…"))
		var found: Array = dotted.map(func(b: PaperButton) -> String: return b.text)
		found.sort()
		wanted.sort()
		t._expect(found == wanted, "dots: level %d %s" % [number, found])


func test_run_buttons(t: SceneTree) -> void:
	_open(24)
	_screen.set_running(true, false)
	var row: Array = ["계속", "한 단계", "끝까지", "처음으로"].map(_button)
	t._expect(not null in row and row.map(func(b: Button) -> bool: return b.disabled) == [true, false, false, false], "running: the four buttons")
	t._expect(_button("지도").disabled and _button("move()").disabled and not _screen.code.editable, "running: no cards, no other level, no typing")
	t._expect(_problems().is_empty(), "running: nothing overlaps or is cut %s" % [_problems()])
	_screen.set_running(true, true)
	t._expect(not _button("계속").disabled, "stepping: 계속 can be pressed")
	_screen.set_running(false, false)
	row = ["실행", "한 단계", "빨리", "처음으로"].map(_button)
	t._expect(not null in row and row.all(func(b: Button) -> bool: return not b.disabled) and _screen.code.editable, "stopped: the four buttons")


func test_counts(t: SceneTree) -> void:
	_open(24, 0, 0b010)
	_screen.set_counts(8, 20, 0, 3, [], 6)
	var now: Array = _screen.star_lines()
	t._expect(now == [["부탁 해결", "아직", false, false], ["코드 8줄 이하", "지금 8줄", true, false], ["실행 65번 이하", "지금 20번", false, false]],
			"stars: goals and numbers %s" % [now])
	_screen.set_counts(9, 66, 0, 3, [], 6)
	now = _screen.star_lines()
	t._expect(now[1] == ["코드 8줄 이하", "지금 9줄", true, true] and now[2] == ["실행 65번 이하", "지금 66번", false, true], "stars: over the goal %s" % [now])
	_screen.set_stars(Levels.star_goals(Levels.ALL[_index(24)]), 0b111)
	t._expect(_screen.star_lines()[0][1] == "해결했어요" and _screen.star_lines()[2][2], "stars: earned")
	_open(3)
	_screen.set_counts(11, 13, 0, 1, [], 0)
	now = _screen.star_lines()
	t._expect(now[2] == ["명령 12번 이하", "지금 13번", false, true], "stars: commands %s" % [now[2]])


func test_meter(t: SceneTree) -> void:
	_open(24)
	_screen.set_counts(8, 20, 1, 3, ["apple", "corn"], 6)
	var meter := _screen.meter()
	t._expect(meter.path_text() == "확인할 길 2 / 3" and meter.squares() == [false, true, false], "meter: maps")
	t._expect(meter.item_text() == "주운 물건 2 / 6" and meter.pictures() == ["apple", "corn", "", "", "", ""], "meter: things %s" % [meter.pictures()])
	t._expect(meter.get_tooltip(Vector2(20, 12)) == "같은 코드로 모든 길을 통과해야 해요.", "meter: what the squares mean")
	_open(21)
	t._expect(meter.squares().size() == 4 and meter.item_text() == "", "meter: four maps, nothing to pick up")
	_open(3)
	t._expect(meter.squares().is_empty() and meter.path_text() == "" and meter.get_tooltip(Vector2(20, 12)) == "", "meter: one map")
	var many := 0
	for index in Levels.ALL.size():
		for map in Levels.maps(Levels.ALL[index]).size():
			_world.load_level(Levels.for_map(Levels.ALL[index], map))
			if _world.apple_total > 8:
				many += 1
				_screen.show_level(index, Levels.star_goals(Levels.ALL[index], map, 1), 0)
				_screen.set_counts(1, 0, map, 3, ["apple", "apple"], _world.apple_total)
				if not meter.pictures().is_empty() or not meter.kinds_text().begins_with("사과 2/"):
					t._expect(false, "meter: kinds %d.%d %s" % [Levels.number(index), map, meter.kinds_text()])
	t._expect(many == 9, "meter: %d maps count by kind" % many)


func test_signals(t: SceneTree) -> void:
	_open(24)
	var heard: Array = []
	for name in ["run_pressed", "step_pressed", "fast_pressed", "reset_pressed", "list_pressed", "mute_pressed", "hint_pressed", "book_pressed", "code_changed"]:
		_screen.connect(name, func() -> void: heard.append(name))
	_screen.speed_changed.connect(func(value: float) -> void: heard.append(value))
	for text in ["실행", "한 단계", "빨리", "처음으로", "지도", "힌트", "명령 책"]:
		_button(text).pressed.emit()
	t._expect(heard == ["run_pressed", "step_pressed", "fast_pressed", "reset_pressed", "list_pressed", "hint_pressed", "book_pressed"], "signals: %s" % [heard])
	heard.clear()
	_screen.speed = 10.0
	t._expect(heard == [10.0] and _screen.speed == 10.0, "signals: speed %s" % [heard])
	_screen.speed = 1.0
	heard.clear()
	_screen.code.text = "move()"
	await t.process_frame
	t._expect(heard.is_empty(), "signals: a text put in by the game is no change %s" % [heard])
	_screen.code.insert("pick()", false)
	await t.process_frame
	t._expect(heard == ["code_changed"], "signals: code %s" % [heard])


func test_log(t: SceneTree) -> void:
	_open(24)
	await t.process_frame
	var code := _screen.code
	_screen.log_line("print: [b]a[/b] [color=red]", "value")
	t._expect(code.log_text() == "print: [b]a[/b] [color=red]" and _screen.values.history_text().ends_with("print: [b]a[/b] [color=red]"),
			"log: tags stay letters -> %s" % code.log_text())
	var full: float = code.edit.size.y
	t._expect(code.log_height() == 40.0, "log: one line")
	_screen.log_line("2번째 줄: not at_goal() → 참", "true")
	t._expect(code.log_text() == "2번째 줄: not at_goal() → 참", "log: a condition -> %s" % code.log_text())
	_screen.log_line("긴 글 ".repeat(60), "value")
	t._expect(code.log_height() == 40.0, "log: a long value stays on one line")
	_screen.log_line("3번째 줄: 이름이 잘못됐어요. 가까운 이름을 찾아보세요. ".repeat(2), "error")
	t._expect(code.log_height() > 40.0 and is_equal_approx(code.edit.size.y + code.log_height(), full + 40.0), "log: an error takes more lines")
	_screen.log_line("오류가 아주 길어요. ".repeat(60), "error")
	t._expect(code.log_height() == 40.0 + 2 * CodePanel.LOG_LINE, "log: three lines at most -> %.0f" % code.log_height())
	_screen.log_line("앞줄\n뒷줄", "value")
	t._expect(code.log_height() == 40.0 and not "\n" in code.log_text(), "log: line breaks do not count")
	_screen.log_line("아주 긴 값 ".repeat(300) + "x".repeat(300), "value")
	var tip: PackedStringArray = code._log.tooltip_text.split("\n")
	t._expect(tip.size() > 1 and tip.size() <= 9 and Array(tip).all(func(line: String) -> bool: return line.length() <= 42),
			"log: the tooltip has short lines, and not many: %d" % tip.size())
	for kind in ["info", "value", "true", "false", "warn", "error", "ok"]:
		_screen.log_line(kind, kind)
	t._expect(_screen.values.history_text().ends_with("info\nvalue\ntrue\nfalse\nwarn\nerror\nok"), "log: every kind")


# --- Request --------------------------------------------------------------------


func test_request(t: SceneTree) -> void:
	var request := _screen.request
	_open(24)
	t._expect(request.speaker() == "시장 상인 올가" and request.face == "olga_idle", "request: who %s" % request.face)
	t._expect(request.shown_text().contains("종류별로 몇 개인지 딕셔너리에") and _button("부탁 보기") == null, "request: the text")
	request.say("힌트 1/3", "[code]count = {}[/code] 는 빈 딕셔너리예요.", "talk")
	await t.process_frame
	t._expect(request.shown_text() == "count = {} 는 빈 딕셔너리예요." and request.tag_text() == "힌트 1/3", "request: a hint -> %s" % request.shown_text())
	t._expect(request.face == "olga_talk" and _screen.stage.villager.kind == "talk", "request: the villager talks too")
	t._expect(_problems().is_empty(), "request: a hint covers nothing %s" % [_problems()])
	_button("부탁 보기").pressed.emit()
	t._expect(request.tag_text() == "" and request.face == "olga_idle" and request.shown_text().begins_with("길에 사과"), "request: back again")
	_screen.stage.villager.mood("happy")
	t._expect(request.face == "olga_happy", "request: the face follows the villager")
	_open(3)
	t._expect(request.face == "granny_idle", "request: another villager -> %s" % request.face)
	_open(13)
	t._expect(request.face == "" and request.face_rect().size == Vector2.ZERO and request.text_left() < 680.0, "request: no picture, no hole")
	t._expect(request.banned_text() == "못 쓰는 것: at_goal(), is_blocked()", "request: banned -> %s" % request.banned_text())
	_open(22)
	t._expect(request.banned_text().contains("외 ") and _problems().is_empty(), "request: many banned -> %s" % request.banned_text())
	request.say("다시 볼까요", "다시 해 봐요.", "worry")
	t._expect(request.banned_text() == "", "request: a message has no banned line")


func test_intro(t: SceneTree) -> void:
	# Reading time formula: clampf(plain_letters * 0.09, 1.8, 4.5).
	t._expect(is_equal_approx(RequestPanel.reading_time("짧아요."), 1.8), "intro: short reading time clamps to 1.8")
	t._expect(is_equal_approx(RequestPanel.reading_time("[code]move()[/code] " + "가".repeat(23)), 30 * 0.09),
			"intro: reading time ignores tags -> %.2f" % RequestPanel.reading_time("[code]move()[/code] " + "가".repeat(23)))
	t._expect(is_equal_approx(RequestPanel.reading_time("가".repeat(80)), 4.5), "intro: long reading time clamps to 4.5")

	var request := _screen.request
	var edit := _screen.code.edit
	var finished := [0]
	var on_done := func() -> void: finished[0] += 1
	request.intro_finished.connect(on_done)

	_open(3)
	var lines: Array = Dialogue.for_level(_index(3))["intro"]
	request.play_intro(_index(3))
	await t.process_frame
	t._expect(request.in_intro() and request.shown_text() == lines[0], "intro: plays first line -> %s" % request.shown_text())
	t._expect(request.face == "granny_talk" and _screen.stage.villager.kind == "talk", "intro: villager talks")
	t._expect(request.tag_text() == "" and not request._back.visible and request.banned_text() == "", "intro: no tag, no back button, no banned line")

	# Space in the editor types a space and does not skip the intro.
	_screen.code.text = "a"
	edit.grab_focus()
	edit.set_caret_line(0)
	edit.set_caret_column(1)
	_key(t, KEY_SPACE, 32)
	await t.process_frame
	t._expect(request.in_intro() and request.shown_text() == lines[0] and _screen.code.text == "a ",
			"intro: Space in editor types space and keeps intro -> %s" % [_screen.code.text])

	# Space without editor focus advances one line at a time.
	edit.release_focus()
	_key(t, KEY_SPACE, 32)
	await t.process_frame
	t._expect(request.in_intro() and request.shown_text() == lines[1] and finished[0] == 0,
			"intro: Space advances to second line -> %s" % request.shown_text())
	_key(t, KEY_SPACE, 32)
	await t.process_frame
	t._expect(not request.in_intro() and request.face == "granny_idle" and finished[0] == 1,
			"intro: second Space finishes intro")
	t._expect(request.shown_text().contains("방향을 바꾸며"), "intro: request shown after intro")

	# Clicking the request panel advances one line at a time without stealing editor focus.
	finished[0] = 0
	edit.grab_focus()
	request.play_intro(_index(3))
	await t.process_frame
	_press(t, request.global_position + Vector2(200, 50))
	await t.process_frame
	t._expect(request.in_intro() and request.shown_text() == lines[1] and edit.has_focus(),
			"intro: click advances to line 2 and keeps editor focus")
	_press(t, request.global_position + Vector2(200, 50))
	await t.process_frame
	t._expect(not request.in_intro() and finished[0] == 1 and edit.has_focus(),
			"intro: second click finishes intro and keeps editor focus")

	# skip_intro() jumps straight to the request and emits intro_finished.
	finished[0] = 0
	request.play_intro(_index(3))
	request.skip_intro()
	t._expect(not request.in_intro() and finished[0] == 1 and request.face == "granny_idle", "intro: skip_intro finishes immediately")

	# Timer advances line 1 -> line 2 -> request -> intro_finished, and say() leaves no leftover timer.
	var old_scale := Engine.time_scale
	Engine.time_scale = 8.0
	finished[0] = 0
	request.play_intro(_index(3))
	await t.create_timer(RequestPanel.reading_time(lines[0]) + 0.1).timeout
	t._expect(request.in_intro() and request.shown_text() == lines[1] and finished[0] == 0,
			"intro: timer advances to second line -> %s" % request.shown_text())
	await t.create_timer(RequestPanel.reading_time(lines[1]) + 0.1).timeout
	t._expect(not request.in_intro() and finished[0] == 1 and request.face == "granny_idle",
			"intro: timer finishes intro to request")

	# say() during intro ends it without emitting intro_finished, and nothing overwrites it later.
	finished[0] = 0
	request.play_intro(_index(3))
	request.say("힌트 1/3", "힌트 글이에요.", "talk")
	await t.create_timer(RequestPanel.reading_time(lines[0]) + 0.2).timeout
	t._expect(not request.in_intro() and finished[0] == 0 and request.tag_text() == "힌트 1/3" and request.shown_text() == "힌트 글이에요.",
			"intro: say() stops intro cleanly without intro_finished or later overwrite")
	Engine.time_scale = old_scale

	# Every intro line of all 46 levels fits inside four lines of the request box with highlighting.
	var over: Array = []
	for index in Levels.ALL.size():
		request.show_request(index)
		request.play_intro(index)
		for line: String in Dialogue.LEVELS[index]["intro"]:
			if request._text.get_line_count() > RequestPanel.LINES or request._text.scroll_active:
				over.append("%d:%s" % [Levels.number(index), line])
			request._advance_intro()
	t._expect(over.is_empty(), "intro: all 46 levels fit in four lines %s" % [over])
	request.intro_finished.disconnect(on_done)


func test_first_step(t: SceneTree) -> void:
	# Table: [solved, running, starter, outcome, expected]
	var cases: Array = [
		[true, false, true, "", ""],
		[true, false, false, "", ""],
		[true, false, false, "short", ""],
		[true, true, false, "", ""],
		[false, true, true, "", ""],
		[false, true, false, "", ""],
		[false, true, false, "short", ""],
		[false, true, false, "other", ""],
		[false, false, true, "", "눌러서 한 줄 더 넣어요."],
		[false, false, true, "other", "눌러서 한 줄 더 넣어요."],
		[false, false, true, "short", "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?"],
		[false, false, false, "", "이제 [실행]을 눌러요."],
		[false, false, false, "short", "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?"],
		[false, false, false, "other", ""],
	]
	for c: Array in cases:
		var got := LevelScreen.first_step(c[0], c[1], c[2], c[3])
		t._expect(got == c[4], "first_step(%s, %s, %s, %s) -> %s" % [c[0], c[1], c[2], c[3], [got]])

	t._expect(CardPanel.NOTE_SIZE == 17, "first_step: note font size is 17 px")
	t._expect(Paper.contrast(Paper.TEAL, Paper.PAPER) >= 4.5, "first_step: teal note contrast >= 4.5")

	_open(1)
	await t.process_frame
	_screen.set_first_step(false, true, "")
	t._expect(_screen.cards.note == "눌러서 한 줄 더 넣어요." and not _screen._run.pulsing, "first_step: level 1 initial note, no pulse")
	var wide := Paper.font("body").get_string_size("다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?", HORIZONTAL_ALIGNMENT_LEFT, -1, CardPanel.NOTE_SIZE).x
	t._expect(wide <= CardPanel.WIDTH, "first_step: longest note fits width (%.0f <= %.0f)" % [wide, CardPanel.WIDTH])
	_screen.set_first_step(false, false, "")
	t._expect(_screen.cards.note == "이제 [실행]을 눌러요." and _screen._run.pulsing, "first_step: pulse turns on with run prompt")
	var ring: Rect2 = _screen._run.pulse_rect()
	t._expect(ring.has_area() and Rect2(Vector2.ZERO, _screen.size).encloses(ring), "first_step: pulse ring inside screen %s" % ring)
	t._expect(not ring.intersects(_screen._step.get_global_rect()) and not ring.intersects(_screen.cards.get_global_rect()),
			"first_step: pulse ring clears neighbours %s" % ring)
	_screen.set_running(true, true)
	t._expect(_screen.cards.note == "" and not _screen._run.pulsing, "first_step: note and pulse clear while running/stepping")
	_screen.set_running(false, false)
	_screen.set_first_step(false, false, "short")
	t._expect(not _screen._run.pulsing and _screen.cards.note == "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?",
			"first_step: after short run note, no pulse")
	_screen.set_first_step(false, false, "other")
	t._expect(_screen.cards.note == "" and not _screen._run.pulsing, "first_step: error or stopped clears note")
	_screen.set_first_step(true, false, "")
	t._expect(_screen.cards.note == "" and not _screen._run.pulsing, "first_step: cleared on solve")

	_open(2)
	_screen.set_first_step(false, true, "")
	t._expect(_screen.cards.note == "" and not _screen._run.pulsing, "first_step: none on level 2")

	# LevelScreen.sheet_open() tracks shared sheets.
	t._expect(not _screen.sheet_open(), "sheet_open: false with no sheet")
	_screen.book.open_book(5)
	t._expect(_screen.sheet_open(), "sheet_open: true with book")
	_screen.book.close()
	t._expect(not _screen.sheet_open(), "sheet_open: false after close")


## Whatever a villager says has room above the village.
func test_messages_fit(t: SceneTree) -> void:
	var long: Array = []
	for index in Levels.ALL.size():
		var lines: Array = Dialogue.LEVELS[index]["intro"] + Dialogue.LEVELS[index]["hints"] + [Levels.ALL[index]["hint"], Dialogue.LEVELS[index]["success"]]
		for kind in ["apples", "goal", "error", "other", "report"]:
			lines.append(Dialogue.fail_line(index, kind, {"line": 20, "left": 12}))
		for kind in ["lines", "steps", "ops"]:
			lines.append(Dialogue.star_hint(index, kind))
		for line: String in lines:
			if Paper.line_count(line, RequestPanel.TEXT_WIDTH, Paper.BODY_SIZE) > 4:
				long.append(line)
	t._expect(long.is_empty(), "request: four lines are enough for every message %s" % [long])


func test_villager(t: SceneTree) -> void:
	_open(24)
	await t.process_frame
	var heard: Array = []
	_screen.hint_pressed.connect(func() -> void: heard.append(1))
	var villager := _screen.stage.villager
	var middle := villager.get_global_transform().origin - Vector2(0, villager.cell_size * 0.5)
	_press(t, middle)
	t._expect(heard.size() == 1 and _screen.stage.get_cursor_shape(middle) == Control.CURSOR_POINTING_HAND, "villager: a click asks for a hint")
	_press(t, middle + Vector2(villager.cell_size * 1.2, 0))
	t._expect(heard.size() == 1 and _screen.stage.get_cursor_shape(Vector2(700, 700)) == Control.CURSOR_ARROW, "villager: a click beside does not")
	_screen.set_running(true, false)
	_press(t, middle)
	t._expect(heard.size() == 1, "villager: not while the robot works")
	_screen.set_running(false, false)
	_open(13)
	_press(t, _screen.stage.villager.get_global_transform().origin - Vector2(0, 30))
	t._expect(heard.size() == 1, "villager: nobody there, nothing to click")


# --- Values and log -------------------------------------------------------------


func test_values(t: SceneTree) -> void:
	_open(24)
	var values := _screen.values
	t._expect(values.title == "실행 기록", "values: the log while there is nothing to remember -> %s" % values.title)
	values.show_values(_state({"item": "corn", "count": _dict({"apple": 1, "carrot": 1, "corn": 1})}))
	t._expect(values.title == "로봇이 기억하는 값", "values: %s" % values.title)
	t._expect(values.fitted() == ["item = 'corn'", "count = {'apple': 1, 'carrot': 1, 'corn': 1}"], "values: %s" % [values.fitted()])
	values.show_values(_state({"n": 2}, "walk"))
	t._expect(values.title == "walk() 안의 값" and values.fitted() == ["n = 2"], "values: in a function -> %s" % values.title)
	values.show_values(_state({}, "go"))
	t._expect(values.title == "go() 안의 값" and values.fitted().is_empty(), "values: a function without values")
	values.show_values(_state({"s": "[b]x[/b]", "x": null, "f": 0.5}))
	t._expect(values.fitted() == ["s = '[b]x[/b]'", "x = None", "f = 0.5"], "values: letters stay letters %s" % [values.fitted()])
	values.clear()
	t._expect(values.fitted().is_empty() and values.title == "실행 기록", "values: cleared")


func test_value_pictures(t: SceneTree) -> void:
	_open(24)
	var values := _screen.values
	var crop := _dict({"apple": 1, "carrot": 1, "corn": 1})
	values.show_values(_state({"item": "corn", "count": crop}))
	var things := values.pictures()
	t._expect(things.size() == 4 and things[0] == {"name": "item", "thing": "corn", "key": "", "value": ""}, "pictures: a word has no box %s" % [things.slice(0, 1)])
	t._expect(things.slice(1).map(func(p: Dictionary) -> Array: return [p["thing"], p["key"], p["value"]])
			== [["apple", "'apple'", "1"], ["carrot", "'carrot'", "1"], ["corn", "'corn'", "1"]], "pictures: a box for each entry %s" % [things.slice(1)])
	values.show_values(_state({"bag": ["apple", "apple", "corn"], "item": null}))
	things = values.pictures()
	t._expect(things.size() == 3 and things.all(func(p: Dictionary) -> bool: return p["key"] == ""), "pictures: a list, and nothing for None %s" % [things])
	values.show_values(_state({"bag": ["apple", "carrot", "corn", "apple", "carrot", "corn"]}))
	t._expect(values.pictures().size() == 6, "pictures: six")
	values.show_values(_state({"bag": ["apple", "carrot", "corn", "apple", "carrot", "corn"], "item": "corn"}))
	t._expect(values.pictures().is_empty() and values.fitted().size() == 2, "pictures: none for seven")
	values.show_values(_state({"n": 3, "name": "마르타", "pos": {"kind": "tuple", "items": [1, 2]}}))
	t._expect(values.pictures().is_empty() and values.fitted()[2] == "pos = (1, 2)", "pictures: none for other values")
	var texts := {}
	for i in 5:
		texts["long_name_%d" % i] = "corn"
	values.show_values(_state(texts))
	t._expect(values.pictures().is_empty() and values.fitted().size() == 5, "pictures: none when a line is too short")
	values.show_values(_state({"prices": _dict({"apple": 3000, "carrot": 2.5})}))
	t._expect(values.pictures().map(func(p: Dictionary) -> String: return p["value"]) == ["3000", "2.5"], "pictures: prices")
	values.show_values(_state({"notes": _dict({"apple": "아주 긴 이야기예요", "corn": 1})}))
	t._expect(values.fitted().size() == 1 and _inside(values), "pictures: a long value")
	values.clear()


## Everything written is inside the strip and beside the button.
func _inside(values: ValueStrip) -> bool:
	var room := Rect2(0, 0, values.log_button_left(), values.size.y).grow(0.5)
	return values.line_rects().all(func(r: Rect2) -> bool: return room.encloses(r))


func test_long_values(t: SceneTree) -> void:
	_open(24)
	await t.process_frame
	var values := _screen.values
	var twenty := range(20).map(func(i: int) -> String: return ["apple", "carrot", "corn"][i % 3])
	values.show_values(_state({"a": twenty, "b": twenty, "c": twenty}))
	t._expect(values.line_count() <= 3 and values.fitted().size() == 3 and values.fitted()[0].contains("… 20개]") and _inside(values),
			"long: lists are shortened first %s" % [values.fitted()])
	var words := range(20).map(func(i: int) -> String: return "%d번째 손님이 두고 간 아주 긴 쪽지예요" % i)
	values.show_values(_state({"a": words, "b": words, "c": words}))
	t._expect(values.line_count() <= 3 and RegEx.create_from_string("^외 \\d+개$").search(values.fitted()[-1]) != null and _inside(values),
			"long: then values are folded away %s" % [values.fitted()])
	# The ones that changed last stay.
	var many := {}
	for i in 60:
		many["number_%d" % i] = i
	values.show_values(_state(many))
	many["number_0"] = -1
	values.show_values(_state(many))
	var shown := values.fitted()
	t._expect(shown[0] == "number_0 = -1" and shown[-1] == "외 %d개" % (61 - shown.size()) and values.line_count() == 3 and _inside(values),
			"long: the newest stay, in their order %s in %d lines %s" % [shown, values.line_count(), values.line_rects().slice(-3)])
	_button(shown[-1]).pressed.emit()
	t._expect(values.all_text().contains("number_30 = 30") and values.all_text().contains("number_59 = 59"), "long: a press shows all")
	values.show_values(_state({"a": "가".repeat(500), "deep": [[[["x".repeat(60)]]]], "사과": 1}))
	t._expect(values.line_count() <= 3 and _inside(values), "long: a long text %s" % [values.fitted()])
	for name: String in ["n".repeat(300), "가".repeat(300)]:
		for value: Variant in [5, words, "가".repeat(500)]:
			for others: Dictionary in [{}, {"a": words, "b": words}]:
				var all := others.duplicate()
				all[name] = value
				values.clear()
				values.show_values(_state(all))
				t._expect(values.line_count() <= 3 and _inside(values) and values.fitted()[0].begins_with(name.substr(0, 9)) and values.fitted()[0].contains("… = "),
						"long: a name of 300 letters, %d other values" % others.size())
	# What is too far back to be written still is the newest in the sheet.
	many["list"] = range(20)
	values.show_values(_state(many))
	many["list"] = range(19) + [777]
	values.show_values(_state(many))
	_button(values.fitted()[-1]).pressed.emit()
	t._expect(values.all_text().contains("18, 777]"), "long: the sheet has the values of now")
	var big := range(9999)
	var best := INF  # the other rounds may have waited for the PC
	for i in 20:
		big[0] = i
		var start := Time.get_ticks_usec()
		values.show_values(_state({"a": big, "b": [big, big, big], "i": i}))
		best = minf(best, (Time.get_ticks_usec() - start) / 1000.0)
	t._expect(best < 8.0, "long: a huge list takes %.1f ms" % best)
	values.clear()


func test_marker(t: SceneTree) -> void:
	_open(24)
	var values := _screen.values
	await t.process_frame
	await t.process_frame  # the timer would count the time of the check before
	var drawn: Array = []
	var note := func() -> void: drawn.append(values.marked())
	values._view.draw.connect(note)
	values.show_values(_state({"n": 1, "item": "corn"}))
	await t.create_timer(ValueStrip.MARK_SECONDS + 0.1).timeout
	await t.process_frame
	values._view.draw.disconnect(note)
	t._expect(values.marked().is_empty(), "%s: gone after a while" % MARK)
	t._expect(drawn.size() > 1 and drawn[-1].is_empty(), "%s: drawn once more without it %s" % [MARK, drawn.slice(-1)])
	values.show_values(_state({"n": 2, "item": "corn"}))
	t._expect(values.marked() == ["n"], "%s: only what changed %s" % [MARK, values.marked()])
	values.show_values(_state({"n": 2, "item": "corn"}))
	t._expect(values.marked() == ["n"], "%s: stays while nothing else happens" % MARK)
	values.show_values(_state({"k": 1}, "walk"))
	values.show_values(_state({"n": 2, "item": "corn"}))
	t._expect(not "item" in values.marked(), "%s: coming back from a function changes nothing" % MARK)
	values.clear()


func test_history(t: SceneTree) -> void:
	_open(24)
	var values := _screen.values
	_screen.log_line("첫 줄", "info")
	values.show_values(_state({"n": 1}))
	t._expect(not values.shows_log(), "log: the values come first")
	_button("실행 기록").pressed.emit()
	t._expect(values.shows_log() and values.title == "실행 기록" and values.history_text().ends_with("첫 줄"), "log: a press shows it all")
	values.show_values(_state({"n": 2}))
	t._expect(values.shows_log(), "log: it stays")
	var start := Time.get_ticks_msec()
	for i in 5000:
		_screen.log_line("줄 %d" % i, "value")
	await t.process_frame
	var spent := Time.get_ticks_msec() - start
	t._expect(spent < 10000 and values.history_text().ends_with("줄 4999"), "log: 5000 lines in %d ms" % spent)
	_button("값 보기").pressed.emit()
	t._expect(not values.shows_log() and values.fitted() == ["n = 2"], "log: back to the values")
	_open(3)
	t._expect(values.history_text() == "" and _screen.code.log_text() == "", "log: a new level starts empty")


func test_level_list(t: SceneTree) -> void:
	var progress := Progress.new("user://test_screen/", true)
	progress.always_open.assign([2, 5])
	var list := LevelList.new()
	list.hide()
	t.root.add_child(list)
	await t.process_frame
	var chosen: Array = []
	list.level_chosen.connect(func(index: int) -> void: chosen.append(index))
	list.open([2, 5, 23], progress)
	var rows := _pressables(list).filter(func(b: Button) -> bool: return b.text != "닫기")
	t._expect(rows.map(func(b: Button) -> String: return b.text) == ["3. 모퉁이 돌기", "6. 사과가 있을 때만", "24. 바구니 세기"], "list: names")
	t._expect(rows.map(func(b: Button) -> bool: return b.disabled) == [false, false, true], "list: locked levels cannot be chosen")
	rows[1].pressed.emit()
	t._expect(chosen == [5] and not list.visible, "list: %s" % [chosen])
	progress.open_all = true
	list.open(Levels.order(), progress)
	await t.process_frame
	t._expect(_pressables(list).size() == Levels.ALL.size() + 1, "list: all levels")
	var bar := list._scroll.get_v_scroll_bar()
	t._expect(bar.visible and bar.size.x >= 6, "list: a bar shows there is more (%s)" % bar.size.x)
	_press(t, Vector2(1500, 850))
	t._expect(not list.visible and chosen == [5], "list: a click beside it closes it")
	list.queue_free()
	t._expect(not DirAccess.dir_exists_absolute("user://test_screen/"), "list: nothing was written")


func test_contrast(t: SceneTree) -> void:
	var pairs := {"line number": [CodePanel.RUN_LINE_NO, Paper.RUN_LINE], "code on error": [Paper.CODE_TEXT, CodePanel.ERROR_LINE],
			"error number": [CodePanel.RUN_LINE_NO, CodePanel.ERROR_LINE], "comment": [CodePanel.COMMENT, Paper.CODE_BG],
			"true": CodePanel.RESULT[true], "false": CodePanel.RESULT[false],
			"over the goal": [Paper.CORAL, Paper.PAPER], "meaning": [Paper.INK, Paper.PAPER], "meaning hint": [Paper.SOFT, Paper.PAPER],
			"value on marker": [Paper.VALUE, Paper.MARKER], "on the run button": [Color.WHITE, Color("#1FA19A")]}
	for kind in CommandCards.KINDS:
		pairs[kind + " running"] = [Paper.CODE_KIND[kind], Paper.RUN_LINE]
		pairs[kind + " on error"] = [Paper.CODE_KIND[kind], CodePanel.ERROR_LINE]
	for kind in CodePanel.LOG_COLORS:
		pairs["log " + kind] = [CodePanel.LOG_COLORS[kind], Paper.CODE_BG]
		pairs["history " + kind] = [ValueStrip.LOG_COLORS[kind], Paper.PAPER]
	# A selected part is read on the selection color, whatever the color of its words.
	var selected := Paper.CODE_BG.blend(Paper.theme().get_color("selection_color", "CodeEdit"))
	for kind in CommandCards.KINDS:
		pairs[kind + " selected"] = [Paper.CODE_KIND[kind], selected]
	pairs["code selected"] = [Paper.CODE_TEXT, selected]
	pairs["comment selected"] = [CodePanel.COMMENT, selected]
	t._expect(Paper.contrast(selected, Paper.CODE_BG) >= 1.3, "contrast: the selection shows %.2f" % Paper.contrast(selected, Paper.CODE_BG))
	for pair in pairs:
		var ratio := Paper.contrast(pairs[pair][0], pairs[pair][1])
		if pair == "on the run button":
			t._expect(ratio >= 3.0, "contrast: %s %.1f (big letters)" % [pair, ratio])
		else:
			t._expect(ratio >= 4.5, "contrast: %s %.1f" % [pair, ratio])
