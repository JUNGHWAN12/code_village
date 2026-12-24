class_name ValueStrip
extends Control
## The values the robot remembers (ValueView) with a title, or in their place the whole log: at a press, or by
## itself while there is nothing to remember.

const HEIGHT := ValueView.HEIGHT
const LEFT := 120.0  # the title is left of it
const BUTTON := Vector2(88, 46)
const NAME_LETTERS := 12  # of a function in the title
const MARK_SECONDS := ValueView.MARK_SECONDS

const LOG_SIZE := 17
const LOG_KEPT := 5000
const LOG_LETTERS := 2000  # of one entry
const LOG_COLORS: Dictionary = {
	"info": Paper.SOFT, "value": Paper.INK, "true": Paper.TEAL, "false": Paper.CORAL,
	"warn": Paper.VALUE, "error": Paper.CORAL, "ok": Paper.TEAL,
}

## What stands at the left: "로봇이 기억하는 값", "walk() 안의 값" or "실행 기록".
var title: String

var _view := ValueView.new()
var _has_values: bool = false  # since clear()
var _log_wanted: bool = false  # the player asked for the log

var _log: Array[Dictionary] = []  # {"text", "kind"}
var _written: int = 0  # entries that are in _history
var _title := Control.new()
var _button := PaperButton.new("실행 기록")
var _rest := PaperButton.new()
var _history := RichTextLabel.new()
var _sheet := PaperSheet.new()  # all values
var _all := RichTextLabel.new()


func _init() -> void:
	theme = Paper.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(904, HEIGHT)
	_view.arranged.connect(_on_arranged)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.draw.connect(_draw_title)
	_button.add_theme_font_size_override("font_size", 16)
	_button.pressed.connect(func() -> void:
		_log_wanted = not shows_log()
		_show_page())
	_rest.thin = true
	_rest.add_theme_font_size_override("font_size", 16)
	_rest.pressed.connect(_open_all)
	for text: RichTextLabel in [_history, _all]:
		text.add_theme_font_override("normal_font", Paper.font("code"))
		text.add_theme_font_size_override("normal_font_size", LOG_SIZE)
		text.language = Paper.LANGUAGE
		text.selection_enabled = true
		text.scroll_following = text == _history
	_sheet.add_child(_all)
	_sheet.opener = _rest
	for part: Control in [_view, _title, _button, _rest, _history, _sheet]:
		add_child(part)
	resized.connect(_lay_out)
	tree_entered.connect(_lay_out)  # a size set before is not told by `resized`
	clear()
	_lay_out()


# --- Values ---------------------------------------------------------------------


## CodeInterpreter.visible_values(). May come in every frame: nothing happens while the values stay the same.
func show_values(state: Dictionary) -> void:
	_view.show_values(state)


## Nothing remembered, for the start of a run. The log stays.
func clear() -> void:
	_has_values = false
	_log_wanted = false
	_view.clear()


## The values as written, and "외 2개" for those that had no room.
func fitted() -> Array[String]:
	return _view.fitted()


## Names with the marker: the values that changed a moment ago.
func marked() -> Array[String]:
	return _view.marked()


## The things above the text, as ValueView.pictures() tells them.
func pictures() -> Array:
	return _view.pictures()


func line_count() -> int:
	return _view.line_count()


## Where the pieces of text are.
func line_rects() -> Array:
	var out: Array = _view.line_rects().map(func(r: Rect2) -> Rect2: return Rect2(_view.position + r.position, r.size))
	if _rest.visible:
		out.append(Rect2(_rest.position, _rest.size))
	return out


func log_button_left() -> float:
	return size.x - BUTTON.x


# --- Log ------------------------------------------------------------------------


## One more entry. `kind` is one of LOG_COLORS.
func add_log(text: String, kind: String) -> void:
	_log.append({"text": text if text.length() <= LOG_LETTERS else text.substr(0, LOG_LETTERS) + "…", "kind": kind})
	if _log.size() > LOG_KEPT * 1.2:
		_log = _log.slice(-LOG_KEPT)
		_history.clear()
		_written = 0
	if shows_log():
		_write_log.call_deferred()


func clear_log() -> void:
	_log.clear()
	_history.clear()
	_written = 0


func shows_log() -> bool:
	return _log_wanted or not _has_values


func history_text() -> String:
	return "\n".join(_log.map(func(entry: Dictionary) -> String: return entry["text"]))


## Adds what came since the last time, so that many entries in one frame are one piece of work.
func _write_log() -> void:
	for entry: Dictionary in _log.slice(_written):
		if _written > 0:
			_history.newline()
		_history.push_color(LOG_COLORS[entry["kind"]])
		_history.add_text(entry["text"])
		_history.pop()
		_written += 1


func _show_page() -> void:
	var log_page := shows_log()
	if log_page:
		title = "실행 기록"
		_write_log()
	elif _view.scope == "":
		title = "로봇이 기억하는 값"
	else:
		title = "%s() 안의 값" % _view.scope
	_view.visible = not log_page
	_history.visible = log_page
	_button.text = "값 보기" if log_page else "실행 기록"
	_button.visible = _has_values or not log_page  # with nothing to remember there is only the log
	_rest.visible = _view.hidden_count() > 0 and not log_page
	_title.queue_redraw()


func _open_all() -> void:
	if _sheet.visible:
		_sheet.close()
		return
	_all.clear()
	for one: Array in _view.all_values():
		if _all.get_parsed_text() != "":
			_all.newline()
		_all.add_text("%s = " % one[0])
		_all.push_color(Paper.VALUE)
		_all.add_text(one[1])
		_all.pop()
	_sheet.size = Vector2(log_button_left() - LEFT + 2 * PaperSheet.EDGE, 260)
	_sheet.position = Vector2(LEFT - PaperSheet.EDGE, -_sheet.size.y - 6)
	_all.position = Vector2.ONE * PaperSheet.EDGE
	_all.size = _sheet.size - 2 * _all.position
	_sheet.open()


func all_sheet() -> PaperSheet:
	return _sheet


## The text of the sheet with all values.
func all_text() -> String:
	return _all.get_parsed_text() if _sheet.visible else ""


# --- Layout ---------------------------------------------------------------------


func _lay_out() -> void:
	_title.size = Vector2(LEFT, ValueView.WRITING)
	_button.position = Vector2(log_button_left(), 18)
	_button.size = BUTTON
	_history.position = Vector2(LEFT, 8)
	_history.size = Vector2(log_button_left() - LEFT - 10, ValueView.WRITING - 8)
	_view.position = Vector2(LEFT, 0)
	_view.size = Vector2(log_button_left() - LEFT, HEIGHT)
	_view.arrange()  # also when its size stayed


## The values are arranged anew: the sheet is out of date, and the button for the rest moves.
func _on_arranged() -> void:
	_has_values = _has_values or not _view.is_empty()
	_sheet.close()
	var hidden := _view.hidden_count()
	if hidden > 0:
		_rest.text = "외 %d개" % hidden
		_rest.size = Vector2(ValueView.ALL_WIDTH - 10, 24)
		_rest.position = _view.position + _view.rest_spot()
	_show_page()


# --- Drawing --------------------------------------------------------------------


func _draw_title() -> void:
	var font := Paper.font("title")
	var lines: PackedStringArray = ["실행", "기록"]
	if not shows_log():
		lines = ["로봇이", "기억하는 값"]
		if _view.scope != "":
			# The name is the player's, so it is written like code.
			var name := _view.scope + "()"
			if name.length() > NAME_LETTERS:
				name = _view.scope.substr(0, NAME_LETTERS - 3) + "…()"
			_title.draw_string(Paper.font("code_bold"), Vector2(0, 32), name, HORIZONTAL_ALIGNMENT_LEFT, LEFT - 8, 17, Paper.INK)
			lines = ["", "안의 값"]
	for i in 2:
		_title.draw_string(font, Vector2(0, 32 + i * 24), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Paper.INK)
