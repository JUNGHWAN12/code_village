class_name RunButton
extends Button
## The one button that looks like a toy (the level screen's [▶ 실행]/[▶ 계속] and the result card's
## [▶ 다음 레벨]). Wider sizes stretch smoothly across the flat middle of the pill.

const PICTURE := "button_run"
const RUN_CELL := 84.0  # scale of the picture of the run button
const TEXT_SIZE := 23
const CUT_LEFT := 120.0
const CUT_RIGHT := 263.0
const PULSE_PERIOD := 1.2
const PULSE_GROW := 9.0

var pulsing: bool = false:
	set(value):
		if pulsing == value:
			return
		pulsing = value
		_pulse_phase = 0.0
		set_process(pulsing)
		queue_redraw()

var _text_size: int = TEXT_SIZE
var _ring := StyleBoxFlat.new()
var _pulse_phase: float = 0.0
var _pulse_box := StyleBoxFlat.new()


func _init(text_: String = "", text_size: int = TEXT_SIZE) -> void:
	text = text_
	_text_size = text_size
	flat = true
	_ring.draw_center = false
	_ring.border_color = Paper.TEAL
	_ring.set_border_width_all(2)
	_ring.set_corner_radius_all(18)
	_pulse_box.draw_center = false
	_pulse_box.set_border_width_all(3)
	set_process(false)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# The words are drawn here, on the picture.
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	add_theme_font_size_override("font_size", _text_size)


func _process(delta: float) -> void:
	if not pulsing:
		set_process(false)
		return
	_pulse_phase = fposmod(_pulse_phase + delta / PULSE_PERIOD, 1.0)
	queue_redraw()


## Maximum global rectangle reached by the pulsing ring, or empty while inactive.
func pulse_rect() -> Rect2:
	if not pulsing:
		return Rect2()
	var outer := Rect2(Vector2(-2, -1), size + Vector2(4, 8)).grow(PULSE_GROW)
	return Rect2(global_position + outer.position, outer.size)


func _gui_input(event: InputEvent) -> void:
	# Ctrl+Enter is the global run shortcut, never a button click on a focused RunButton.
	if event is InputEventKey and event.ctrl_pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		accept_event()


func _draw() -> void:
	var info := Sprites.info(PICTURE)
	var scale_: float = RUN_CELL / info["cell"]
	var box: Rect2 = info["box"]
	var foot: Vector2 = Vector2(0, 2) + (info["foot"] - box.position) * scale_
	var tint := Color.WHITE
	if disabled:
		tint = Color(1, 1, 1, 0.4)
	elif get_draw_mode() == DRAW_PRESSED:
		tint = Color(0.9, 0.93, 0.93)
		foot.y += 2
	elif is_hovered():
		tint = Color(1.07, 1.07, 1.07)
	var tex := Sprites.kept(PICTURE)
	var extra := maxf(0.0, size.x - box.size.x * scale_)
	if extra <= 0.5:
		draw_texture_rect(tex, Sprites.rect(PICTURE, foot, RUN_CELL), false, tint)
	else:
		var origin: Vector2 = foot - info["foot"] * scale_
		var src_w: float = info["w"]
		var src_h: float = info["h"]
		var h := src_h * scale_
		var left_w := CUT_LEFT * scale_
		var mid_w := (CUT_RIGHT - CUT_LEFT) * scale_ + extra
		var right_w := (src_w - CUT_RIGHT) * scale_
		draw_texture_rect_region(tex, Rect2(origin.x, origin.y, left_w, h), Rect2(0.0, 0.0, CUT_LEFT, src_h), tint)
		draw_texture_rect_region(tex, Rect2(origin.x + left_w, origin.y, mid_w, h), Rect2(CUT_LEFT, 0.0, CUT_RIGHT - CUT_LEFT, src_h), tint)
		draw_texture_rect_region(tex, Rect2(origin.x + left_w + mid_w, origin.y, right_w, h), Rect2(CUT_RIGHT, 0.0, src_w - CUT_RIGHT, src_h), tint)
		foot.x += extra / 2.0
	if pulsing and not disabled:
		var eased := 1.0 - pow(1.0 - _pulse_phase, 2.0)
		var ring_rect := Rect2(Vector2(-2, -1), size + Vector2(4, 8)).grow(eased * PULSE_GROW)
		_pulse_box.border_color = Color(Paper.TEAL, (1.0 - _pulse_phase) * 0.85)
		_pulse_box.set_corner_radius_all(int(roundf(18.0 + eased * PULSE_GROW * 0.5)))
		draw_style_box(_pulse_box, ring_rect)
	if has_focus():
		draw_style_box(_ring, Rect2(Vector2(-4, -2), size + Vector2(8, 10)))
	var font := Paper.font("title")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_size).x
	var ink := Color(Paper.INK, 0.75) if disabled else Color.WHITE
	var icon_size := 24 if _text_size >= TEXT_SIZE else 22
	var icon_span := 31.0 if _text_size >= TEXT_SIZE else 29.0
	var icon_x := -3.0 if _text_size >= TEXT_SIZE else 0.0
	var at := foot + Vector2(-(wide + icon_span) / 2.0, 0)
	draw_texture_rect(PaperButton.drawing("play", icon_size), Rect2(at + Vector2(icon_x, -icon_size / 2.0), Vector2(icon_size, icon_size)), false, ink)
	var line := at + Vector2(icon_span, (font.get_ascent(_text_size) - font.get_descent(_text_size)) / 2.0)
	if not disabled:
		draw_string(font, line + Vector2(0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_size, Color(0, 0.27, 0.26, 0.55))
	draw_string(font, line, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_size, ink)
