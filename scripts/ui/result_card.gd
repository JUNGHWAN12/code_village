class_name ResultCard
extends PaperSheet
## The result card shown over the village after a solved level: title, star rows, villager's
## happy face with success and missed-star words, and buttons [다시 하기], [지도], [▶ 다음 레벨].

signal again_pressed
signal list_pressed
signal next_pressed

const WIDTH := 560.0
const HEIGHT := 400.0
const PAD_X := 28.0
const PAD_TOP := 24.0
const PAD_BOTTOM := 22.0
const TITLE_SIZE := 28
const STAR_TOP := 70.0
const STAR_ROW := 34.0
const STAR_ICON := 28
const STAR_FONT := 19
const COUNT_FONT := 17
const KEPT_ROW := 30.0
const KEPT_ICON := 22
const KEPT_FONT := 17
const VILLAGER_TOP := 190.0
const FACE_SIZE := Vector2(96, 100)
const NAME_SIZE := 16
const BODY_SIZE := 17
const BODY_LINE := 27.0
const BUTTON_SIZE := 18
const AGAIN_WIDTH := 124.0
const LIST_WIDTH := 96.0
const BUTTON_HEIGHT := 52.0
const NEXT_SIZE := Vector2(178, 64)
const NEXT_FONT := 21
const ENTER_WAIT := 0.6  # seconds after opening during which Enter and run hotkeys are ignored
const SCREEN_MARGIN := 12.0

var next_index: int = -1

var _index: int = -1
var _goals: Array[Dictionary] = []
var _mask: int = 0
var _kept: int = 0
var _lines: int = 0
var _count: int = 0
var _villager_top: float = VILLAGER_TOP
var _face: String = ""
var _texture: Texture2D
var _picked: bool = false  # closed by choosing an action or by the game, not dismissed to replay
var _guard_left: float = 0.0
var _enter_down: bool = false  # tracked while hidden too, so a held Enter from starting the run is caught
var _wait_release: bool = false

var _title := Label.new()
var _stars := Control.new()
var _speaker := Label.new()
var _words := Paper.label(BODY_SIZE)
var _again := PaperButton.new("다시 하기", "back", 18)
var _list := PaperButton.new("지도", "map", 20)
var _next := RunButton.new("다음 레벨", NEXT_FONT)


func _init() -> void:
	super()
	theme = Paper.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(WIDTH, HEIGHT)
	_title.add_theme_font_override("font", Paper.font("title"))
	_title.add_theme_font_size_override("font_size", TITLE_SIZE)
	_title.add_theme_color_override("font_color", Paper.INK)
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	_speaker.add_theme_font_override("font", Paper.font("title"))
	_speaker.add_theme_font_size_override("font_size", NAME_SIZE)
	_speaker.add_theme_color_override("font_color", Paper.SOFT)
	_words.fit_content = false
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: PaperButton in [_again, _list]:
		button.add_theme_font_size_override("font_size", BUTTON_SIZE)
	_again.add_theme_constant_override("h_separation", 6)
	_again.pressed.connect(close)
	_list.pressed.connect(_on_list_pressed)
	_next.pressed.connect(_on_next_pressed)
	for part: Control in [_title, _stars, _speaker, _words, _again, _list, _next]:
		add_child(part)
	set_process(false)


## Next level after `index` in play order among `levels`, or -1 when there is none.
static func next_in(index: int, levels: Array) -> int:
	var order := Levels.order()
	var at := order.find(index)
	if at < 0:
		return -1
	for i in range(at + 1, order.size()):
		if order[i] in levels:
			return order[i]
	return -1


## {"index": int, "goals": Array[Dictionary], "mask": int (this run), "kept": int (saved after run),
##  "lines": int, "count": int, "tips": Array[String], "next": int (-1 = none), "all_done": bool}
func open_result(result: Dictionary) -> void:
	_index = int(result.get("index", 0))
	_goals = []
	for goal: Dictionary in result.get("goals", []):
		_goals.append(goal)
	_mask = int(result.get("mask", 0))
	_kept = int(result.get("kept", _mask))
	_lines = int(result.get("lines", 0))
	_count = int(result.get("count", 0))
	next_index = int(result.get("next", -1))

	_title.text = "모든 레벨 완료!" if bool(result.get("all_done", false)) else "레벨 클리어!"
	var who := String(Dialogue.for_level(_index).get("who", ""))
	_speaker.text = String(Dialogue.speaker(_index).get("name", ""))
	var picture := "%s_happy" % who
	_face = picture if not Sprites.info(picture).is_empty() else ""
	_texture = Sprites.kept(_face) if _face != "" else null

	var parts: Array[String] = []
	var success := String(Dialogue.for_level(_index).get("success", ""))
	if success != "":
		parts.append(success)
	for tip in result.get("tips", []):
		var text := String(tip)
		if text != "":
			parts.append(text)
	var body := "\n".join(parts)
	var text_left := PAD_X + FACE_SIZE.x + 14.0 if _texture != null else PAD_X
	var text_width := WIDTH - PAD_X - text_left
	_words.size.x = text_width
	_words.text = Paper.rich(body, text_width, BODY_SIZE)
	var line_count := Paper.line_count(body, text_width, BODY_SIZE) if body != "" else 0

	_next.visible = next_index >= 0
	_wire_focus()
	_lay_out(text_left, text_width, line_count, body != "")

	_guard_left = ENTER_WAIT
	_wait_release = _enter_down or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)
	open()
	set_process(true)
	if _next.visible:
		_next.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if focused != null:
			focused.release_focus()
	_stars.queue_redraw()
	queue_redraw()


## [[text, number now, earned], ...], one entry per star goal.
func star_rows() -> Array:
	var out: Array = []
	for i in _goals.size():
		var won := _mask & (1 << i) != 0
		var now := ""
		match String(_goals[i]["kind"]):
			"lines":
				now = "지금 %d줄" % _lines
			"steps", "ops":
				now = "지금 %d번" % _count
		out.append([Levels.star_text(_goals[i]), now, won])
	return out


func has_kept_row() -> bool:
	return _kept != _mask


## [earned_0, earned_1, earned_2] in goal order when kept differs from this run, else [].
func kept_stars() -> Array[bool]:
	if _kept == _mask:
		return []
	var out: Array[bool] = []
	for i in _goals.size():
		out.append((_kept & (1 << i)) != 0)
	return out


## True while the 0.6 s post-open guard is still active (blocks Enter and run hotkeys).
func guarding() -> bool:
	return visible and _guard_left > 0.0


func _process(delta: float) -> void:
	if not visible:
		set_process(false)
		return
	_guard_left = maxf(0.0, _guard_left - delta)
	if _guard_left <= 0.0:
		set_process(false)


## Closes the card silently (e.g. when a new level opens or a new run starts), without resetting.
func dismiss() -> void:
	_picked = true
	super.close()
	_picked = false


func close() -> void:
	var was_open := visible
	super.close()
	if was_open and not _picked:
		again_pressed.emit()


## Centers the card in `area` while keeping the whole card inside `bounds`.
func place_in(area: Rect2, bounds: Rect2) -> void:
	var at := (area.get_center() - size / 2.0).round()
	var margin := Vector2.ONE * SCREEN_MARGIN
	var top_left := bounds.position + margin
	var bottom_right := (bounds.end - size - margin).max(top_left)
	position = at.clamp(top_left, bottom_right)


# --- Queries (tests) ------------------------------------------------------------


func title_text() -> String:
	return _title.text


func shown_text() -> String:
	return Paper.plain(_words.get_parsed_text())


func face_name() -> String:
	return _face


func has_next_button() -> bool:
	return _next.visible


func next_button_focused() -> bool:
	return _next.visible and _next.has_focus()


func press_again() -> void:
	_again.pressed.emit()


func press_list() -> void:
	_list.pressed.emit()


func press_next() -> void:
	if _next.visible:
		_next.pressed.emit()


func visible_buttons() -> Array[Button]:
	var out: Array[Button] = [_again, _list]
	if _next.visible:
		out.append(_next)
	return out


# --- Input and focus ------------------------------------------------------------


func _wire_focus() -> void:
	var buttons := visible_buttons()
	for i in buttons.size():
		var prev_path := buttons[i].get_path_to(buttons[(i - 1 + buttons.size()) % buttons.size()])
		var next_path := buttons[i].get_path_to(buttons[(i + 1) % buttons.size()])
		buttons[i].focus_previous = prev_path
		buttons[i].focus_neighbor_left = prev_path
		buttons[i].focus_neighbor_top = prev_path
		buttons[i].focus_next = next_path
		buttons[i].focus_neighbor_right = next_path
		buttons[i].focus_neighbor_bottom = next_path


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_enter_down = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if not event.pressed:
			_enter_down = false
			_wait_release = false
		else:
			_enter_down = true
	if not is_visible_in_tree():
		return

	# Keep keyboard focus cycling strictly within the open card's visible buttons.
	var step := _focus_step(event)
	if step != 0:
		_cycle_focus(step)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_accept", true):
		var is_ctrl_enter: bool = event is InputEventKey and event.ctrl_pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]
		if is_ctrl_enter:
			# Guarded or held Ctrl+Enter does nothing; a fresh Ctrl+Enter after 0.6 s reaches main._input.
			if event.is_echo() or _wait_release or guarding():
				get_viewport().set_input_as_handled()
			return
		var blocked := event.is_echo() or _wait_release or guarding()
		if event is InputEventKey and (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			blocked = true
		if blocked:
			get_viewport().set_input_as_handled()
			return
		if _next.visible and _next.has_focus():
			get_viewport().set_input_as_handled()
			_on_next_pressed()
			return
		var focused := get_viewport().gui_get_focus_owner()
		if not focused in visible_buttons():
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return
		var at: Vector2 = make_input_local(event).position
		if Rect2(Vector2.ZERO, size).has_point(at):
			return
		if get_parent() is LevelScreen:
			var screen := get_parent() as LevelScreen
			var pos: Vector2 = screen.make_input_local(event).position
			if pos.x < LevelScreen.FOLD_LINE:
				dismiss()
			elif pos.y >= screen.stage.area.position.y and pos.y < screen.values.position.y:
				close()
				get_viewport().set_input_as_handled()
		else:
			close()
		return

	super(event)


static func _focus_step(event: InputEvent) -> int:
	if not (event is InputEventKey and event.pressed):
		return 0
	var key := event as InputEventKey
	if key.keycode == KEY_BACKTAB or (key.keycode == KEY_TAB and key.shift_pressed):
		return -1
	if key.keycode == KEY_TAB:
		return 1
	if key.keycode in [KEY_LEFT, KEY_UP]:
		return -1
	if key.keycode in [KEY_RIGHT, KEY_DOWN]:
		return 1
	return 0


func _cycle_focus(step: int) -> void:
	var buttons := visible_buttons()
	var owner := get_viewport().gui_get_focus_owner()
	var at := buttons.find(owner)
	if at < 0:
		buttons[0 if step > 0 else buttons.size() - 1].grab_focus()
	else:
		buttons[posmod(at + step, buttons.size())].grab_focus()


func _on_list_pressed() -> void:
	dismiss()
	list_pressed.emit()


func _on_next_pressed() -> void:
	dismiss()
	next_pressed.emit()


# --- Layout and drawing ---------------------------------------------------------


func _lay_out(text_left: float, text_width: float, line_count: int, has_body: bool) -> void:
	var kept_h := (KEPT_ROW + 4.0) if has_kept_row() else 0.0
	_villager_top = VILLAGER_TOP + kept_h
	var dialogue_top := _villager_top + 26.0
	var content_h := float(_words.get_content_height()) if has_body else 0.0
	var body_h := maxf(line_count * BODY_LINE, content_h)
	var words_h := maxf(BODY_LINE, ceilf(body_h) + 2.0)
	var villager_bottom := maxf(_villager_top + (FACE_SIZE.y + 4.0 if _texture != null else 0.0), dialogue_top + words_h)
	var buttons_top := maxf(HEIGHT - PAD_BOTTOM - NEXT_SIZE.y, villager_bottom + 18.0)
	var card_h := buttons_top + NEXT_SIZE.y + PAD_BOTTOM

	size = Vector2(WIDTH, card_h)
	_title.position = Vector2(PAD_X, PAD_TOP)
	_title.size = Vector2(WIDTH - PAD_X * 2, 34)
	_stars.position = Vector2(PAD_X, STAR_TOP)
	_stars.size = Vector2(WIDTH - PAD_X * 2, STAR_ROW * 3 + kept_h)
	_speaker.position = Vector2(text_left, _villager_top)
	_speaker.size = Vector2(text_width, 22)
	_words.position = Vector2(text_left, dialogue_top)
	_words.size = Vector2(text_width, words_h)

	var side_y := buttons_top + (NEXT_SIZE.y - BUTTON_HEIGHT) / 2.0
	_again.position = Vector2(PAD_X, side_y)
	_again.size = Vector2(AGAIN_WIDTH, BUTTON_HEIGHT)
	_list.position = Vector2(PAD_X + AGAIN_WIDTH + 12.0, side_y)
	_list.size = Vector2(LIST_WIDTH, BUTTON_HEIGHT)
	_next.position = Vector2(WIDTH - PAD_X - NEXT_SIZE.x, buttons_top)
	_next.size = NEXT_SIZE


func _draw() -> void:
	super()
	# Subtle pencil rule between stars and the villager's message.
	var rule_y := _villager_top - 12.0
	draw_polyline([Vector2(PAD_X, rule_y), Vector2(WIDTH * 0.5, rule_y - 0.6), Vector2(WIDTH - PAD_X, rule_y + 0.4)],
			Color(Paper.PENCIL, 0.3), 1.1, true)
	if _texture != null:
		var face_rect := Rect2(Vector2(PAD_X, _villager_top), FACE_SIZE)
		draw_texture_rect(_texture, face_rect, false)
		var y := face_rect.end.y
		draw_polyline([Vector2(PAD_X - 2, y + 0.5), Vector2(PAD_X + FACE_SIZE.x * 0.45, y - 0.4),
				Vector2(PAD_X + FACE_SIZE.x + 2, y + 0.3)], Paper.PENCIL, 1.6, true)
		draw_polyline([Vector2(PAD_X + 3, y + 2.0), Vector2(PAD_X + FACE_SIZE.x - 3, y + 1.5)],
				Color(Paper.PENCIL, 0.4), 0.8, true)


func _draw_stars() -> void:
	var title := Paper.font("title")
	var bold := Paper.font("bold")
	var rows := star_rows()
	for i in rows.size():
		var row: Array = rows[i]
		var top := i * STAR_ROW
		var icon_y := top + (STAR_ROW - STAR_ICON) / 2.0
		_stars.draw_texture_rect(PaperButton.drawing("star_won" if row[2] else "star", STAR_ICON),
				Rect2(0, icon_y, STAR_ICON, STAR_ICON), false)
		var baseline := top + (STAR_ROW + title.get_ascent(STAR_FONT) - title.get_descent(STAR_FONT)) / 2.0
		_stars.draw_string(title, Vector2(STAR_ICON + 12.0, baseline), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, STAR_FONT, Paper.INK)
		if row[1] != "":
			var color := Paper.SOFT if row[2] else Paper.CORAL
			_stars.draw_string(bold, Vector2(0, baseline), row[1], HORIZONTAL_ALIGNMENT_RIGHT, _stars.size.x, COUNT_FONT, color)
	if has_kept_row():
		var kept := kept_stars()
		var top := rows.size() * STAR_ROW + 4.0
		var label := "지금까지 모은 별"
		var baseline := top + (KEPT_ROW + title.get_ascent(KEPT_FONT) - title.get_descent(KEPT_FONT)) / 2.0
		_stars.draw_string(title, Vector2(0, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, KEPT_FONT, Paper.SOFT)
		var x := title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, KEPT_FONT).x + 12.0
		var icon_y := top + (KEPT_ROW - KEPT_ICON) / 2.0
		for won: bool in kept:
			_stars.draw_texture_rect(PaperButton.drawing("star_won" if won else "star", KEPT_ICON),
					Rect2(x, icon_y, KEPT_ICON, KEPT_ICON), false)
			x += KEPT_ICON + 4.0
