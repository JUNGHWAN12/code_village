class_name Paper
extends RefCounted
## The paper look: colors, fonts, the pencil outline, and how level texts turn into rich text.

const PAPER := Color("#FBFCFA")
const INK := Color("#22304A")
const SOFT := Color("#4E586E")
const PENCIL := Color("#4A5268")
const TEAL := Color("#0B7F7B")
## Numbers over a goal, and errors.
const CORAL := Color("#B4432E")
## The name tag of the chapter being played.
const CHAPTER_TAG := Color("#096E6A")
const CODE_BG := Color("#132747")
const CODE_TEXT := Color("#E8EEFB")
const LINE_NO := Color("#9AA6C1")
## Values written on paper.
const VALUE := Color("#7E5200")
const MARKER_HTML: String = "#FBDF86"
const MARKER := Color(MARKER_HTML)
const RUN_LINE := Color("#4A4A3E")
const RUN_EDGE := Color("#FFC83D")
## Behind selected code. Dark enough for every color of the code, and violet so that it shows on the blue.
const SELECTION := Color("#54276E")
## Letters in the code editor, by kind of command.
const CODE_KIND: Dictionary = {
	CommandCards.COMMAND: Color("#7DE8D8"),
	CommandCards.CHECK: Color("#9CCBFF"),
	CommandCards.FLOW: Color("#FFAE9B"),
	CommandCards.VALUE: Color("#FFD27A"),
}
## The paper of the command cards, by kind.
const CARD_KIND: Dictionary = {
	CommandCards.COMMAND: Color("#BDE6DF"),
	CommandCards.CHECK: Color("#C9DDF6"),
	CommandCards.FLOW: Color("#F8CFC4"),
	CommandCards.VALUE: Color("#F9E1A2"),
}

## Makes lines break between words. Plain "ko" may break inside a Korean word.
const LANGUAGE: String = "ko@lw=phrase"
const BODY_SIZE: int = 18
const LINE_WIDTH: float = 540.0  # of a request
## Between the lines of a text block: 28 px from line to line at 18 px.
const LINE_GAP: int = 5
const NO_BREAK_SPACE := "\u00a0"
const WORD_JOINER := "\u2060"  # has no width; no line break here

const FOLDER: String = "res://fonts/"
const ROLE_FILES: Dictionary = {
	"title": "NanumSquareRoundEB.ttf",
	"body": "Pretendard-Medium.otf",
	"bold": "Pretendard-Bold.otf",
	"face": "Pretendard-ExtraBold.otf",
	"code": "D2Coding-Regular.ttf",
	"code_bold": "D2Coding-Bold.ttf",
}
## Where a letter comes from when the font of the role does not have it.
const ROLE_FALLBACKS: Dictionary = {
	"title": ["face", "code_bold"],
	"body": ["code"],
	"bold": ["code_bold"],
	"face": ["code_bold"],
}

static var _fonts: Dictionary = {}
static var _theme: Theme


## Roles: "title" (titles, buttons, name tags: fixed phrases only), "body", "bold", "face" (the
## robot's screen), "code", "code_bold".
static func font(role: String) -> Font:
	if not _fonts.has(role):
		var made: FontFile = GameFiles.fetch(FOLDER + ROLE_FILES[role])
		if role == "title":
			made = _without_blanks(made)
		var others: Array[Font] = []
		for other in ROLE_FALLBACKS.get(role, []):
			others.append(font(other))
		made.fallbacks = others
		_fonts[role] = made
	return _fonts[role]


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var out := Theme.new()
	out.default_font = font("body")
	out.default_font_size = BODY_SIZE
	out.set_color("font_color", "Label", INK)

	out.set_font("normal_font", "RichTextLabel", font("body"))
	out.set_font("bold_font", "RichTextLabel", font("bold"))
	out.set_font("mono_font", "RichTextLabel", font("code"))
	out.set_font_size("normal_font_size", "RichTextLabel", BODY_SIZE)
	out.set_font_size("bold_font_size", "RichTextLabel", BODY_SIZE)
	out.set_font_size("mono_font_size", "RichTextLabel", _code_size(BODY_SIZE))
	out.set_color("default_color", "RichTextLabel", INK)
	out.set_constant("line_separation", "RichTextLabel", LINE_GAP)

	# The outline of a button is drawn with sketch(), so its boxes are only margins.
	out.set_font("font", "Button", font("title"))
	out.set_font_size("font_size", "Button", BODY_SIZE)
	for state in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		out.set_color(state, "Button", INK)
	out.set_color("font_hover_color", "Button", TEAL)
	out.set_color("font_disabled_color", "Button", SOFT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		out.set_stylebox(state, "Button", _margins(StyleBoxEmpty.new(), 10, 4))
	var ring := _flat(Color.TRANSPARENT, 9)
	ring.border_color = TEAL
	ring.set_border_width_all(2)
	out.set_stylebox("focus", "Button", ring)

	for type in ["CodeEdit", "TextEdit", "LineEdit"]:
		out.set_font("font", type, font("code"))
		out.set_font_size("font_size", type, 19)
		out.set_color("font_color", type, CODE_TEXT)
		out.set_color("font_placeholder_color", type, LINE_NO)
		out.set_color("caret_color", type, RUN_EDGE)
		out.set_color("selection_color", type, SELECTION)
		# Read-only while a program runs, and it must look the same then.
		out.set_color("font_uneditable_color" if type == "LineEdit" else "font_readonly_color", type, CODE_TEXT)
		var box := _margins(_flat(CODE_BG, 7), 12, 6)
		out.set_stylebox("normal", type, box)
		out.set_stylebox("read_only", type, box)
		out.set_stylebox("focus", type, StyleBoxEmpty.new())
	out.set_color("line_number_color", "CodeEdit", LINE_NO)
	out.set_constant("line_spacing", "CodeEdit", 10)  # 32 px from line to line

	# A thin bar, on paper and on the dark blue of the code.
	for type in ["VScrollBar", "HScrollBar"]:
		for state in ["scroll", "scroll_focus"]:
			out.set_stylebox(state, type, _margins(StyleBoxEmpty.new(), 4, 4))  # the width of the bar
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			out.set_stylebox(state, type, _margins(_flat(Color(LINE_NO, 0.6 if state == "grabber" else 1.0), 4), 4, 4))

	out.set_stylebox("panel", "TooltipPanel", _margins(_flat(INK, 4), 10, 6))
	out.set_color("font_color", "TooltipLabel", PAPER)
	out.set_font_size("font_size", "TooltipLabel", 16)
	_theme = out
	return _theme


## A text block for rich(), with the sizes and line breaks line_count() works with.
static func label(size: int) -> RichTextLabel:
	var out := RichTextLabel.new()
	out.theme = theme()
	out.bbcode_enabled = true
	out.fit_content = true
	out.scroll_active = false
	out.language = LANGUAGE
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.add_theme_font_size_override("normal_font_size", size)
	out.add_theme_font_size_override("bold_font_size", size)
	out.add_theme_font_size_override("mono_font_size", _code_size(size))
	return out


## The pencil line around everything that can be pressed: drawn twice, never quite straight. The
## same `seed_value` gives the same line. A transparent `fill` leaves the inside alone. A button that
## is `disabled` for now gets a lighter line.
static func sketch(on: CanvasItem, rect: Rect2, fill: Color, thin: bool, seed_value: int, disabled: bool = false) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var line := _wobbly(rect, thin, 0.9 if thin else 1.1, rng)
	if fill.a > 0.0:
		on.draw_colored_polygon(line.slice(0, -1), fill)
	var strength := 0.4 if disabled else 1.0
	on.draw_polyline(line, Color(PENCIL, strength), 1.25 if thin else 1.7, true)
	on.draw_polyline(_wobbly(rect, thin, 1.3 if thin else 1.9, rng), Color(PENCIL, 0.45 * strength), 0.6 if thin else 0.9, true)


## Level texts as rich text: every highlight color becomes the one yellow marker, and code gets
## the code font. A text without [code] tags has its code found by itself. Any other bracket is a letter.
## Code that fits on a line of this width is not broken: for another width or size than that of a request,
## say so here and in line_count(). plain() gives the letters back as they were.
static func rich(text: String, width: float = LINE_WIDTH, size: int = BODY_SIZE) -> String:
	var out := ""
	for part in _whole(_parts(text), width, size):
		var written: String = part["text"].replace("[", "[lb]")
		if part["code"]:
			written = "[code]%s[/code]" % written
		if part["marked"]:
			written = "[bgcolor=%s]%s[/bgcolor]" % [MARKER_HTML, written]
		out += written
	return out


## Text out of a rich() block, as it was written: without what keeps code together.
static func plain(text: String) -> String:
	return text.replace(NO_BREAK_SPACE, " ").replace(WORD_JOINER, "")


## How many lines a level text takes in a label() of this width.
static func line_count(text: String, width: float, size: int) -> int:
	var block := TextParagraph.new()
	block.width = width
	block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE \
			| TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	for part in _whole(_parts(text), width, size):
		if part["code"]:
			block.add_string(part["text"], font("code"), _code_size(size), LANGUAGE)
		else:
			block.add_string(part["text"], font("body"), size, LANGUAGE)
	return block.get_line_count()


## The same parts, with code that fits on one line written so that no line can break in it.
static func _whole(parts: Array[Dictionary], width: float, size: int) -> Array[Dictionary]:
	var marks := RegEx.create_from_string("([-/!?)\\]}])(?=.)")  # a line may also break behind these
	for part in parts:
		var code: String = part["text"]
		if part["code"] and font("code").get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, _code_size(size)).x <= width:
			part["text"] = marks.sub(code, "$1" + WORD_JOINER, true).replace(" ", NO_BREAK_SPACE)
	return parts


## WCAG contrast ratio, 1 to 21.
static func contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


## The text cut into [{"text", "code", "marked"}], with the [code] and [color] tags taken out.
static func _parts(text: String) -> Array[Dictionary]:
	var parts := _tagged_parts(text)
	if text.contains("[code]"):
		return parts
	var out: Array[Dictionary] = []
	for part in parts:
		var plain: String = part["text"]
		var at := 0
		for run in _code_runs(plain):
			if run.x > at:
				out.append({"text": plain.substr(at, run.x - at), "code": false, "marked": part["marked"]})
			out.append({"text": plain.substr(run.x, run.y - run.x), "code": true, "marked": part["marked"]})
			at = run.y
		if at < plain.length():
			out.append({"text": plain.substr(at), "code": false, "marked": part["marked"]})
	return out


## Where the code is in a text without tags, as [start, end) pairs: runs of ASCII with a bracket, a
## quote, "=" or "_" in them, without the punctuation of the sentence around them.
static func _code_runs(text: String) -> Array[Vector2i]:
	var ascii := RegEx.create_from_string("[ -~]+")
	var sign := RegEx.create_from_string("[()\\[\\]{}=_\"']")
	var word := RegEx.create_from_string("^\\(\\w+\\)$")  # 배달(deliver)
	var out: Array[Vector2i] = []
	for found in ascii.search_all(_without_prose_marks(text)):
		var start := found.get_start()
		var end := found.get_end()
		while start < end and text[start] in " .,:;!?/" and not (text[start] == "." and start + 1 < end and _is_letter(text[start + 1])):
			start += 1
		while start < end and text[end - 1] in " .,:;!?/":
			end -= 1
		var run := text.substr(start, end - start)
		if sign.search(run) != null and word.search(run) == null:
			out.append(Vector2i(start, end))
	return out


## The text with "·" for every character that belongs to the sentence and not to code: brackets and
## quotes around Korean or without their other half, and the full stop between two sentences. What opens
## inside code is code up to its partner; Korean in there becomes "x".
static func _without_prose_marks(text: String) -> String:
	var out := text
	var korean := RegEx.create_from_string("[^ -~]")
	var open: Array[int] = []
	var at := 0
	while at < text.length():
		var c := text[at]
		var partner := _partner(text, at) if _opens_in_code(text, at) else -1
		if partner >= 0:
			out = out.substr(0, at) + korean.sub(text.substr(at, partner - at), "x", true) + out.substr(partner)
			at = partner
		elif c in "\"'" and out[at] == c:
			var end := text.find(c, at + 1)
			if end >= 0 and korean.search(text.substr(at, end - at)) == null:
				at = end  # A string: nothing in it counts.
			else:
				out[at] = "·"
				if end >= 0:
					out[end] = "·"
		elif c in "([{":
			open.append(at)
		elif c in ")]}":
			if open.is_empty() or not text[open[-1]] + c in ["()", "[]", "{}"]:
				out[at] = "·"
			elif korean.search(text.substr(open[-1], at - open[-1])) != null:
				out[open.pop_back()] = "·"
				out[at] = "·"
			else:
				open.pop_back()
		elif c == "." and text.substr(at + 1, 1) == " ":
			out[at] = "·"
		at += 1
	for bracket in open:
		out[bracket] = "·"
	return out


## Whether a bracket or quote opens here right behind code: say(", f", n = ".
static func _opens_in_code(text: String, at: int) -> bool:
	if at == 0 or not text[at] in "\"'([{":
		return false
	var before := text[at - 1]
	return before in "_)]" or (before >= "0" and before <= "9") or (before.to_lower() >= "a" and before.to_lower() <= "z") \
			or text.substr(0, at).ends_with("= ")


## Where the bracket or quote at `at` closes, or -1.
static func _partner(text: String, at: int) -> int:
	if text[at] in "\"'":
		return text.find(text[at], at + 1)
	var closing := ""
	while at >= 0 and at < text.length():
		var c := text[at]
		if c in "\"'":
			at = text.find(c, at + 1)
			if at < 0:
				return -1
		elif c in "([{":
			closing = ")]}"["([{".find(c)] + closing
		elif c in ")]}":
			if c != closing[0]:
				return -1
			closing = closing.substr(1)
			if closing == "":
				return at
		at += 1
	return -1


static func _is_letter(c: String) -> bool:
	return c == "_" or c.to_lower() != c.to_upper()


static func _tagged_parts(text: String) -> Array[Dictionary]:
	var tags := RegEx.create_from_string("(?s)\\[code\\](.*?)\\[/code\\]|\\[color=[^\\]]*\\]|\\[/color\\]")
	var out: Array[Dictionary] = []
	var marked := false
	var at := 0
	for found in tags.search_all(text):
		if found.get_start() > at:
			out.append({"text": text.substr(at, found.get_start() - at), "code": false, "marked": marked})
		at = found.get_end()
		if found.get_string().begins_with("[code]"):
			out.append({"text": found.get_string(1), "code": true, "marked": marked})
		else:
			marked = found.get_string().begins_with("[color=")
	if at < text.length():
		out.append({"text": text.substr(at), "code": false, "marked": marked})
	return out


## Code letters look bigger than the letters around them. No letter goes under 16.
static func _code_size(size: int) -> int:
	return maxi(16, size - 1)


static func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = color
	out.set_corner_radius_all(radius)
	return out


static func _margins(box: StyleBox, x: float, y: float) -> StyleBox:
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, x)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, y)
	return box


## A closed line around `rect` with bent sides and rounded corners, every point off by up to `wobble`.
static func _wobbly(rect: Rect2, thin: bool, wobble: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var w := rect.size.x
	var h := rect.size.y
	var r := minf(4.0 if thin else 9.0, minf(w, h) / 3.0)
	wobble = minf(wobble, r / 2.0)
	var off := func(x: float, y: float) -> Vector2:
		return rect.position + Vector2(x + rng.randf_range(-wobble, wobble), y + rng.randf_range(-wobble, wobble))
	# From the end of the top left corner clockwise: [bend, end] pairs, and straight ends alone.
	var start: Vector2 = off.call(r, 0)
	var points := PackedVector2Array([start])
	_bend(points, off.call(w / 2, 0), off.call(w - r, 0))
	_bend(points, off.call(w, 0), off.call(w, r))
	points.append(off.call(w, h - r))
	_bend(points, off.call(w, h), off.call(w - r, h))
	_bend(points, off.call(w / 2, h), off.call(r, h))
	_bend(points, off.call(0, h), off.call(0, h - r))
	points.append(off.call(0, r))
	_bend(points, off.call(0, 0), start)
	return points


static func _bend(points: PackedVector2Array, bend: Vector2, end: Vector2) -> void:
	var start := points[-1]
	for i in range(1, 9):
		points.append(start.bezier_interpolate(start.lerp(bend, 2.0 / 3.0), end.lerp(bend, 2.0 / 3.0), end, i / 8.0))


## NanumSquareRound claims every Hangul syllable but draws only 2,479. The rest are empty glyphs, so
## the text server would show a gap and never look in the fallback fonts. This is the same font with
## a character table (cmap, format 12) that leaves them out. It lives in memory only: the license
## does not let a changed file keep the name.
static func _without_blanks(source: FontFile) -> FontFile:
	var data := source.data
	var entries := {}
	for i in _u16(data, 4):
		var entry := 12 + 16 * i
		entries[data.slice(entry, entry + 4).get_string_from_ascii()] = entry
	# Only for TrueType outlines with long glyph offsets (indexToLocFormat 1).
	if not entries.has("loca") or _u16(data, _u32(data, entries["head"] + 8) + 50) != 1:
		return source
	var glyphs: int = _u32(data, entries["loca"] + 8)
	var groups: Array[PackedInt32Array] = []  # first letter, last letter, glyph of the first
	for letter in source.get_supported_chars():
		var c := letter.unicode_at(0)
		var glyph := source.get_glyph_index(BODY_SIZE, c, 0)
		if c >= 0xAC00 and c <= 0xD7A3 and _u32(data, glyphs + 4 * glyph) == _u32(data, glyphs + 4 * glyph + 4):
			continue
		if not groups.is_empty() and groups[-1][1] == c - 1 and groups[-1][2] + c - groups[-1][0] == glyph:
			groups[-1][1] = c
		else:
			groups.append(PackedInt32Array([c, c, glyph]))
	var numbers: Array = [1, 3 << 16 | 10, 12, 12 << 16, 16 + 12 * groups.size(), 0, groups.size()]
	for group in groups:
		numbers.append_array(group)
	var table := PackedByteArray()
	for number: int in numbers:
		table.append_array([number >> 24 & 0xFF, number >> 16 & 0xFF, number >> 8 & 0xFF, number & 0xFF])
	while data.size() % 4 != 0:
		data.append(0)
	_put_u32(data, entries["cmap"] + 8, data.size())
	_put_u32(data, entries["cmap"] + 12, table.size())
	data.append_array(table)
	var out := FontFile.new()
	out.data = data
	out.antialiasing = source.antialiasing
	out.hinting = source.hinting
	out.subpixel_positioning = source.subpixel_positioning
	out.disable_embedded_bitmaps = source.disable_embedded_bitmaps
	return out


static func _u16(data: PackedByteArray, at: int) -> int:
	return data[at] << 8 | data[at + 1]


static func _u32(data: PackedByteArray, at: int) -> int:
	return _u16(data, at) << 16 | _u16(data, at + 2)


static func _put_u32(data: PackedByteArray, at: int, value: int) -> void:
	for i in 4:
		data[at + i] = value >> (24 - 8 * i) & 0xFF
