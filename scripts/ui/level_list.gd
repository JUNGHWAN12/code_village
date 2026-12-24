class_name LevelList
extends Control
## The list of levels under the button 지도, until the chapter map takes its place.

signal level_chosen(index: int)

const CORNER := Vector2(28, 84)
const ROW := 42.0
const WIDTH := 420.0
const HEAD := 46.0
const FOOT := 60.0  # free below the sheet

var _sheet := PaperSheet.new()
var _title := Label.new()
var _close := PaperButton.new("닫기")
var _scroll := ScrollContainer.new()
var _rows := VBoxContainer.new()
var _current: Button  # the row of the level opened last


func _init() -> void:
	theme = Paper.theme()
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)  # nothing behind it can be pressed
	_title.text = "레벨 목록"
	_title.add_theme_font_override("font", Paper.font("title"))
	_title.add_theme_font_size_override("font_size", 22)
	_close.add_theme_font_size_override("font_size", 16)
	_close.pressed.connect(_sheet.close)
	_sheet.beside = self
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.add_theme_constant_override("separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	for part: Control in [_title, _close, _scroll]:
		_sheet.add_child(part)
	add_child(_sheet)
	_sheet.closed.connect(hide)
	resized.connect(_lay_out)


## `numbers` are indexes in Levels.ALL, in the order of the list. The marker is on the level opened last.
func open(numbers: Array, progress: Progress) -> void:
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	_current = null
	for index: int in numbers:
		var row := Row.new(index, progress)
		row.pressed.connect(_choose.bind(index))
		_rows.add_child(row)
		if index == progress.last_level():
			_current = row
	show()
	_sheet.open()
	_lay_out()
	(_current if _current != null else _close).grab_focus()
	_scroll_to_current.call_deferred()


## The rows have their places only now. Opened again in the same frame, the list has other ones.
func _scroll_to_current() -> void:
	if _current != null:
		_scroll.ensure_control_visible(_current)


func close() -> void:
	_sheet.close()


func sheet() -> PaperSheet:
	return _sheet


## No key gets to the screen behind the list. Esc has been taken by the sheet already.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey and event.pressed):
		return
	var buttons: Array = _rows.get_children().filter(func(row: Button) -> bool: return not row.disabled) + [_close]
	var at := buttons.find(get_viewport().gui_get_focus_owner())
	if at >= 0 and event.is_action("ui_accept", true):
		return  # for the button that has the focus
	var back: bool = event.keycode in [KEY_UP, KEY_BACKTAB] or (event.keycode == KEY_TAB and event.shift_pressed)
	if back or event.keycode in [KEY_TAB, KEY_DOWN]:
		buttons[posmod(at + (-1 if back else 1), buttons.size())].grab_focus()
	get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	_sheet.close()
	level_chosen.emit(index)


func _lay_out() -> void:
	var rows := _rows.get_child_count() * (ROW + 6) - 6 + 4
	var height := minf(HEAD + rows + PaperSheet.EDGE * 2, size.y - CORNER.y - FOOT)
	_sheet.position = CORNER
	_sheet.size = Vector2(WIDTH, height)
	_title.position = Vector2(PaperSheet.EDGE + 4, PaperSheet.EDGE)
	_close.position = Vector2(WIDTH - PaperSheet.EDGE - 64, PaperSheet.EDGE)
	_close.size = Vector2(64, 32)
	_scroll.position = Vector2(PaperSheet.EDGE, PaperSheet.EDGE + HEAD)
	_scroll.size = Vector2(WIDTH - PaperSheet.EDGE * 2, height - HEAD - PaperSheet.EDGE * 2)


## One level: number and name, and its stars or a lock.
class Row:
	extends PaperButton

	const STAR := 24.0

	var _mask: int

	func _init(index: int, progress: Progress) -> void:
		super(Levels.title(index))
		disabled = not progress.unlocked(index)
		_mask = progress.star_mask(index)
		fill = Paper.MARKER if index == progress.last_level() else Color.TRANSPARENT
		centered = false
		custom_minimum_size.y = ROW
		if disabled:
			tooltip_text = "앞 레벨을 먼저 풀면 열려요"

	func _draw() -> void:
		var top := (size.y - STAR) / 2.0
		if disabled:
			draw_texture_rect(PaperButton.drawing("lock", 22), Rect2(size.x - 34, top + 1, 22, 22), false, Color(1, 1, 1, 0.7))
			return
		for i in 3:
			var star := PaperButton.drawing("star_won" if _mask & (1 << i) else "star", int(STAR))
			draw_texture_rect(star, Rect2(size.x - 12 - (3 - i) * (STAR + 2), top, STAR, STAR), false)
