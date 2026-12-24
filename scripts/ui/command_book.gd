class_name CommandBook
extends PaperSheet
## A first look at one new command, or all the commands of the level on the same paper.

signal card_closed(index: int)

const HEADER := 44.0
const SIDE := 24.0
const LIST_WIDTH := 200.0
const ABOVE := 14.0

var _stage: Stage
var _code: CodePanel
var _index: int
var _card: bool
var _banned_scroll: int = 0
var _close := PaperButton.new("닫기")
var _scroll := ScrollContainer.new()
var _page := CommandPage.new()
var _list := ScrollContainer.new()
var _rows := VBoxContainer.new()
var _buttons: Dictionary[String, PaperButton] = {}
var _banned := Label.new()


func _init(stage: Stage = null, code: CodePanel = null) -> void:
	super()
	_stage = stage
	_code = code
	if stage != null:
		stage.laid_out.connect(_lay_out)
	beside = Control.new()
	beside.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(beside)
	_close.size = Vector2(72, 32)
	_close.add_theme_font_size_override("font_size", 17)
	_close.pressed.connect(close)
	add_child(_close)
	for scroll: ScrollContainer in [_list, _scroll]:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		add_child(scroll)
	_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	_list.add_child(_rows)
	_banned.add_theme_font_override("font", Paper.font("code"))
	_banned.add_theme_font_size_override("font_size", 16)
	_banned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(_banned)
	_page.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_page.size_flags_vertical = SIZE_SHRINK_BEGIN
	_scroll.add_child(_page)
	visibility_changed.connect(_on_visibility_changed)


func open_card(index: int) -> void:
	if CommandHelp.LEVEL_CARD.has(index):
		_show(index, CommandHelp.LEVEL_CARD[index], true)


func open_book(index: int, command: String = "") -> void:
	_show(index, command if command != "" else CommandHelp.LEVEL_CARD.get(index, ""), false)


## Follow the link under the request, even when the list is longer than the paper.
func open_banned(index: int) -> void:
	if showing() != "book" or _index != index:
		open_book(index)
	_close.grab_focus()
	_banned_scroll += 1
	_scroll_to_banned.call_deferred(_banned_scroll)


func _scroll_to_banned(token: int) -> void:
	if token != _banned_scroll or showing() != "book" or not _banned.visible or not _list.is_ancestor_of(_banned):
		return
	_list.ensure_control_visible(_banned)
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if token != _banned_scroll or showing() != "book" or not _banned.visible or not _list.is_ancestor_of(_banned):
			return
		_list.ensure_control_visible(_banned)


func showing() -> String:
	if not visible:
		return ""
	return "card" if _card else "book"


func label() -> String:
	return _page.label() if visible else ""


func _show(index: int, command: String, card: bool) -> void:
	close()
	var cards := CommandCards.for_level(Levels.ALL[index])
	if cards.is_empty():
		return
	_index = index
	_card = card
	_list.visible = not card
	_close.focus_mode = FOCUS_NONE if card else FOCUS_ALL
	_page.replay_button().focus_mode = _close.focus_mode
	if not card:
		_build_list(cards)
	open()
	for entry in cards:
		if entry.label == command:
			_select(entry)
			return
	_select(cards.front())


func _select(entry: Dictionary) -> void:
	if _stage != null:
		_page.skin = _stage.skin
	_page.custom_minimum_size = Vector2.ZERO
	_page.show_command(entry, _card)
	_page.custom_minimum_size = _page.size
	_scroll.scroll_vertical = 0
	_lay_out()
	if _card:
		_focus_code()
	else:
		for key: String in _buttons:
			_buttons[key].add_theme_font_override("font", Paper.font("code_bold" if key == entry.label else "code"))
		_buttons[entry.label].grab_focus()
		_banned_scroll += 1
		_scroll_to_selection.call_deferred(_banned_scroll)


func _scroll_to_selection(token: int) -> void:
	if token == _banned_scroll and showing() == "book" and _buttons.has(label()) and _list.is_ancestor_of(_buttons[label()]):
		_list.ensure_control_visible(_buttons[label()])


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_banned_scroll += 1
		_page.stop()
		if not visible:
			_focus_code()
			if _card:
				card_closed.emit(_index)


func _focus_code() -> void:
	if _code != null and _code.is_visible_in_tree():
		_code.edit.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and _code != null and _code.completing():
		return  # Esc belongs to the completion list first.
	if not _card and event is InputEventKey and event.pressed and event.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and is_ancestor_of(focus):
			var order := _buttons.values()
			var replay := _page.replay_button()
			if replay.visible and not replay.disabled:
				order.append(replay)
			order.append(_close)
			var back: bool = event.keycode in [KEY_UP, KEY_LEFT] or (event.keycode == KEY_TAB and event.shift_pressed)
			var next := order.find(focus) + (-1 if back else 1)
			order[posmod(next, order.size())].grab_focus()
			get_viewport().set_input_as_handled()
			return
	super(event)


func _build_list(cards: Array[Dictionary]) -> void:
	_buttons.clear()
	for row in _rows.get_children():
		if row != _banned:
			_rows.remove_child(row)
			row.queue_free()
	for kind in CommandCards.KINDS:
		var first := true
		for card in cards:
			if card.kind != kind:
				continue
			if first:
				var heading := Label.new()
				heading.text = CardPanel.KIND_NAMES[kind]
				heading.add_theme_font_override("font", Paper.font("title"))
				heading.add_theme_font_size_override("font_size", 17)
				heading.add_theme_color_override("font_color", Paper.SOFT)
				_rows.add_child(heading)
				first = false
			var button := PaperButton.new(card.label)
			button.thin = true
			button.fill = Paper.CARD_KIND[kind]
			button.add_theme_font_override("font", Paper.font("code"))
			button.add_theme_font_size_override("font_size", 16)
			button.add_theme_color_override("font_hover_color", Paper.INK)
			button.custom_minimum_size.y = 33
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var padding := button.get_theme_stylebox("normal")
			padding.content_margin_top = 4
			padding.content_margin_bottom = 4
			button.pressed.connect(_select.bind(card))
			_rows.add_child(button)
			_buttons[card.label] = button
	_rows.move_child(_banned, -1)
	var banned := PackedStringArray()
	for command: String in Levels.ALL[_index].get("banned", []):
		banned.append(command + "()")
	_banned.visible = not banned.is_empty()
	_banned.text = "못 쓰는 것: " + ", ".join(banned) if _banned.visible else ""
	_list.scroll_vertical = 0


func _lay_out() -> void:
	if not visible:
		return
	var area := _stage.area if _stage != null else LevelScreen.VILLAGE
	var rect := area
	if _card:
		rect.size = Vector2(CommandPage.WIDTH + 2 * SIDE, minf(area.size.y + ABOVE, HEADER + _page.height()))
		rect.position = Vector2(roundf(area.get_center().x - rect.size.x / 2), area.position.y - ABOVE)
		var bottom := Rect2(Vector2(rect.position.x, area.end.y - rect.size.y), rect.size)
		if _covered(bottom) < _covered(rect):
			rect = bottom
	position = rect.position
	size = rect.size
	beside.position = area.position - position
	beside.size = area.size
	_close.position = Vector2(size.x - SIDE - _close.size.x, 6)
	_list.position = Vector2(EDGE, HEADER)
	_list.size = Vector2(LIST_WIDTH, size.y - HEADER - EDGE)
	var left := SIDE if _card else LIST_WIDTH + 3 * EDGE
	_scroll.position = Vector2(left, HEADER)
	_scroll.size = Vector2(CommandPage.WIDTH + SIDE - 2, size.y - HEADER - (0 if _card else EDGE))
	queue_redraw()


func _covered(rect: Rect2) -> int:
	if _stage == null or _stage.plan.is_empty():
		return 0
	var plan := _stage.plan
	var tile := Vector2(1, StageLayout.TILT) * float(plan.cell)
	var count := 0
	for cell: Vector2i in plan.path:
		if rect.intersects(Rect2(StageLayout.point(plan, cell) - tile / 2, tile)):
			count += 1
	return count


func _draw() -> void:
	super()
	var title := Paper.font("title")
	var words := "새 명령" if _card else "명령 책"
	var left := SIDE if _card else EDGE
	var width := title.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_rect(Rect2(left, 10, width + 16, 25), Paper.MARKER)
	draw_string(title, Vector2(left + 8, 30), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Paper.INK)
