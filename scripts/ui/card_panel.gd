class_name CardPanel
extends Control
## The command cards of a level under the editor. Folded, only the names of the four kinds are left, and a
## name opens its cards on a sheet over the editor.
## What a card means is shown beside every card (few cards), on the line under them (up to three rows), or on
## a slip of paper over the card that is pointed at.

signal picked(snippet: String, inline: bool, slot: String)
signal folded_changed
signal book_pressed

const WIDTH := 592.0
const CARD := 33.0
const ROW := 42.0
const ROWS := 4  # more stay folded
const TEXT_SIZE := 16
const KIND_NAMES: Dictionary = {
	CommandCards.COMMAND: "명령", CommandCards.CHECK: "확인", CommandCards.FLOW: "흐름", CommandCards.VALUE: "값",
}
const HINT := "조각을 누르면 코드에 들어가요."
## Where the meanings are.
enum Meaning { BESIDE, LINE, ABOVE }
const BESIDE_MOST := 4  # cards
const LINE_MOST := 3  # rows
const BESIDE_GAP := 16.0
const MEANING_SIZE := 17
const NOTE_SIZE := 17
const NOTE_HEIGHT := 24.0
const SLIP_HEIGHT := 32.0
const SLIP_SIDE := 10.0
const SLIP_GAP := 6.0
const DOT := 4.0  # radius of the mark of a new card

var folded: bool = false:
	set(value):
		if value != folded and (value or not _must_fold):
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
## A line of its own under the cards, only while the meanings stand beside them.
var note: String = "":
	set(value):
		note = value
		queue_redraw()

static var _beside_x: float = -1.0  # where every meaning beside a card begins

var _new: PackedStringArray = []  # labels no earlier level has
var _pointed: PaperButton  # the card under the pointer
var _pointed_card: Dictionary = {}
var _must_fold: bool = false  # open, the cards would lie on the buttons under them
var _slip := Slip.new()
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
	_sheet.closed.connect(func() -> void:
		if _pointed != null and _pointed.get_parent() == _sheet:
			_forget())
	_slip.z_index = 1
	add_child(_slip)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_forget()


## The cards of a level (an index of Levels.ALL). With more than four rows they stay folded.
func show_cards(index: int) -> void:
	_level_cards = CommandCards.for_level(Levels.ALL[index])
	_new = CommandCards.new_labels(index)
	note = ""
	_must_fold = _rows().size() > ROWS
	_fold.visible = not _must_fold
	folded = _must_fold
	_build()


func meaning_place() -> Meaning:
	if folded:
		return Meaning.ABOVE
	if _level_cards.size() <= BESIDE_MOST:
		return Meaning.BESIDE
	return Meaning.LINE if _rows().size() <= LINE_MOST else Meaning.ABOVE


## What is on show now; beside the cards all of them, joined by "|".
func meaning_text() -> String:
	match meaning_place():
		Meaning.BESIDE:
			return "|".join(_in_rows().map(func(card: Dictionary) -> String: return card["tip"]))
		Meaning.LINE:
			return HINT if _pointed == null else _sentence(_pointed_card)
	return "" if _pointed == null else _sentence(_pointed_card)


## The places of the meanings beside the cards, in the order of the cards.
func beside_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if meaning_place() != Meaning.BESIDE:
		return out
	var cards := _in_rows()
	for i in cards.size():
		var wide := Paper.font("body").get_string_size(cards[i]["tip"], HORIZONTAL_ALIGNMENT_LEFT, -1, MEANING_SIZE).x
		out.append(Rect2(_meanings_left(), i * ROW, wide, CARD))
	return out


## How wide the name and the meaning of a card are, written one behind the other.
func words_width(card: Dictionary) -> float:
	return _measure(_shown(card["label"]) + " ") \
			+ Paper.font("body").get_string_size(card["tip"], HORIZONTAL_ALIGNMENT_LEFT, -1, MEANING_SIZE).x


## The slip over (or under) the pointed card in global coordinates; no area while there is none.
func slip_rect() -> Rect2:
	return _slip.get_global_rect() if _slip.visible else Rect2()


func note_rect() -> Rect2:
	if note == "" or meaning_place() != Meaning.BESIDE:
		return Rect2()
	return Rect2(0, _level_cards.size() * ROW, WIDTH, NOTE_HEIGHT)


func _build() -> void:
	_forget()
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
	queue_redraw()


## A few cards stand one to a row. Else every kind begins a new row, as long as that leaves the line
## of the meanings free, or at least fits.
func _rows() -> Array:
	var apart: Array = []
	if _level_cards.size() <= BESIDE_MOST:
		for kind in CommandCards.KINDS:
			for card in _of_kind(kind):
				apart.append([card])
		return apart
	for kind in CommandCards.KINDS:
		var some := _of_kind(kind)
		apart.append_array(CommandCards.rows(some, _measure) if apart.is_empty() else CommandCards.rows(some, _measure, WIDTH, WIDTH))
	if apart.size() <= LINE_MOST:
		return apart
	var joined := CommandCards.rows(_level_cards, _measure)
	if joined.size() <= LINE_MOST:
		return joined
	return apart if apart.size() <= ROWS else joined


## The cards in the order they are laid out.
func _in_rows() -> Array:
	var out: Array = []
	for row: Array in _rows():
		out.append_array(row)
	return out


func _of_kind(kind: String) -> Array[Dictionary]:
	return _level_cards.filter(func(card: Dictionary) -> bool: return card["kind"] == kind)


func _lay(rows: Array, on: Control, from: Vector2) -> Array[PaperButton]:
	var out: Array[PaperButton] = []
	for y in rows.size():
		var x := 0.0
		for card: Dictionary in rows[y]:
			var button := _card(_shown(card["label"]), card["kind"])
			button.mouse_entered.connect(_point.bind(button, card))
			button.mouse_exited.connect(_unpoint.bind(button))
			if card["label"] in _new:
				_mark_new(button)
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


static func _mark_new(button: PaperButton) -> void:
	button.set_meta("new", true)
	button.draw.connect(func() -> void:
		button.draw_circle(Vector2(button.size.x - 3.0, 3.0), DOT, Paper.TEAL, true, -1.0, true))


# --- Meanings -------------------------------------------------------------------


func _point(button: PaperButton, card: Dictionary) -> void:
	_pointed = button
	_pointed_card = card
	if meaning_place() == Meaning.ABOVE:
		_show_slip()
	queue_redraw()


func _unpoint(button: PaperButton) -> void:
	if _pointed == button:
		_forget()


func _forget() -> void:
	_pointed = null
	_pointed_card = {}
	_slip.hide()
	queue_redraw()


## Places the slip anew: the pointer may rest while the log changes under it.
func _replace_slip() -> void:
	if _slip.visible:
		_show_slip()


## Over the card and inside the width of the cards; under it where it would lie on an error in the log.
func _show_slip() -> void:
	var card := Rect2(_pointed.position, _pointed.size)
	if _pointed.get_parent() == _sheet:
		card.position += _sheet.position
	_slip.label = _shown(_pointed_card["label"])
	_slip.tip = _pointed_card["tip"]
	var wide := words_width(_pointed_card) + 2 * SLIP_SIDE
	var at := Vector2(clampf(card.get_center().x - wide / 2.0, 0.0, maxf(0.0, WIDTH - wide)), card.position.y - SLIP_GAP - SLIP_HEIGHT)
	var error := _error_rect()
	if error.has_area() and Rect2(global_position + at, Vector2(wide, SLIP_HEIGHT)).intersects(error):
		at.y = card.end.y + SLIP_GAP
	_slip.position = at
	_slip.size = Vector2(wide, SLIP_HEIGHT)
	_slip.show()
	_slip.queue_redraw()


## The error in the log of the editor beside this panel.
func _error_rect() -> Rect2:
	if get_parent() != null:
		for part in get_parent().get_children():
			if part is CodePanel:
				if not part.log_changed.is_connected(_replace_slip):
					part.log_changed.connect(_replace_slip)
				return part.error_rect()
	return Rect2()


func _draw() -> void:
	match meaning_place():
		Meaning.BESIDE:
			var cards := _in_rows()
			var rects := beside_rects()
			for i in cards.size():
				_write(self, cards[i]["tip"], "body", MEANING_SIZE, rects[i], Paper.INK)
			if note != "":
				_write(self, note, "body", NOTE_SIZE, note_rect(), Paper.TEAL)
		Meaning.LINE:
			var line := Rect2(0, LINE_MOST * ROW, WIDTH, CARD)
			if _pointed == null:
				_write(self, HINT, "body", MEANING_SIZE, line, Paper.SOFT)
			else:
				_write_meaning(self, _shown(_pointed_card["label"]), _pointed_card["tip"], line)


static func _sentence(card: Dictionary) -> String:
	return "%s %s" % [_shown(card["label"]), card["tip"]]


## The name of a card as code, its meaning behind it.
static func _write_meaning(on: CanvasItem, label: String, tip: String, rect: Rect2) -> void:
	_write(on, label, "code", TEXT_SIZE, rect, Paper.INK)
	_write(on, tip, "body", MEANING_SIZE, rect.grow_side(SIDE_LEFT, -_measure(label + " ")), Paper.INK)


## One line of words, in the middle of the height of `rect`.
static func _write(on: CanvasItem, words: String, role: String, size_: int, rect: Rect2, color: Color) -> void:
	var font := Paper.font(role)
	var foot := rect.get_center().y + (font.get_ascent(size_) - font.get_descent(size_)) / 2.0
	on.draw_string(font, Vector2(rect.position.x, foot), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, color)


static func _meanings_left() -> float:
	if _beside_x < 0.0:
		var widest := 0.0
		for level: Dictionary in Levels.ALL:
			var cards := CommandCards.for_level(level)
			if cards.size() <= BESIDE_MOST:
				for card in cards:
					widest = maxf(widest, _measure(_shown(card["label"])) + CommandCards.PADDING)
		_beside_x = widest + BESIDE_GAP
	return _beside_x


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


## The sheet with the cards of one kind.
func kind_sheet() -> PaperSheet:
	return _sheet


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


## A small sheet with the meaning of one card. It cannot be pressed, so no pencil line.
class Slip:
	extends Control

	var label: String
	var tip: String
	var _paper := PaperSheet.paper_box()

	func _init() -> void:
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(_paper, Rect2(Vector2.ZERO, size))
		CardPanel._write_meaning(self, label, tip, Rect2(Vector2(SLIP_SIDE, 0), size - Vector2(2 * SLIP_SIDE, 0)))
