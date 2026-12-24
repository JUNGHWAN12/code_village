class_name RequestPanel
extends Control
## The one place where the villager speaks: the request of the level, and hints and comments in its stead.

## The villager on the lawn follows the face. VillagerView.MOODS.
signal mood_changed(kind: String)
signal book_pressed
signal example_pressed
signal intro_finished

const FACE := Rect2(0, 0, 116, 122)
const TEXT_LEFT := 126.0
const TEXT_LEFT_ALONE := 4.0  # without a picture of the villager
const TEXT_TOP := 32.0
const TEXT_WIDTH := Paper.LINE_WIDTH
const LINE := 28.0
const LINES := 4  # room for a message; more only for the request itself
const TAG := 24.0

var face: String = ""  # the picture on show, "" while there is none

var _level: int
var _who: String = ""
var _mood: String = "idle"
var _message: bool = false  # something else than the request is on show
var _intro: bool = false
var _intro_paused: bool = false
var _intro_lines: Array[String] = []
var _intro_step: int = 0
var _intro_left: float = 0.0
var _texture: Texture2D
var _name := Label.new()
var _tag := Label.new()
var _back := PaperButton.new("부탁 보기")
var _example := PaperButton.new("예시 보기")
var _text := Paper.label(Paper.BODY_SIZE)
var _banned := Button.new()


func _init() -> void:
	theme = Paper.theme()
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)
	size = Vector2(TEXT_LEFT + TEXT_WIDTH, 150)
	_name.add_theme_font_override("font", Paper.font("title"))
	_name.add_theme_color_override("font_color", Paper.SOFT)
	_tag.add_theme_font_override("font", Paper.font("title"))
	_tag.add_theme_font_size_override("font_size", 16)
	_tag.add_theme_stylebox_override("normal", _marker())
	_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for button: PaperButton in [_back, _example]:
		button.thin = true
		button.add_theme_font_size_override("font_size", 16)
	_example.hide()
	_example.pressed.connect(example_pressed.emit)
	_back.pressed.connect(back_to_request)
	_text.fit_content = false  # the height comes from the number of lines
	_banned.flat = true
	_banned.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_banned.add_theme_font_override("font", Paper.font("code"))
	_banned.add_theme_font_size_override("font_size", Paper.BODY_SIZE - 1)
	_banned.add_theme_color_override("font_color", Paper.SOFT)
	_banned.tooltip_text = "이 레벨에서는 쓸 수 없는 명령이에요"
	for state in ["normal", "hover", "pressed"]:
		_banned.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_banned.pressed.connect(book_pressed.emit)
	_banned.draw.connect(_draw_banned_line)
	for part: Control in [_name, _tag, _back, _example, _text, _banned]:
		add_child(part)


## The request of a level, from the villager who asks.
func show_request(index: int) -> void:
	_stop_intro()
	_level = index
	_who = Dialogue.for_level(index).get("who", "")
	_name.text = Dialogue.speaker(index).get("name", "")
	_banned.text = banned_line(index)
	back_to_request()


## Plays every intro line of the level in order, then shows the request and emits intro_finished.
func play_intro(index: int) -> void:
	_stop_intro()
	_level = index
	_who = Dialogue.for_level(index).get("who", "")
	_name.text = Dialogue.speaker(index).get("name", "")
	_banned.text = banned_line(index)
	_intro_lines = []
	for line in Dialogue.for_level(index).get("intro", []):
		_intro_lines.append(String(line))
	if _intro_lines.is_empty():
		back_to_request()
		intro_finished.emit()
		return
	_intro = true
	_intro_step = 0
	_message = false
	_example.hide()
	_tag.text = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE if _intro_paused else Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW if _intro_paused else Control.CURSOR_POINTING_HAND
	_show_intro_line()


## Pauses or resumes the intro while a shared sheet is open over the screen.
func set_intro_paused(paused: bool) -> void:
	_intro_paused = paused
	set_process(_intro and not _intro_paused)
	if _intro:
		mouse_filter = Control.MOUSE_FILTER_IGNORE if _intro_paused else Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_ARROW if _intro_paused else Control.CURSOR_POINTING_HAND


## Jumps past any remaining intro lines straight to the request and emits intro_finished.
func skip_intro() -> void:
	if not _intro:
		return
	_stop_intro()
	back_to_request()
	intro_finished.emit()


func in_intro() -> bool:
	return _intro


static func reading_time(text: String) -> float:
	var letters := 0
	for part in Paper._parts(text):
		letters += String(part["text"]).length()
	return clampf(letters * 0.09, 1.8, 4.5)


## Something else than the request, with a tag ("힌트 1/3") above it. `mood` is one of VillagerView.MOODS.
func say(label: String, text: String, mood: String, example: bool = false) -> void:
	_stop_intro()
	_message = true
	_example.visible = example
	_tag.text = label
	_write(text)
	show_mood(mood)


func back_to_request() -> void:
	_stop_intro()
	_message = false
	_example.hide()
	_tag.text = ""
	_write(Levels.ALL[_level]["goal"])
	show_mood("idle")


func _show_intro_line() -> void:
	var line := _intro_lines[_intro_step]
	_intro_left = reading_time(line)
	_write(line)
	show_mood("talk")
	set_process(not _intro_paused)


func _advance_intro() -> void:
	if not _intro:
		return
	_intro_step += 1
	if _intro_step < _intro_lines.size():
		_show_intro_line()
	else:
		_stop_intro()
		back_to_request()
		intro_finished.emit()


func _stop_intro() -> void:
	_intro = false
	_intro_lines.clear()
	_intro_step = 0
	_intro_left = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	set_process(false)


func _process(delta: float) -> void:
	if not _intro or _intro_paused:
		set_process(false)
		return
	_intro_left -= delta
	if _intro_left <= 0.0:
		_advance_intro()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_stop_intro()


func _gui_input(event: InputEvent) -> void:
	if _intro and not _intro_paused and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_intro()
		accept_event()


func _input(event: InputEvent) -> void:
	if not _intro or _intro_paused or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE \
			and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		var focused := get_viewport().gui_get_focus_owner()
		if focused is TextEdit or focused is LineEdit:
			return
		_advance_intro()
		get_viewport().set_input_as_handled()


func show_mood(kind: String) -> void:
	var changed := kind != _mood
	_mood = kind
	var picture := "%s_%s" % [_who, kind]
	face = picture if not Sprites.info(picture).is_empty() else ""
	_texture = Sprites.kept(face) if face != "" else null
	_lay_out()
	if changed:
		mood_changed.emit(kind)


## Lines the request of a level takes, the banned commands included.
static func request_lines(index: int) -> int:
	return Paper.line_count(Levels.ALL[index]["goal"], TEXT_WIDTH, Paper.BODY_SIZE) + (1 if banned_line(index) != "" else 0)


static func banned_line(index: int) -> String:
	var measure := func(text: String) -> float:
		return Paper.font("code").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Paper.BODY_SIZE - 1).x
	return CommandCards.banned_text(Levels.ALL[index], measure, TEXT_WIDTH)


# --- What is on show ------------------------------------------------------------


func speaker() -> String:
	return _name.text


func shown_text() -> String:
	return Paper.plain(_text.get_parsed_text())


func tag_text() -> String:
	return _tag.text


func banned_text() -> String:
	return _banned.text if _banned.visible else ""


## On the screen, empty without a picture.
func face_rect() -> Rect2:
	return Rect2(global_position + FACE.position, FACE.size) if face != "" else Rect2()


func text_left() -> float:
	return global_position.x + _name.position.x


## Where the writing ends, from the top of the panel.
func text_bottom() -> float:
	return _text.position.y + (_text.size.y if not _banned.visible else _banned.position.y + _banned.size.y - _text.position.y)


# --- Layout ---------------------------------------------------------------------


func _write(text: String) -> void:
	_text.text = Paper.rich(text, TEXT_WIDTH, Paper.BODY_SIZE)
	var lines := Paper.line_count(text, TEXT_WIDTH, Paper.BODY_SIZE)
	# A message or intro line has the room of four lines; a longer one can be scrolled.
	var too_long := (_message or _intro) and lines > LINES
	_text.scroll_active = too_long
	_text.mouse_filter = Control.MOUSE_FILTER_PASS if too_long else Control.MOUSE_FILTER_IGNORE
	_text.size = Vector2(TEXT_WIDTH, LINE * (LINES if too_long else lines))
	_text.scroll_to_line(0)
	_lay_out()


func _lay_out() -> void:
	var left := TEXT_LEFT if face != "" else TEXT_LEFT_ALONE
	_name.position = Vector2(left, 2)
	_name.size = _name.get_minimum_size()
	_tag.visible = _tag.text != ""
	_tag.size = Vector2(_tag.get_minimum_size().x, TAG)
	_tag.position = Vector2(left + _name.size.x + 14, 1)
	_back.visible = _message
	_back.size = Vector2(88, 28)
	_back.position = Vector2((_tag.position.x + _tag.size.x if _tag.visible else left + _name.size.x) + 14, -1)
	_example.size = _back.size
	_example.position = _back.position + Vector2(_back.size.x + 10, 0)
	_text.position = Vector2(left, TEXT_TOP)
	_banned.visible = _banned.text != "" and not _message and not _intro
	_banned.size = Vector2(_banned.get_minimum_size().x, LINE)
	_banned.position = Vector2(left, TEXT_TOP + _text.size.y)
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	draw_texture_rect(_texture, FACE, false)
	# The edge of the table the villager stands at.
	draw_polyline([Vector2(-3, 122.5), Vector2(34, 121.6), Vector2(60, 122), Vector2(119, 121.6)], Paper.PENCIL, 1.8, true)
	draw_polyline([Vector2(3, 124), Vector2(54, 123), Vector2(113, 123.6)], Color(Paper.PENCIL, 0.45), 0.9, true)


## A pencil line under it: it can be pressed.
func _draw_banned_line() -> void:
	var y := _banned.size.y - 3
	_banned.draw_polyline([Vector2(0, y), Vector2(_banned.size.x * 0.4, y - 0.8), Vector2(_banned.size.x, y + 0.3)], Color(Paper.PENCIL, 0.7), 1.0, true)


static func _marker() -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = Paper.MARKER
	out.set_corner_radius_all(3)
	out.content_margin_left = 8
	out.content_margin_right = 8
	return out
