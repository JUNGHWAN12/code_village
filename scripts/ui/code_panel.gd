class_name CodePanel
extends Control
## The code editor on its dark blue sheet, with the marks of the running and the wrong line, the
## completion list, and the newest log entry on the last line. A command card can leave a part of its
## snippet selected (the "slot"), which the next card or the player's typing fills. A card that continues a
## value (see _continues) goes behind the slot, or behind what a card has just filled it with. Undo back to a
## state with a waiting slot brings the slot back.
## Under a program that ends in blocks stands a line of help for each, drawn and not part of the text: a click there
## leads out of the block (see way_out_lines()).

## The player (or insert()) changed the code. Not for a text the game puts in.
signal code_changed
## The log got another entry or another size.
signal log_changed

const TOP := 12.0  # above the first line
const LINE := 32.0
const NUMBERS := 58.0  # left of the code
const LOG := 40.0
const LOG_LINE := 24.0  # each line more
const LOG_LINES := 3
const LOG_SIZE := 17
const LOG_LEFT := 58.0
const LOG_LETTERS := 400  # more than three lines hold
const TIP_LINES := 8  # of the tooltip with a long entry
const TIP_LETTERS := 40
const HEIGHT := 414.0  # 11 lines
const HEIGHT_FOLDED := 542.0  # 15 lines, while the command cards are folded
const FLASH_SECONDS := 0.8  # the line a card has just put in
const FLASH_ALPHA := 0.35

const ERROR_LINE := Color("#6B2F3A")
const ERROR_EDGE := Color("#FF8A73")
const RUN_LINE_NO := Color("#FFE39A")
const COMMENT := Color("#9AA6C1")
## Letters and paper of the tag at the end of the running line.
const RESULT: Dictionary = {true: [Color("#0D2B33"), Color("#A6FFE9")], false: [Color("#4A1A10"), Color("#FFC2B3")]}
const RESULT_TEXT: Dictionary = {true: "참", false: "거짓"}
const LOG_COLORS: Dictionary = {
	"info": Color("#D3DCEF"), "value": Color("#E8EEFB"), "true": Color("#A6FFE9"), "false": Color("#FFAE9B"),
	"warn": Color("#FFD27A"), "error": Color("#FFAE9B"), "ok": Color("#A6FFE9"),
}
## Under a program that ends in a block, by the first word of the block that one leaves.
const WAY_OUT := "여기를 누르면 %s 밖에 써요"
const BLOCK_NAMES: Dictionary = {
	"repeat": "반복", "for": "반복", "while": "반복", "if": "조건", "elif": "조건", "else": "조건", "def": "함수",
	"class": "묶음", "try": "묶음", "except": "묶음", "finally": "묶음",
}
const HELP_SIZE := 17
const CLICK_ROOM := 10.0  # a hand trembles this far without meaning to drag
const NOTE_NUMBER := "몇 번 할지 숫자를 적어요."
const NOTE_VALUE := "값은 = 뒤나 괄호 안에 넣어요."
const NOTE_NOT := "not은 조건 앞에 넣어요."
## Keywords that end a value or a statement; behind any other one a value belongs.
const END_WORDS: PackedStringArray = ["True", "False", "None", "pass", "break", "continue"]
## Kinds of log entries that may take three lines.
const LONG_KINDS: PackedStringArray = ["warn", "error", "ok"]

## Methods that take a value: completion inserts "name(" instead of "name()".
const VALUE_METHODS: PackedStringArray = [
	"append", "get", "add", "pop", "remove", "split", "join", "replace", "count", "index", "insert",
	"discard", "startswith", "endswith", "extend", "update", "setdefault", "find", "rfind", "zfill",
	"center", "ljust", "rjust", "format", "union", "intersection", "difference", "symmetric_difference",
	"appendleft", "extendleft", "most_common", "subtract", "rotate",
	"issubset", "issuperset", "isdisjoint", "strip", "lstrip", "rstrip",
]

var text: String:
	get:
		return edit.text
	set(value):
		clear_marks()
		edit.cancel_code_completion()
		edit.text = value
		edit.clear_undo_history()
		_end_note()
		_replayed = false
		_waits.clear()
		_slot = {}
		_filled = {}
		_flash_line = -1
		# The caret goes behind the last words, where the next card belongs.
		var last := edit.get_line_count() - 1
		while last > 0 and edit.get_line(last).strip_edges().is_empty():
			last -= 1
		if edit.get_line(last).strip_edges().is_empty():
			last = edit.get_line_count() - 1
		edit.set_caret_line(last)
		edit.set_caret_column(edit.get_line(last).length())
var editable: bool:
	get:
		return edit.editable
	set(value):
		if not value:
			edit.cancel_code_completion()
			_slot = {}
			_filled = {}
			_under = {}
		edit.editable = value
		edit.auto_brace_completion_highlight_matching = value
var edit := CodeEdit.new()
var spare: float  # more height on a taller screen; for set_folded()

var _level: Dictionary = {}
var _running_line: int = -1
var _error_line: int = -1
var _result: Variant = null  # true or false at the end of the running line
var _log_height: float = LOG
var _log_kind: String = ""
var _entry: Array = ["", "info"]  # the newest entry of the log and its kind
var _entries: int = 0  # how many there were
var _note_version: int = -1  # of the text while a note stands in place of the entry, -1 = none does
var _note_of_slot: bool = false  # the note goes as soon as no part is selected any more
## A press under the program that can still become a click: {"at", "version", "line", "column", "selected",
## "way" (see _ways_out())}, with the caret and the selection of before. A run and every change of the text end it.
var _under: Dictionary = {}
var _led_out: Dictionary = {}  # {"at", "version"} of the last click, if it led out
var _slot: Dictionary = {}  # {"line", "from", "to", "text", "condition"} of the part that waits for a card
## {"line", "column"} behind what has just filled a slot and {"caret"} where that card left it. Empty after
## anything else.
var _filled: Dictionary = {}
var _inserting: bool = false  # insert() is changing the text, not the player
var _replayed: bool = false  # by undo or redo, which bring an old selection back with them
## {"code", "slot", "entries"} of every state in which a card has left a part waiting, since the text was set.
var _waits: Array[Dictionary] = []
var _quiet_version: int = -1  # of a text that a card, undo or redo left: no completion list for it
var _flash_line: int = -1
var _flash_left: float

var _marks := Control.new()  # over the text
var _log := Label.new()
var _log_end := Label.new()  # the colored result behind it
var _word_re := RegEx.create_from_string("([A-Za-z_][A-Za-z_0-9]*)$")
var _dot_re := RegEx.create_from_string("([A-Za-z_][A-Za-z_0-9]*)\\.([A-Za-z_0-9]*)$")
var _ident_re := RegEx.create_from_string("[A-Za-z_][A-Za-z_0-9]*")


func _init() -> void:
	theme = Paper.theme()
	clip_contents = true
	add_child(edit)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_result)
	_marks.draw.connect(_draw_way_out)
	add_child(_marks)
	for label: Label in [_log, _log_end]:
		label.add_theme_font_override("font", Paper.font("code"))
		label.add_theme_font_size_override("font_size", LOG_SIZE)
		label.add_theme_constant_override("line_spacing", int(LOG_LINE - Paper.font("code").get_height(LOG_SIZE)))
		label.clip_text = true
		label.language = Paper.LANGUAGE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
	_log.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_log.max_lines_visible = LOG_LINES
	_log.mouse_filter = Control.MOUSE_FILTER_PASS  # for the tooltip with the whole text
	_set_up_edit()
	resized.connect(_lay_out)


func _set_up_edit() -> void:
	# The sheet is drawn here, so that the band of a marked line reaches both edges.
	var clear := StyleBoxEmpty.new()
	clear.content_margin_left = 4
	clear.content_margin_top = TOP
	clear.content_margin_right = 4
	for state in ["normal", "read_only", "focus"]:
		edit.add_theme_stylebox_override(state, clear)
	edit.clip_contents = true  # else the number of a line that is cut off stands in the log line
	edit.placeholder_text = "여기에 코드를 적어요. 예: move()"
	edit.caret_blink = true
	edit.scroll_past_end_of_file = false
	edit.indent_size = 4
	edit.indent_use_spaces = true
	edit.indent_automatic = true
	edit.auto_brace_completion_enabled = true
	edit.auto_brace_completion_highlight_matching = true
	edit.gutters_draw_fold_gutter = false
	edit.line_folding = false
	edit.syntax_highlighter = _colors()
	edit.add_gutter(0)
	edit.set_gutter_type(0, TextEdit.GUTTER_TYPE_CUSTOM)
	edit.set_gutter_width(0, int(NUMBERS) - 6)
	edit.set_gutter_custom_draw(0, _draw_number)
	edit.code_completion_enabled = true
	edit.code_completion_prefixes = ["."]
	var paper := StyleBoxFlat.new()
	paper.bg_color = Paper.PAPER
	paper.border_color = Paper.PENCIL
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(4)
	paper.set_content_margin_all(5)
	edit.add_theme_stylebox_override("completion", paper)
	edit.add_theme_color_override("completion_background_color", Paper.PAPER)
	edit.add_theme_color_override("completion_selected_color", Paper.MARKER)
	edit.add_theme_color_override("completion_existing_color", Color(Paper.INK, 0.1))
	edit.add_theme_color_override("completion_scroll_color", Color(Paper.PENCIL, 0.5))
	edit.add_theme_color_override("completion_scroll_hovered_color", Paper.PENCIL)
	edit.code_completion_requested.connect(_on_completion_requested)
	edit.text_changed.connect(_on_text_changed)
	edit.focus_exited.connect(edit.cancel_code_completion)  # it would stay open
	edit.draw.connect(queue_redraw)  # the band moves with the text
	edit.draw.connect(_marks.queue_redraw)
	# The slot stays while a button has the focus. These two signals end it for good.
	edit.deselect_on_focus_loss_enabled = false
	edit.lines_edited_from.connect(_on_lines_edited)
	edit.caret_changed.connect(_on_caret_changed)
	edit.gui_input.connect(_on_edit_input)


## Each word has the color of its command card.
static func _colors() -> CodeHighlighter:
	var out := CodeHighlighter.new()
	var kinds := Paper.CODE_KIND
	out.number_color = kinds[CommandCards.VALUE]
	out.symbol_color = Paper.CODE_TEXT
	out.function_color = Paper.CODE_TEXT
	out.member_variable_color = Paper.CODE_TEXT
	for word in CodeInterpreter.KEYWORDS:
		out.add_keyword_color(word, kinds[CommandCards.VALUE if word in ["True", "False", "None"] else CommandCards.FLOW])
	for word in CodeInterpreter.BUILTINS:
		out.add_keyword_color(word, kinds[CommandCards.VALUE])
	for word in CodeInterpreter.COMMANDS:
		out.add_keyword_color(word, kinds[CommandCards.COMMAND])
	for word in CodeInterpreter.CONDITIONS + CodeInterpreter.SENSORS:
		out.add_keyword_color(word, kinds[CommandCards.CHECK])
	# What is a builtin for the interpreter can be a command for the player: print(). Methods have a color
	# only if they have a card (.get), because a variable may have the name of any other (count).
	var name_re := RegEx.create_from_string("^\\.?(\\w+)\\(")
	for groups: Dictionary in [CommandCards.PALETTE, CommandCards.PALETTE_MORE]:
		for cards: Array in groups.values():
			for card: Array in cards:
				var found := name_re.search(card[0])
				if found != null:
					out.add_keyword_color(found.get_string(1), kinds[card[3]])
	out.add_color_region("#", "", COMMENT, true)
	out.add_color_region("\"", "\"", kinds[CommandCards.VALUE])
	out.add_color_region("'", "'", kinds[CommandCards.VALUE])
	out.add_color_region("{}", "", kinds[CommandCards.VALUE], true)  # the empty dictionary; it ends the line
	return out


# --- Level and code -------------------------------------------------------------


## What the completion offers and what is banned.
func set_level(level: Dictionary) -> void:
	_level = level


func set_folded(folded: bool) -> void:
	size.y = (HEIGHT_FOLDED if folded else HEIGHT) + spare


## Puts a command card into the code: into the line, or as lines of their own with the indentation of the
## line the caret is in, one level more below a line that ends in ":". `slot` is the part of the snippet
## that is left selected. While a slot waits, a card for the line replaces it and the caret goes on to the
## body line. A card that continues a value goes behind it instead, also as the first card after it was
## filled, and "not" goes in front of a condition (over any other slot it does nothing). A condition card whose
## "not " form is already the waiting slot keeps it and finishes the slot. A card with lines of
## its own leaves the slot as it is and goes into the body; "else:" and "elif" go behind the block of their
## "if". One press is one step of undo.
## A value has no place behind a line that is complete: nothing goes in, and the last line of the panel says so.
## A condition there can only be meant as the "if" of a new block.
func insert(snippet: String, inline: bool, slot: String = "") -> void:
	if not edit.editable:
		return
	_settle_replay()
	if edit.has_ime_text():
		edit.apply_ime()
	edit.cancel_code_completion()  # its options are for the text of before
	edit.remove_secondary_carets()
	var waited := slot_text()
	var waiting := waited != ""
	var continues := inline and _continues(snippet)
	var behind: Dictionary = _filled if continues and _just_filled() else {}
	_filled = {}
	# "not" with nothing to turn around. It must not get as far as begin_complex_operation(): an operation that
	# changes nothing damages the undo history while there is something to redo, and the next redo ends the game.
	if waiting and snippet == "not " and not _can_negate():
		edit.grab_focus()
		return
	# A condition card whose "not " form is already the waiting slot keeps it and finishes the slot without an edit.
	if waiting and inline and not continues and _slot["condition"] and _is_condition(snippet) and waited == "not " + snippet:
		var line: int = _slot["line"]
		_fill_ends(line)
		edit.grab_focus()
		_flash_line = line
		_flash_left = FLASH_SECONDS
		queue_redraw()
		return
	if inline and not waiting and not continues and _line_is_complete():
		if not _is_condition(snippet):
			_show_note(NOTE_NOT if snippet == "not " else NOTE_VALUE, "warn")
			edit.grab_focus()
			return
		snippet = "if %s:\n    " % snippet
		inline = false
	var first := -1  # the first line the card wrote in
	_inserting = true
	edit.begin_complex_operation()
	if not inline:
		if waiting:
			_go_below(_slot["line"])
		edit.deselect()
		if snippet.begins_with("else:") or snippet.begins_with("elif "):
			first = _insert_branch(snippet, slot)
		if first < 0:
			first = _insert_lines(snippet, slot)
	elif waiting and continues:
		first = _slot["line"]
		_go_on_behind(first, _slot["to"], snippet)
	elif not behind.is_empty():
		first = behind["line"]
		_go_on_behind(first, behind["column"], snippet)
	elif waiting and snippet == "not ":
		first = _negate_slot()
	elif waiting:
		first = _slot["line"]
		edit.insert_text_at_caret(snippet)
		_fill_ends(first)
	else:
		first = edit.get_selection_from_line() if edit.has_selection() else edit.get_caret_line()
		edit.insert_text_at_caret(snippet)
	edit.end_complex_operation()
	_inserting = false
	_quiet_version = edit.get_version()
	if slot_text() != "":
		_waits.append({"code": edit.text, "slot": _slot.duplicate(), "entries": _entries})
		_ask_for_number()
	edit.grab_focus()
	if first >= 0:
		_flash_line = first
		_flash_left = FLASH_SECONDS
		queue_redraw()


## Ends a waiting slot as it is, with the caret on its body line, and any selection: for a run.
func leave_slot() -> void:
	_settle_replay()
	if slot_text() != "":
		_go_below(_slot["line"])
	edit.deselect()
	_slot = {}
	_filled = {}
	_under = {}
	_end_slot_note()


## The selected part that waits for a card, "" = none.
func slot_text() -> String:
	_settle_replay()
	if _slot.is_empty() or edit.get_caret_count() != 1 or not edit.has_selection():
		return ""
	var line: int = _slot["line"]
	if edit.get_selection_from_line() != line or edit.get_selection_to_line() != line or edit.get_caret_line() != line:
		return ""
	if edit.get_selection_from_column() != _slot["from"] or edit.get_selection_to_column() != _slot["to"] \
			or edit.get_caret_column() != _slot["to"]:
		return ""
	return edit.get_selected_text()


## The line that lights up now, -1 = none.
func flashed_line() -> int:
	return _flash_line


## Returns the line the snippet begins in.
func _insert_lines(snippet: String, slot: String) -> int:
	var line := edit.get_caret_line()
	var before := edit.get_line(line)
	var indent := _indent_of(before)
	if _opens_block(before):
		_go_into_block(line)
		line += 1
		before = edit.get_line(line)
		indent = before
	return _put_lines(line, before.strip_edges().is_empty(), indent, snippet, slot)


## The snippet at the end of `line`, or on a new line under it with `indent`. Returns where it begins.
func _put_lines(line: int, on_it: bool, indent: String, snippet: String, slot: String) -> int:
	edit.set_caret_line(line)
	edit.set_caret_column(edit.get_line(line).length())
	if not on_it:
		edit.insert_text_at_caret("\n" + indent)
		line += 1
	edit.insert_text_at_caret(snippet.replace("    ", _unit()).replace("\n", "\n" + indent))
	if slot != "":
		var condition: bool = ["if ", "elif ", "while "].any(func(word: String) -> bool: return snippet.begins_with(word))
		_select_slot(line, edit.get_line(line).rfind(slot), slot, condition)
	return line


## "else:" or "elif" behind the block of the "if" it belongs to, with its indentation. Returns the line, -1 when
## there is no such "if" or the caret stands where the card belongs already.
func _insert_branch(snippet: String, slot: String) -> int:
	var caret := edit.get_caret_line()
	var header := _if_above(caret)
	if header < 0:
		return -1
	var indent := _indent_of(edit.get_line(header))
	# The last line of the block; an "else" also goes behind every "elif".
	var end := header
	for i in range(header + 1, edit.get_line_count()):
		var code := edit.get_line(i).strip_edges()
		if code.is_empty():
			continue
		var own := _indent_of(edit.get_line(i))
		if own.length() <= indent.length():
			if code.begins_with("#"):
				continue
			if not (snippet.begins_with("else:") and own == indent and _first_word(code) == "elif"):
				break
		end = i
	var line := edit.get_line(caret)
	if line.strip_edges().is_empty():
		if caret > end and _indent_of(line) == indent:
			return -1
		if _indent_of(line).length() > indent.length():
			if end == header:
				end = caret  # the only line of the body stays
			else:
				edit.remove_text(caret - 1, edit.get_line(caret - 1).length(), caret, line.length())
				if caret < end:
					end -= 1
	return _put_lines(end, false, indent, snippet, slot)


## The nearest "if" or "elif" from `line` upwards that is not indented deeper and has no "else" yet, -1 = none.
## A line that is indented less ends the blocks deeper than itself.
func _if_above(line: int) -> int:
	var limit := _indent_of(edit.get_line(line)).length()
	var closed := {}  # indentations whose "if" has its "else" below
	for i in range(line, -1, -1):
		var code := edit.get_line(i).strip_edges()
		var own := _indent_of(edit.get_line(i)).length()
		if code.is_empty() or code.begins_with("#") or own > limit:
			continue
		limit = own
		match _first_word(code):
			"if":
				if not closed.erase(own):
					return i
			"elif":
				if not closed.has(own):
					return i
			"else":
				closed[own] = true
			"for", "while":
				closed.erase(own)
	return -1


func _first_word(code: String) -> String:
	var found := _ident_re.search(code)
	return found.get_string() if found != null and found.get_start() == 0 else ""


static func _indent_of(line: String) -> String:
	return line.substr(0, line.length() - line.lstrip(" \t").length())


## One level of indentation as this code has it.
func _unit() -> String:
	for i in edit.get_line_count():
		if edit.get_line(i).begins_with("\t"):
			return "\t"
	return " ".repeat(edit.indent_size)


## The indentation of the block that `header` opens: that of the body which is there, else one level more.
func _inner_indent(header: int) -> String:
	var indent := _indent_of(edit.get_line(header))
	for i in range(header + 1, edit.get_line_count()):
		var code := edit.get_line(i).strip_edges()
		if code.is_empty() or code.begins_with("#"):
			continue
		var own := _indent_of(edit.get_line(i))
		if own.length() > indent.length() and own.begins_with(indent):
			return own
		break
	return indent + _unit()


## True when the line under `header` is indented deeper, as a card leaves it, but has nothing on it.
func has_empty_body(header: int) -> bool:
	if header < 0 or header + 1 >= edit.get_line_count():
		return false
	var body := edit.get_line(header + 1)
	return body.strip_edges().is_empty() and body.length() > _indent_of(edit.get_line(header)).length()


## The caret to an empty line in the block that `header` opens: the next line if it is one with exactly the
## deeper indentation, otherwise a new one.
func _go_into_block(header: int) -> void:
	var indent := _inner_indent(header)
	if header + 1 >= edit.get_line_count() or edit.get_line(header + 1) != indent:
		# A step of undo of its own, apart from the typing before, which also puts the caret back where it is
		# now. Only around a change: see insert().
		edit.begin_complex_operation()
		edit.set_caret_line(header)
		edit.set_caret_column(edit.get_line(header).length())
		edit.insert_text_at_caret("\n" + indent)
		edit.end_complex_operation()
	edit.set_caret_line(header + 1)
	edit.set_caret_column(indent.length())


## True when only the ":" that opens a block is behind the caret, not counting blanks and a comment.
func _before_colon() -> bool:
	if edit.get_caret_count() != 1 or edit.has_selection():
		return false
	var line := edit.get_line(edit.get_caret_line())
	var column := edit.get_caret_column()
	var rest := line.substr(column).strip_edges(true, false)
	if not rest.begins_with(":") or not _in_code(line.substr(0, column)):
		return false
	rest = rest.substr(1).strip_edges()
	return (rest.is_empty() or rest.begins_with("#")) and _opens_block(line)


func _select_slot(line: int, from: int, part: String, condition: bool) -> void:
	_slot = {"line": line, "from": from, "to": from + part.length(), "text": part, "condition": condition}
	edit.select(line, from, line, from + part.length())


## To the end of the line under `header`, the body line that the snippet with the slot has made.
func _go_below(header: int) -> void:
	_slot = {}
	edit.deselect()
	edit.set_caret_line(header + 1)
	edit.set_caret_column(edit.get_line(header + 1).length())


## The caret stands behind what fills the slot of `line`: it goes to the body, and remembers this place.
func _fill_ends(line: int) -> void:
	var column := edit.get_caret_column()
	_go_below(line)
	_filled = {"line": line, "column": column, "caret": Vector2i(edit.get_caret_column(), edit.get_caret_line())}


## A card that continues a value, behind the one that ends at `column`. A blank at its end waits for a value
## there; else the caret goes on to the body, and one more such card may follow.
func _go_on_behind(line: int, column: int, snippet: String) -> void:
	_slot = {}
	edit.deselect()
	edit.set_caret_line(line)
	edit.set_caret_column(column)
	edit.insert_text_at_caret(snippet)
	if not snippet.ends_with(" "):
		_fill_ends(line)


## Nothing was typed, undone or moved since a card filled a slot.
func _just_filled() -> bool:
	return not _filled.is_empty() and edit.get_caret_count() == 1 and not edit.has_selection() \
			and Vector2i(edit.get_caret_column(), edit.get_caret_line()) == _filled["caret"]


## The waiting part is a condition that has no "not" yet.
func _can_negate() -> bool:
	return _slot["condition"] and not _slot["text"].begins_with("not ") \
			and not edit.get_line(_slot["line"]).substr(0, _slot["from"]).ends_with("not ")


## "not " in front of the condition, which stays selected. Returns the line.
func _negate_slot() -> int:
	var line: int = _slot["line"]
	var from: int = _slot["from"]
	var part: String = _slot["text"]
	edit.deselect()
	edit.set_caret_column(from)
	edit.insert_text_at_caret("not ")
	_select_slot(line, from + 4, part, true)
	return line


## True when nothing can follow the code in front of the caret but an operator: "move()", "n = 1". Not in a text or
## a comment, nor over a selection, which gives way.
func _line_is_complete() -> bool:
	if edit.has_selection():
		return false
	var before := edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	var code := before.strip_edges()
	if code.is_empty() or not _in_code(before):
		return false
	var found := _word_re.search(code)
	if found != null:
		var word := found.get_string(1)
		return not word in CodeInterpreter.KEYWORDS or word in END_WORDS
	var last := code[-1]
	return last in [")", "]", "}", "\"", "'"] or last.is_valid_int() or last.unicode_at(0) > 127


## "on_apple()", also of one robot: "r.on_apple()".
static func _is_condition(snippet: String) -> bool:
	return snippet.ends_with("()") and snippet.trim_suffix("()").get_slice(".", snippet.count(".")) in CodeInterpreter.CONDITIONS


## A snippet that goes on from a value (" // ", ".items()", "[::-1]") rather than being one.
static func _continues(snippet: String) -> bool:
	return snippet.begins_with(" ") or snippet.begins_with(".") or snippet == "[::-1]"


## True when the line ends in ":", not counting blanks and a comment.
static func _opens_block(line: String) -> bool:
	var quote := ""
	var escaped := false
	var last := ""
	for ch in line:
		if escaped:
			escaped = false
		elif quote != "":
			if ch == "\\":
				escaped = true
			elif ch == quote:
				quote = ""
		elif ch == "#":
			break
		elif ch != " " and ch != "\t":
			last = ch
			if ch == "\"" or ch == "'":
				quote = ch
	return quote == "" and last == ":"


## A change that is not a card's own: typing, undo, another text.
func _on_lines_edited(from: int, to: int) -> void:
	_under = {}
	if _inserting:
		return
	_slot = {}
	_filled = {}
	if edit.has_redo():  # true only while undo or redo changes the text
		edit.cancel_code_completion()  # it is for the text of before; a key may come at once
		_replayed = true
		_settle_replay.call_deferred()
	# Lines that come or go at or above the lit one would move the light to another line.
	if from != to and mini(from, to) <= _flash_line:
		_flash_line = -1
		queue_redraw()


## Undo and redo bring back the selection of before. Where the code and that selection are those of a waiting
## slot again, the slot waits again. Any other selection goes, or the next key would write over it; the caret
## stays behind it. Runs before the next key, card or frame, and before the slot is asked for.
func _settle_replay() -> void:
	if not _replayed:
		return
	_replayed = false
	_quiet_version = edit.get_version()
	# The same code can come from two presses of a card: the newer one counts.
	for i in range(_waits.size() - 1, -1, -1):
		var state := _waits[i]
		if state["code"] == edit.text:
			_slot = state["slot"].duplicate()
			if slot_text() == _slot["text"]:
				if state["entries"] == _entries:  # no newer message has come since
					_ask_for_number()
				return
	_slot = {}
	edit.deselect()


func _on_caret_changed() -> void:
	if slot_text() == "":
		_slot = {}
	if not _just_filled():
		_filled = {}
	_end_slot_note()


## Enter and Tab would write over a waiting part: they keep it and go on to the body line. Enter just before
## the ":" of a block, where a typed value leaves the caret, goes there too instead of splitting the line.
func _on_edit_input(event: InputEvent) -> void:
	_settle_replay()
	if event is InputEventMouse:
		_watch_click(event)
		return
	if _arrow_leads_out(event):
		_go_out(way_out_lines()[0])
		edit.accept_event()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	if not key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_TAB, KEY_BACKTAB] or completing() or not edit.editable:
		return
	if slot_text() != "":
		_go_below(_slot["line"])
		edit.accept_event()
		return
	if not key.keycode in [KEY_ENTER, KEY_KP_ENTER] or key.shift_pressed:
		return
	if edit.has_ime_text():
		edit.apply_ime()
	if _before_colon():
		_go_into_block(edit.get_caret_line())
		edit.accept_event()


func _process(delta: float) -> void:
	_end_slot_note()  # an arrow can end a selection without moving the caret
	if _flash_line < 0:
		return
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash_line = -1
	queue_redraw()


## The completion list is open.
func completing() -> bool:
	return edit.get_code_completion_selected_index() >= 0


## Whole lines that can be seen at once.
func visible_lines() -> int:
	return int((edit.size.y - TOP) / LINE)


# --- The way out of a block -----------------------------------------------------


## The help under the program: a line for every block around its end, from the inside to the outside, each where
## writing goes on after it. {"text", "indent", "row" (the line of the code its click leads to), "rect" (global)}. Only
## what the caret is not out of yet, and what fits into the editor.
func way_out_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _way_out_is_open():
		return out
	var left := edit.get_total_gutter_width() + edit.get_theme_stylebox("normal").content_margin_left
	var font := Paper.font("code")
	for way in _ways_out():
		var top: float = TOP + (way["row"] - edit.scroll_vertical) * LINE
		if top + LINE > edit.size.y + 0.5:
			break
		if top > TOP - 0.5:
			var indent: String = way["indent"]
			var at := left + font.get_string_size(indent.replace("\t", " ".repeat(edit.get_tab_size())), HORIZONTAL_ALIGNMENT_LEFT, -1,
					edit.get_theme_font_size("font_size")).x
			var words: String = WAY_OUT % way["name"]
			way.merge({"text": words, "rect": Rect2(global_position + Vector2(at, top),
					Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, HELP_SIZE).x, LINE))})
			out.append(way)
	return out


## The blocks that the caret is not out of yet, each with the "row" to go on in: an empty line that is there, or one that
## is still to be made.
func _ways_out() -> Array[Dictionary]:
	var line := _caret_line()
	var out := _blocks_to_leave(line)
	var row := _from_line(line)
	for way in out:
		way["row"] = _first_free(row, way["indent"])
		row = way["row"] + 1
	return out


## All of the help, "" while there is none.
func way_out_text() -> String:
	return "\n".join(way_out_lines().map(func(line: Dictionary) -> String: return line["text"]))


## Where one line of it stands, in global coordinates; no area without one.
func way_out_rect(index: int = 0) -> Rect2:
	var lines := way_out_lines()
	return lines[index]["rect"] if index < lines.size() else Rect2()


## The blocks around the end of the program, from the inside to the outside: {"name", "indent" of its header}.
func _blocks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var line := _last_line()
	if line < 0:
		return out
	var limit := _indent_of(edit.get_line(line)).length()
	if _opens_block(edit.get_line(line)):
		limit += 1  # its body is still to come
	while line >= 0 and limit > 0:
		var code := edit.get_line(line).strip_edges()
		var indent := _indent_of(edit.get_line(line))
		if code != "" and not code.begins_with("#") and indent.length() < limit:
			limit = indent.length()
			var word: String = BLOCK_NAMES.get(_first_word(code), "")
			if word != "" and _opens_block(code):
				out.append({"name": word, "indent": indent})
		line -= 1
	return out


## Those that the caret in `line` is not out of yet: on an empty line under the program it is as deep as that line.
func _blocks_to_leave(line: int) -> Array[Dictionary]:
	var out := _blocks()
	if line > _last_line():
		var deep := edit.get_line(line).length()
		out = out.filter(func(block: Dictionary) -> bool: return block["indent"].length() < deep)
	return out


## The last line with something on it, -1 = none.
func _last_line() -> int:
	var line := edit.get_line_count() - 1
	while line >= 0 and edit.get_line(line).strip_edges().is_empty():
		line -= 1
	return line


## Under the program, and under the caret where that has come out of the inner blocks only.
func _from_line(line: int) -> int:
	return line + 1 if line > _last_line() and edit.get_line(line) != "" else _last_line() + 1


## The first empty line from `line` on that has this indentation or none; one more than there are when it is still to
## be made.
func _first_free(line: int, indent: String) -> int:
	while line < edit.get_line_count() and not edit.get_line(line) in ["", indent]:
		line += 1
	return line


## The line of the caret; while a press may become a click, that of before.
func _caret_line() -> int:
	return edit.get_caret_line() if _under.is_empty() else int(_under["line"])


## Not in a run; a waiting part and the completion list keep their clicks and keys.
func _way_out_is_open() -> bool:
	return edit.editable and slot_text() == "" and not completing()


## A plain click under the last line leads out when the button is let go. The editor gets every event as well, so
## that pressing and dragging there selects as anywhere else.
func _watch_click(event: InputEventMouse) -> void:
	var press := _under
	if event is InputEventMouseMotion:
		if not press.is_empty() and event.position.distance_to(press["at"]) > CLICK_ROOM:
			_under = {}
		return
	_under = {}
	if event.button_index != MOUSE_BUTTON_LEFT or event.get_modifiers_mask() != 0:
		return
	if event.pressed:
		# The second press of a double-click has nothing to add: the editor would select the line that the first has made.
		if event.double_click and not _led_out.is_empty() and _led_out["version"] == edit.get_version() \
				and event.position.distance_to(_led_out["at"]) <= CLICK_ROOM:
			edit.accept_event()
		_led_out = {}
		if event.double_click or not _way_out_is_open():
			return
		var row := int(edit.scroll_vertical + (event.position.y - TOP) / LINE)
		var way: Dictionary = {}
		for line in way_out_lines():
			if line["row"] == row:
				way = line
		if way.is_empty():
			if row < edit.get_line_count() or _blocks().is_empty():
				return
			# Further down it is the outermost block.
			var ways := _ways_out()
			way = ways[-1] if not ways.is_empty() else {"indent": "", "row": _first_free(_last_line() + 1, "")}
		if edit.has_ime_text():
			edit.apply_ime()
		_under = {"at": event.position, "version": edit.get_version(), "line": edit.get_caret_line(), "column": edit.get_caret_column(),
				"selected": _selection(), "way": way}
	# A selection of before is still there where the press could have begun to move the selected text.
	elif not press.is_empty() and press["version"] == edit.get_version() and _selection() in [Rect2i(), press["selected"]] and _way_out_is_open() \
			and event.position.distance_to(press["at"]) <= CLICK_ROOM:
		# Undo brings the caret back to where it was before the press.
		edit.remove_secondary_carets()
		edit.set_caret_line(press["line"], false)
		edit.set_caret_column(press["column"], false)
		_go_out(press["way"])
		_led_out = {"at": event.position, "version": edit.get_version()}


## From line and column to line and column, empty without one.
func _selection() -> Rect2i:
	if not edit.has_selection():
		return Rect2i()
	return Rect2i(edit.get_selection_from_line(), edit.get_selection_from_column(), edit.get_selection_to_line(), edit.get_selection_to_column())


## A new press of the arrow down on the last line of the program, or on an empty one under it, is a click on the first line
## of the help. Without one, and for the repeats of a held key, the arrow only moves the caret.
func _arrow_leads_out(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_DOWN or key.get_modifiers_mask() != 0:
		return false
	return edit.get_caret_line() >= _last_line() and not way_out_lines().is_empty()


## The caret to the row of a way out. Lines that must be made, or an indentation, are a step of undo of their own, which
## also puts the caret back.
func _go_out(way: Dictionary) -> void:
	var indent: String = way["indent"]
	var line: int = way["row"]
	if edit.has_ime_text():
		edit.apply_ime()
	edit.remove_secondary_carets()
	edit.deselect()
	var missing := maxi(line - edit.get_line_count() + 1, 0)
	if missing > 0 or edit.get_line(line) != indent:
		edit.begin_complex_operation()
		edit.set_caret_line(line - missing)
		edit.set_caret_column(edit.get_line(line - missing).length())
		edit.insert_text_at_caret("\n".repeat(missing) + indent)
		edit.end_complex_operation()
	edit.set_caret_line(line)
	edit.set_caret_column(indent.length())
	edit.grab_focus()


func _draw_way_out() -> void:
	var font := Paper.font("code")
	for line in way_out_lines():
		var at: Rect2 = line["rect"]
		var foot := at.get_center().y + (font.get_ascent(HELP_SIZE) - font.get_descent(HELP_SIZE)) / 2.0
		_marks.draw_string(font, Vector2(at.position.x, foot) - global_position, line["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, HELP_SIZE, COMMENT)


# --- Marks ----------------------------------------------------------------------


## The line the robot is at, -1 for none. It is scrolled into view.
func mark_running(line: int) -> void:
	if line != _running_line:
		_running_line = line
		_result = null
		_paint_marks()
	_show_line(line)


## 참 or 거짓 at the end of the running line, until the next line runs.
func mark_result(line: int, value: bool) -> void:
	if line == _running_line and line >= 0:
		_result = value
		_marks.queue_redraw()


## The program ended here, so no line is running. Stays until the code changes.
func mark_error(line: int) -> void:
	_running_line = -1
	_result = null
	_error_line = line
	_paint_marks()
	if line >= 0 and line < edit.get_line_count():
		# A caret that waits in the empty body of a header with a mistake stays there for the next card.
		var at := edit.get_caret_line()
		if not (at == line + 1 and edit.get_line(at).strip_edges().is_empty() and _opens_block(edit.get_line(line))):
			edit.set_caret_line(line)
		_show_line(line)


func clear_marks() -> void:
	_running_line = -1
	_error_line = -1
	_result = null
	_paint_marks()


## "참", "거짓" or "".
func result_text() -> String:
	return "" if _result == null else RESULT_TEXT[_result]


func _paint_marks() -> void:
	for i in edit.get_line_count():
		var color := Color.TRANSPARENT
		if i == _running_line:
			color = Paper.RUN_LINE
		elif i == _error_line:
			color = ERROR_LINE
		if edit.get_line_background_color(i) != color:
			edit.set_line_background_color(i, color)
	edit.queue_redraw()


func _show_line(line: int) -> void:
	if line < 0 or line >= edit.get_line_count():
		return
	if _band(line).size.y < LINE - 0.5:
		edit.set_line_as_center_visible(line)


# --- Log ------------------------------------------------------------------------


## The newest entry: one line, a message about the code up to three. `kind` is one of LOG_COLORS.
func show_log(entry: String, kind: String) -> void:
	_entry = [entry, kind]
	_entries += 1
	_note_version = -1
	_note_of_slot = false
	_write_log(entry, kind)


## A word about the last press of a card, in place of the newest entry until the text changes, or as long as the part
## is selected that it is about (_note_of_slot). Not part of the log.
func _show_note(words: String, kind: String) -> void:
	_note_version = edit.get_version()
	_note_of_slot = false
	_write_log(words, kind)


## While a number is the part that waits.
func _ask_for_number() -> void:
	if slot_text().is_valid_int():
		_show_note(NOTE_NUMBER, "info")
		_note_of_slot = true


func _end_note() -> void:
	if _note_version >= 0:
		_note_version = -1
		_note_of_slot = false
		_write_log(_entry[0], _entry[1])


func _end_slot_note() -> void:
	if _note_of_slot and slot_text() == "":
		_end_note()


func _write_log(entry: String, kind: String) -> void:
	_log_kind = kind
	entry = entry.replace("\n", " ").replace("\t", " ")
	_log.tooltip_text = _tip(entry) if entry.length() > 60 else ""
	entry = entry.substr(0, LOG_LETTERS)
	var end := ""
	if kind in ["true", "false"] and entry.contains("→ "):
		end = entry.substr(entry.rfind("→ ") + 2)
		entry = entry.trim_suffix(end)
	_log.text = entry
	_log_end.text = end
	_log.add_theme_color_override("font_color", LOG_COLORS["info" if end != "" else kind])
	_log_end.add_theme_color_override("font_color", LOG_COLORS[kind])
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if kind in LONG_KINDS else TextServer.AUTOWRAP_OFF
	_lay_out()


## The entry in short lines. All of a very long one is in the log.
static func _tip(entry: String) -> String:
	var lines: PackedStringArray = []
	while entry != "" and lines.size() < TIP_LINES:
		var end := TIP_LETTERS
		if entry.length() > TIP_LETTERS:
			var space := entry.rfind(" ", TIP_LETTERS)
			end = space if space > TIP_LETTERS / 2 else TIP_LETTERS
		lines.append(entry.substr(0, end))
		entry = entry.substr(end).strip_edges(true, false)
	return "\n".join(lines) + ("…" if entry != "" else "")


func clear_log() -> void:
	show_log("", "info")


func log_text() -> String:
	return _log.text + _log_end.text


func log_height() -> float:
	return _log_height


## Where the log shows an error, in global coordinates; no area without one.
func error_rect() -> Rect2:
	if _log_kind != "error":
		return Rect2()
	return Rect2(global_position + Vector2(0, size.y - _log_height), Vector2(size.x, _log_height))


# --- Drawing --------------------------------------------------------------------


func _lay_out() -> void:
	var width := size.x - LOG_LEFT - 14
	var lines := 1
	_log.size = Vector2(width, LOG)
	if _log.autowrap_mode != TextServer.AUTOWRAP_OFF:
		lines = clampi(_log.get_line_count(), 1, LOG_LINES)
	_log_height = LOG + (lines - 1) * LOG_LINE
	var font := Paper.font("code")
	var end := font.get_string_size(_log_end.text, HORIZONTAL_ALIGNMENT_LEFT, -1, LOG_SIZE).x
	if end > 0.0:
		width = minf(font.get_string_size(_log.text, HORIZONTAL_ALIGNMENT_LEFT, -1, LOG_SIZE).x + 1, width - end)
	_log.position = Vector2(LOG_LEFT, size.y - _log_height)
	_log.size = Vector2(width, _log_height)
	_log_end.position = Vector2(LOG_LEFT + width, _log.position.y)
	_log_end.size = Vector2(end + 1, _log_height)
	edit.size = Vector2(size.x, size.y - _log_height)
	_marks.size = edit.size
	if _error_line >= 0:
		_show_line(_error_line)
	queue_redraw()
	log_changed.emit()


## Where a line of code is, cut off at the edges of the editor.
func _band(line: int) -> Rect2:
	if line < 0 or line >= edit.get_line_count():
		return Rect2()
	return Rect2(0, TOP + (line - edit.scroll_vertical) * LINE, size.x, LINE).intersection(Rect2(0, TOP, size.x, edit.size.y - TOP))


func _draw() -> void:
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Paper.CODE_BG
	sheet.set_corner_radius_all(7)
	draw_style_box(sheet, Rect2(Vector2.ZERO, size))
	var flash := _band(_flash_line)
	if flash.has_area():  # first, so that the mark of a running or wrong line covers it
		draw_rect(flash, Color(Paper.MARKER, FLASH_ALPHA * _flash_left / FLASH_SECONDS))
	for mark: Array in [[_error_line, ERROR_LINE, ERROR_EDGE], [_running_line, Paper.RUN_LINE, Paper.RUN_EDGE]]:
		var band := _band(mark[0])
		if band.has_area():
			draw_rect(band, mark[1])
			draw_rect(Rect2(band.position, Vector2(5, band.size.y)), mark[2])
	var top := size.y - _log_height
	draw_line(Vector2(0, top), Vector2(size.x, top), Color(0.63, 0.7, 0.86, 0.28), 1.5)
	if log_text() != "":
		var at := Vector2(24, top + LOG / 2.0)
		draw_colored_polygon([at + Vector2(0, -6), at + Vector2(10, 0), at + Vector2(0, 6)], Paper.RUN_EDGE)


func _draw_number(line: int, _gutter: int, area: Rect2) -> void:
	var marked := line == _running_line or line == _error_line
	var font := Paper.font("code_bold" if marked else "code")
	var number := str(line + 1)
	var wide := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, LOG_SIZE).x
	var foot := area.get_center().y + (font.get_ascent(LOG_SIZE) - font.get_descent(LOG_SIZE)) / 2.0
	edit.draw_string(font, Vector2(40 - wide, foot), number, HORIZONTAL_ALIGNMENT_LEFT, -1, LOG_SIZE,
			RUN_LINE_NO if marked else Paper.LINE_NO)


func _draw_result() -> void:
	var band := _band(_running_line)
	if _result == null or band.size.y < LINE - 1:
		return
	var font := Paper.font("face")
	var wide := font.get_string_size(result_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, LOG_SIZE).x
	var tag := Rect2(size.x - 14 - wide - 22, band.position.y + 3, wide + 22, 26)
	var paper := StyleBoxFlat.new()
	paper.bg_color = RESULT[_result][1]
	paper.set_corner_radius_all(4)
	_marks.draw_rect(tag.grow_individual(8, 0, 0, 0), Paper.RUN_LINE)  # over the end of a long line
	_marks.draw_style_box(paper, tag)
	_marks.draw_string(font, Vector2(tag.position.x + 11, tag.get_center().y + (font.get_ascent(LOG_SIZE) - font.get_descent(LOG_SIZE)) / 2.0),
			result_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, LOG_SIZE, RESULT[_result][0])


# --- Completion -----------------------------------------------------------------


func _on_text_changed() -> void:
	if _error_line >= 0:
		_error_line = -1
		_paint_marks()
	if edit.get_version() != _note_version:  # else it is the change that the note is about
		_end_note()
	code_changed.emit()
	_settle_replay()
	if edit.get_version() == _quiet_version:
		return  # not typing
	# Offer completions while a word is being typed (2+ letters), but not inside text or comments.
	var before := edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	var m := _word_re.search(before)
	if m and m.get_string(1).length() >= 2 and _in_code(before) and edit.has_focus():
		edit.request_code_completion()


## True when the end of `before` is code, not inside a "string" or after a # comment.
static func _in_code(before: String) -> bool:
	var quote := ""
	for ch in before:
		if quote != "":
			if ch == quote:
				quote = ""
		elif ch == "\"" or ch == "'":
			quote = ch
		elif ch == "#":
			return false
	return quote == ""


## Completion list: after "x." the members that fit x; otherwise keywords, builtins, this level's
## robot functions (from its cards) and the names already used in the code. Banned names are left out.
func _on_completion_requested() -> void:
	if slot_text() != "":
		edit.update_code_completion_options(false)  # none: one of them would be written over the slot
		return
	var banned: Array = _level.get("banned", [])
	var tools: Array = _level.get("tools", [])
	var before := edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	var options := {}  # display -> [kind, insert]
	var dot := _dot_re.search(before)
	if dot:
		var owner := dot.get_string(1)
		if owner == "self":
			for m in RegEx.create_from_string("self\\.([A-Za-z_][A-Za-z_0-9]*)\\s*=").search_all(edit.text):
				options[m.get_string(1)] = [CodeEdit.KIND_MEMBER, m.get_string(1)]
			for m in RegEx.create_from_string("def\\s+([A-Za-z_][A-Za-z_0-9]*)\\s*\\(\\s*self").search_all(edit.text):
				if not m.get_string(1).begins_with("__"):
					options[m.get_string(1) + "()"] = [CodeEdit.KIND_FUNCTION, m.get_string(1) + "("]
		elif CodeInterpreter.MODULES.has(owner):
			for n in CodeInterpreter.MODULES[owner]:
				options[n] = [CodeEdit.KIND_FUNCTION, n if n == "pi" else n + "("]
		else:
			var members: Array = []
			members.append_array(CodeInterpreter.LIST_METHODS)
			members.append_array(CodeInterpreter.DICT_METHODS)
			members.append_array(CodeInterpreter.STR_METHODS)
			members.append_array(CodeInterpreter.SET_METHODS)
			if "robots" in tools:
				members.append_array(CodeInterpreter.COMMANDS)
				members.append_array(CodeInterpreter.CONDITIONS)
				members.append_array(CodeInterpreter.SENSORS)
			for n in members:
				if not n in banned:
					options[n + "()"] = [CodeEdit.KIND_FUNCTION, n + ("(" if n in VALUE_METHODS else "()")]
	else:
		for kw in ["if", "elif", "else", "while", "for", "in", "not", "and", "or", "def", "return", "repeat",
				"break", "continue", "pass", "import", "class", "True", "False", "None", "try", "except", "is",
				"lambda", "from", "as", "assert", "del", "global", "raise", "finally"]:
			options[kw] = [CodeEdit.KIND_PLAIN_TEXT, kw]
		for n in CodeInterpreter.BUILTINS:
			options[n + "()"] = [CodeEdit.KIND_FUNCTION, n + "("]
		if not _level.is_empty():
			for card in CommandCards.for_level(_level):
				for m in _ident_re.search_all(String(card["snippet"])):
					var n := m.get_string()
					if (n in CodeInterpreter.COMMANDS or n in CodeInterpreter.CONDITIONS or n in CodeInterpreter.SENSORS) and not n in banned:
						var takes_value: bool = CodeInterpreter.COMMAND_ARGS.has(n)
						options[n + "()"] = [CodeEdit.KIND_FUNCTION, n + ("(" if takes_value else "()")]
		var typing := ""
		var w := _word_re.search(before)
		if w:
			typing = w.get_string(1)
		var code_words := {}
		for m in _ident_re.search_all(edit.text):
			code_words[m.get_string()] = true
		for n in code_words:
			if n != typing and n.length() >= 2 and not options.has(n) and not options.has(n + "()") and not n in CodeInterpreter.KEYWORDS:
				options[n] = [CodeEdit.KIND_VARIABLE, n]
	for display in options:
		edit.add_code_completion_option(options[display][0], display, options[display][1], Paper.INK)
	edit.update_code_completion_options(false)
