class_name CommandPage
extends Control
## One page shared by the new-command card and the book.

const WIDTH := 640.0
const NOTE_WIDTH := 520.0
const LINE := 32.0

var skin: Color = RobotView.COLOR
var _card := {}
var _tip := Paper.label(18)
var _note := Paper.label(18)
var _board := DemoBoard.new()
var _values := ValueView.new()
var _again := PaperButton.new("다시 보기", "back")
var _tag_width := 0.0
var _box: Rect2
var _code_style := Paper.theme().get_stylebox("normal", "CodeEdit") as StyleBoxFlat
var _lines := PackedStringArray()
var _line := -1
var _output := ""
var _log_top := 0.0
var _autoplay := false


func _init() -> void:
	theme = Paper.theme()
	for child: Control in [_tip, _note, _board, _values, _again]:
		add_child(child)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_again.focus_mode = Control.FOCUS_NONE
	_again.size = Vector2(108, 38)
	_again.pressed.connect(_play)
	_board.line_changed.connect(_on_line)
	_board.values_changed.connect(_values.show_values)
	_board.printed.connect(_on_print)
	_board.finished.connect(_on_finished)
	_values.arranged.connect(queue_redraw)


func _ready() -> void:
	if _autoplay:
		_play()


func _exit_tree() -> void:
	stop()
	request_ready()  # a new command can be queued while the page is away


func show_command(card: Dictionary, playing: bool) -> void:
	stop()
	_card = card
	var example := CommandHelp.page(label())
	_board.skin = skin
	_board.show_example(label())
	_values.clear()
	_values.visible = not example.get("ends", {}).is_empty()
	_output = ""
	_lines = String(example.get("code", "")).split("\n")
	_layout(example)
	_again.visible = not example.is_empty()
	if playing and not example.is_empty():
		if is_inside_tree():
			_play()
		else:
			_autoplay = true


func label() -> String:
	return _card.get("label", "")


func height() -> float:
	return size.y


func replay_button() -> PaperButton:
	return _again


func stop() -> void:
	_autoplay = false
	_board.stop()
	_on_finished()
	_on_line(-1)


func _play() -> void:
	_autoplay = false
	_again.disabled = true
	_values.clear()
	_output = ""
	_board.play()


func _on_finished() -> void:
	_again.disabled = false


func _on_line(line: int) -> void:
	_line = line
	queue_redraw()


func _on_print(text: String) -> void:
	_output = text
	queue_redraw()


func _layout(example: Dictionary) -> void:
	_tag_width = Paper.font("code_bold").get_string_size(label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 24
	var left := _tag_width + 16
	var next := Paper.line_count(_card.tip, WIDTH - left, 18) > 1
	_tip.position = Vector2(0, 42) if next else Vector2(left, 6)
	_tip.size = Vector2(WIDTH if next else WIDTH - left, 24)
	_tip.text = Paper.rich(_card.tip, _tip.size.x)
	var top := 80.0 if next else 50.0
	_note.visible = not example.is_empty()
	if example.is_empty():
		_box = Rect2()
		size = Vector2(WIDTH, top)
		queue_redraw()
		return
	var high := maxf(_board.path_height(), maxf(128, _lines.size() * LINE + 32))
	_box = Rect2(0, top, 330 if _board.visible else WIDTH, high)
	_board.position = Vector2(350, top)
	_board.size = Vector2(290, high)
	top += high
	if _values.visible:
		top += 6
		_values.position = Vector2(0, top)
		top += ValueView.HEIGHT
	if example.has("prints"):
		_log_top = top
		top += 32
	top += 6
	var note: String = example.get("note", "")
	var note_height := Paper.line_count(note, NOTE_WIDTH, 18) * 28
	var last := maxf(40, note_height)
	_note.position = Vector2(0, top + (last - note_height) / 2.0 + 2)
	_note.size = Vector2(NOTE_WIDTH, note_height)
	_note.text = Paper.rich(note, NOTE_WIDTH)
	_again.position = Vector2(WIDTH - _again.size.x - 2, top + (last - _again.size.y) / 2.0)
	size = Vector2(WIDTH, top + last + 6)
	queue_redraw()


func _draw() -> void:
	if _card.is_empty():
		return
	draw_rect(Rect2(0, 0, _tag_width, 36), Paper.CARD_KIND[_card.kind])
	draw_string(Paper.font("code_bold"), Vector2(12, 26), label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Paper.INK)
	if not _box.has_area():
		return
	draw_style_box(_code_style, _box)
	for i in _lines.size():
		var y := _box.position.y + 16 + i * LINE
		if i == _line:
			draw_rect(Rect2(0, y, _box.size.x, LINE), Paper.RUN_LINE)
			draw_rect(Rect2(0, y, 4, LINE), Paper.RUN_EDGE)
		draw_string(Paper.font("code"), Vector2(16, y + 23), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Paper.CODE_TEXT)
	if _values.visible and _values.hidden_count() > 0:
		var at := _values.position + _values.rest_spot() + Vector2(0, 18)
		draw_string(Paper.font("body"), at, "외 %d개" % _values.hidden_count(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Paper.SOFT)
	if _output != "":
		draw_string(Paper.font("code"), Vector2(0, _log_top + 22), "기록: " + _output, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Paper.INK)
