class_name CardPanel
extends Control
## The command cards of a level under the editor. Folded, only the names of the four kinds are left, and a
## name opens its cards on a sheet over the editor.

signal picked(snippet: String, inline: bool, slot: String)
signal folded_changed
signal book_pressed

const WIDTH := 592.0
const CARD := 33.0
const ROW := 42.0
const ROWS := 4  # more start folded
const TEXT_SIZE := 16
const KIND_NAMES: Dictionary = {
	CommandCards.COMMAND: "명령", CommandCards.CHECK: "확인", CommandCards.FLOW: "흐름", CommandCards.VALUE: "값",
}

var folded: bool = false:
	set(value):
		if value != folded:
			folded = value
			_build()
			folded_changed.emit()
## Nothing can be picked while a program runs.
var disabled: bool = false:
	set(value):
		disabled = value
		_sheet.close()
		for button in _cards:
			button.disabled = value
## Without it there is no button 명령 책.
var has_book: bool = true:
	set(value):
		has_book = value
		_book.visible = value

var _level_cards: Array[Dictionary] = []
var _cards: Array[PaperButton] = []  # the cards, or the names of the kinds
var _sheet := PaperSheet.new()  # the cards of one kind
var _book := PaperButton.new("명령 책", "book", 19)
var _fold := PaperButton.new()


func _init() -> void:
	theme = Paper.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH, ROWS * ROW - (ROW - CARD))
	for button: PaperButton in [_book, _fold]:
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_constant_override("h_separation", 6)
		add_child(button)
	_place(_fold, Rect2(WIDTH - 84, 0, 84, CARD))
	_place(_book, Rect2(WIDTH - 84 - 8 - 104, 0, 104, CARD))
	_book.tooltip_text = "이 레벨에서 쓰는 명령을 모아 봐요"
	_book.pressed.connect(book_pressed.emit)
	_fold.pressed.connect(func() -> void: folded = not folded)
	add_child(_sheet)


## The cards of a level. More than four rows start folded.
func show_cards(level: Dictionary) -> void:
	_level_cards = CommandCards.for_level(level)
	folded = CommandCards.rows(_level_cards, _measure).size() > ROWS
	_build()


func _build() -> void:
	for button in _cards:
		button.queue_free()
		button.hide()
	_cards.clear()
	_sheet.close()
	_fold.text = "펼치기" if folded else "접기"
	_fold.icon = PaperButton.drawing("up" if folded else "down", 16)
	_fold.tooltip_text = "명령 조각을 펼쳐요" if folded else "명령 조각을 접고 코드를 더 많이 봐요"
	if folded:
		_build_names()
	else:
		_cards = _lay(_rows(), self, Vector2.ZERO)
	for button in _cards:
		button.disabled = disabled


## Every kind begins a new row while there is room for that.
func _rows() -> Array:
	var apart: Array = []
	for kind in CommandCards.KINDS:
		var some := _of_kind(kind)
		apart.append_array(CommandCards.rows(some, _measure) if apart.is_empty() else CommandCards.rows(some, _measure, WIDTH, WIDTH))
	return apart if apart.size() <= ROWS else CommandCards.rows(_level_cards, _measure)


func _of_kind(kind: String) -> Array[Dictionary]:
	return _level_cards.filter(func(card: Dictionary) -> bool: return card["kind"] == kind)


func _lay(rows: Array, on: Control, from: Vector2) -> Array[PaperButton]:
	var out: Array[PaperButton] = []
	for y in rows.size():
		var x := 0.0
		for card: Dictionary in rows[y]:
			var button := _card(_shown(card["label"]), card["kind"])
			button.tooltip_text = card["tip"]
			button.pressed.connect(_pick.bind(card["snippet"], card["inline"], card["slot"]))
			on.add_child(button)
			_place(button, Rect2(from + Vector2(x, y * ROW), Vector2(_measure(button.text) + CommandCards.PADDING, CARD)))
			x += button.size.x + CommandCards.GAP
			out.append(button)
	return out


func _card(label: String, kind: String) -> PaperButton:
	var button := PaperButton.new(label)
	button.thin = true
	button.fill = Paper.CARD_KIND[kind]
	button.focus_mode = Control.FOCUS_NONE  # the caret stays in the code
	button.add_theme_font_override("font", Paper.font("code"))
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.add_theme_color_override("font_hover_color", Paper.INK)
	return button


func _build_names() -> void:
	var x := 0.0
	for kind in CommandCards.KINDS:
		var some := _of_kind(kind)
		if some.is_empty():
			continue
		var button := _card(KIND_NAMES[kind], kind)
		button.add_theme_font_override("font", Paper.font("title"))
		button.tooltip_text = "누르면 %s 조각 %d개가 나와요" % [KIND_NAMES[kind], some.size()]
		button.pressed.connect(_open_kind.bind(some, button))
		add_child(button)
		_place(button, Rect2(x, 0, 68, CARD))
		x += 68 + 8
		_cards.append(button)


func _open_kind(cards: Array[Dictionary], opener: Button) -> void:
	var again := _sheet.visible and _sheet.opener == opener
	_sheet.close()
	if again:
		return
	for old in _sheet.get_children():
		old.hide()
		old.queue_free()
	var room := WIDTH - 2 * PaperSheet.EDGE
	var rows := CommandCards.rows(cards, _measure, room, room)
	_lay(rows, _sheet, Vector2.ONE * PaperSheet.EDGE)
	var height := rows.size() * ROW - (ROW - CARD) + 2 * PaperSheet.EDGE
	_place(_sheet, Rect2(0, -height - 8, WIDTH, height))
	_sheet.opener = opener
	_sheet.open()


func _pick(snippet: String, inline: bool, slot: String) -> void:
	_sheet.close()
	picked.emit(snippet, inline, slot)


static func _measure(label: String) -> float:
	return Paper.font("code").get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x


## One sign for three dots, as on paper.
static func _shown(label: String) -> String:
	return label.replace("...", "…")


static func _place(what: Control, rect: Rect2) -> void:
	what.position = rect.position
	what.size = rect.size
