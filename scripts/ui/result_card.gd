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
const VILLAGER_TOP := 190.0
const FACE_SIZE := Vector2(96, 100)
const NAME_SIZE := 16
const BODY_SIZE := 17
const BODY_LINE := 26.0
const BUTTON_SIZE := 18
const AGAIN_WIDTH := 124.0
const LIST_WIDTH := 96.0
const BUTTON_HEIGHT := 52.0
const NEXT_SIZE := Vector2(178, 64)
const ENTER_WAIT := 0.6  # seconds after opening during which Enter is ignored
const SCREEN_MARGIN := 12.0

var next_index: int = -1

var _index: int = -1
var _goals: Array[Dictionary] = []
var _mask: int = 0
var _lines: int = 0
var _count: int = 0
var _face: String = ""
var _texture: Texture2D
var _picked: bool = false  # closed by choosing an action or by the game, not dismissed to replay
var _enter_at: int = 0
var _enter_down: bool = false  # tracked while hidden too, so a held Enter from starting the run is caught
var _wait_release: bool = false

var _title := Label.new()
var _stars := Control.new()
var _speaker := Label.new()
var _words := Paper.label(BODY_SIZE)
var _again := PaperButton.new("다시 하기", "back", 18)
var _list := PaperButton.new("지도", "map", 20)
var _next := NextButton.new("다음 레벨")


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


## {"index": int, "goals": Array[Dictionary], "mask": int (this run), "lines": int, "count": int,
##  "tips": Array[String], "next": int (-1 = none), "all_done": bool}
func open_result(result: Dictionary) -> void:
	_index = int(result.get("index", 0))
	_goals = []
	for goal: Dictionary in result.get("goals", []):
		_goals.append(goal)
	_mask = int(result.get("mask", 0))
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
	_words.text = Paper.rich(body, text_width, BODY_SIZE)
	var line_count := Paper.line_count(body, text_width, BODY_SIZE) if body != "" else 0

	_next.visible = next_index >= 0
	_lay_out(text_left, text_width, line_count)

	_enter_at = Time.get_ticks_msec() + int(ENTER_WAIT * 1000.0)
	_wait_release = _enter_down or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)
	open()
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


func smallest_font_size() -> int:
	var low := mini(TITLE_SIZE, mini(STAR_FONT, mini(COUNT_FONT, mini(NAME_SIZE, mini(BODY_SIZE, BUTTON_SIZE)))))
	low = mini(low, NextButton.TEXT_SIZE)
	for item in ["normal_font_size", "bold_font_size", "mono_font_size"]:
		low = mini(low, _words.get_theme_font_size(item))
	return low


# --- Input ----------------------------------------------------------------------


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
	if event.is_action_pressed("ui_accept", true):
		var blocked := event.is_echo() or _wait_release or Time.get_ticks_msec() < _enter_at
		if event is InputEventKey and (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			blocked = true
		if blocked:
			get_viewport().set_input_as_handled()
			return
		if _next.visible and _next.has_focus():
			get_viewport().set_input_as_handled()
			_on_next_pressed()
		return
	if event is InputEventMouseButton and event.pressed:
		var at: Vector2 = make_input_local(event).position
		if not Rect2(Vector2.ZERO, size).has_point(at):
			close()
			# Swallow clicks on the village side so dismissing the card never triggers the villager.
			if get_parent() is LevelScreen and event.position.x >= LevelScreen.FOLD_LINE:
				get_viewport().set_input_as_handled()
			return
	super(event)


func _on_list_pressed() -> void:
	dismiss()
	list_pressed.emit()


func _on_next_pressed() -> void:
	dismiss()
	next_pressed.emit()


# --- Layout and drawing ---------------------------------------------------------


func _lay_out(text_left: float, text_width: float, line_count: int) -> void:
	var dialogue_top := VILLAGER_TOP + 26.0
	var body_h := line_count * BODY_LINE
	var villager_bottom := maxf(VILLAGER_TOP + (FACE_SIZE.y + 4.0 if _texture != null else 0.0), dialogue_top + body_h)
	var buttons_top := maxf(HEIGHT - PAD_BOTTOM - NEXT_SIZE.y, villager_bottom + 18.0)
	var card_h := buttons_top + NEXT_SIZE.y + PAD_BOTTOM

	size = Vector2(WIDTH, card_h)
	_title.position = Vector2(PAD_X, PAD_TOP)
	_title.size = Vector2(WIDTH - PAD_X * 2, 34)
	_stars.position = Vector2(PAD_X, STAR_TOP)
	_stars.size = Vector2(WIDTH - PAD_X * 2, STAR_ROW * 3)
	_speaker.position = Vector2(text_left, VILLAGER_TOP)
	_speaker.size = Vector2(text_width, 22)
	_words.position = Vector2(text_left, dialogue_top)
	_words.size = Vector2(text_width, maxf(BODY_LINE, body_h + 4.0))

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
	var rule_y := STAR_TOP + STAR_ROW * 3 + 6.0
	draw_polyline([Vector2(PAD_X, rule_y), Vector2(WIDTH * 0.5, rule_y - 0.6), Vector2(WIDTH - PAD_X, rule_y + 0.4)],
			Color(Paper.PENCIL, 0.3), 1.1, true)
	if _texture != null:
		var face_rect := Rect2(Vector2(PAD_X, VILLAGER_TOP), FACE_SIZE)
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


## Same 3D toy look as the run button, stretched cleanly across its flat middle to fit "다음 레벨".
class NextButton:
	extends Button

	const PICTURE := "button_run"
	const RUN_CELL := 84.0
	const TEXT_SIZE := 21
	const CUT_LEFT := 120.0
	const CUT_RIGHT := 263.0

	var _ring := StyleBoxFlat.new()

	func _init(text_: String = "") -> void:
		text = text_
		flat = true
		_ring.draw_center = false
		_ring.border_color = Paper.TEAL
		_ring.set_border_width_all(2)
		_ring.set_corner_radius_all(18)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
			add_theme_color_override(state, Color.TRANSPARENT)
		add_theme_font_size_override("font_size", TEXT_SIZE)

	func _draw() -> void:
		var info := Sprites.info(PICTURE)
		var scale_: float = RUN_CELL / info["cell"]
		var box: Rect2 = info["box"]
		var origin := Vector2(0.0, 2.0) - box.position * scale_
		var tint := Color.WHITE
		if disabled:
			tint = Color(1, 1, 1, 0.4)
		elif get_draw_mode() == DRAW_PRESSED:
			tint = Color(0.9, 0.93, 0.93)
			origin.y += 2.0
		elif is_hovered():
			tint = Color(1.07, 1.07, 1.07)
		var tex := Sprites.kept(PICTURE)
		var extra := maxf(0.0, size.x - box.size.x * scale_)
		var src_w: float = info["w"]
		var src_h: float = info["h"]
		var h := src_h * scale_
		var left_w := CUT_LEFT * scale_
		var mid_w := (CUT_RIGHT - CUT_LEFT) * scale_ + extra
		var right_w := (src_w - CUT_RIGHT) * scale_
		draw_texture_rect_region(tex, Rect2(origin.x, origin.y, left_w, h), Rect2(0.0, 0.0, CUT_LEFT, src_h), tint)
		draw_texture_rect_region(tex, Rect2(origin.x + left_w, origin.y, mid_w, h), Rect2(CUT_LEFT, 0.0, CUT_RIGHT - CUT_LEFT, src_h), tint)
		draw_texture_rect_region(tex, Rect2(origin.x + left_w + mid_w, origin.y, right_w, h), Rect2(CUT_RIGHT, 0.0, src_w - CUT_RIGHT, src_h), tint)
		if has_focus():
			draw_style_box(_ring, Rect2(Vector2(-4, -2), size + Vector2(8, 10)))
		var font := Paper.font("title")
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		var icon_size := 22
		var gap := 7.0
		var center := Vector2(size.x / 2.0, origin.y + info["foot"].y * scale_)
		var at := center + Vector2(-(wide + icon_size + gap) / 2.0, 0.0)
		var ink := Color(Paper.INK, 0.75) if disabled else Color.WHITE
		draw_texture_rect(PaperButton.drawing("play", icon_size), Rect2(at + Vector2(0, -icon_size / 2.0), Vector2(icon_size, icon_size)), false, ink)
		var line := at + Vector2(icon_size + gap, (font.get_ascent(TEXT_SIZE) - font.get_descent(TEXT_SIZE)) / 2.0)
		if not disabled:
			draw_string(font, line + Vector2(0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color(0, 0.27, 0.26, 0.55))
		draw_string(font, line, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, ink)
