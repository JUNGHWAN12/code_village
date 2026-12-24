class_name ValueView
extends Control
## What the robot remembers, written as Python does, with pictures of the crops above it: the values alone,
## in lines that fit the width of this control. ValueStrip puts a title, buttons and the log around it.

## After show_values(), clear() or a new size has arranged the values anew.
signal arranged
## Another number of values did not fit.
signal hidden_changed(count: int)

const HEIGHT := 104.0
const WRITING := 84.0  # the part for lines of text; the pictures and their text reach further down, away from the lawn
const MARGIN := 12.0  # kept free at the right end
const TEXT_SIZE := 20
const LINE := 28.0
const LINES := 3
const GAP := 34.0  # between two values, with a line in the middle
const GAP_THINGS := 60.0  # the same when there are pictures above them
const ALL_WIDTH := 78.0  # kept free for a button "외 3개"
const PICTURES := 6  # more would be a crowd
const THINGS: PackedStringArray = ["apple", "carrot", "corn"]
## Items written of a long value; the first one that lets all values fit is taken.
const SHORTER: Array[int] = [12, 8, 5, 3, 2]
const LETTERS := 60  # of a text
const LETTERS_SHORT := 24
const MARK_SECONDS := 1.6  # the marker on a new value; it fades in the last part
const MARK_FADE := 0.5

const THING_SIZE := 62.0  # width of the picture of a single thing
const BOX_CELL := 78.0  # pixels for a cell of the box pictures
const BOX_FOOT := 74.0  # the boxes stand right above the text
const CARD_PAPER := Color("#F9E1A2")

## The function whose values these are, "" outside of all.
var scope: String = ""

var _values: Array = []  # [{"name", "value", "text", "key"}]
var _seen: Dictionary = {}  # "scope name" -> its text when it was last on show
var _changes: Dictionary = {}  # the same key -> number of the change, the newest is the biggest
var _changed_at: Dictionary = {}  # the same key -> msec
var _change: int = 0
var _had_marks: bool = false  # in the frame before

var _shown: Array = []  # of _values, with "text" as written
var _hidden: int = 0
var _pieces: Array = []  # {"value": index in _shown, "text", "x", "line", "first"}
var _things: Array = []  # {"name", "thing", "key", "value", "x"}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(640, HEIGHT)
	resized.connect(arrange)
	tree_entered.connect(arrange)  # a size set before is not told by `resized`


# --- Values ---------------------------------------------------------------------


## CodeInterpreter.visible_values(). May come in every frame: nothing happens while the values stay the same.
func show_values(state: Dictionary) -> void:
	var now := String(state["scope"])
	var values: Array = []
	var news: bool = now != scope or state["values"].size() != _values.size()
	for one: Dictionary in state["values"]:
		var name := String(one["name"])
		var key := now + " " + name
		var text := CodeInterpreter.short_repr(one["value"], SHORTER[0], LETTERS)
		if _seen.get(key) != text:
			_seen[key] = text
			_change += 1
			_changes[key] = _change
			_changed_at[key] = Time.get_ticks_msec()
			news = true
		values.append({"name": name, "value": one["value"], "text": text, "key": key})
	if not news and values.map(func(v: Dictionary) -> String: return v["key"]) == _values.map(func(v: Dictionary) -> String: return v["key"]):
		_values = values  # what changed is too far back in a long value to be written, but the sheet shows it
		return
	scope = now
	_values = values
	arrange()


## Nothing remembered.
func clear() -> void:
	scope = ""
	_values = []
	_seen.clear()
	_changes.clear()
	_changed_at.clear()
	arrange()


## The values as written, and "외 2개" for those that had no room.
func fitted() -> Array[String]:
	var out: Array[String] = []
	for one: Dictionary in _shown:
		out.append("%s = %s" % [one["name"], one["text"]])
	if _hidden > 0:
		out.append("외 %d개" % _hidden)
	return out


## Names with the marker: the values that changed a moment ago.
func marked() -> Array[String]:
	var out: Array[String] = []
	for one: Dictionary in _values:
		if _mark_strength(one["key"]) > 0.0:
			out.append(one["name"])
	return out


## [{"name", "thing", "key", "value"}]: the things above the text. Without a key it is a word or part of a
## list; with one it stands in a box.
func pictures() -> Array:
	return _things.map(func(p: Dictionary) -> Dictionary:
		return {"name": p["name"], "thing": p["thing"], "key": p["key"], "value": p["value"]})


func line_count() -> int:
	return 0 if _pieces.is_empty() else int(_pieces[-1]["line"]) + 1


## Where the pieces of text are.
func line_rects() -> Array:
	return _pieces.map(func(p: Dictionary) -> Rect2:
		return Rect2(p["x"], _line_top(p["line"]), _wide(p["text"]), LINE))


## Nothing to write: no values, and outside of all functions.
func is_empty() -> bool:
	return _values.is_empty() and scope == ""


## How many values did not fit.
func hidden_count() -> int:
	return _hidden


## Where a button for the values without room goes: after the last piece.
func rest_spot() -> Vector2:
	if _pieces.is_empty():
		return Vector2.ZERO
	var last: Dictionary = _pieces[-1]
	return Vector2(last["x"] + _wide(last["text"]) + 10, _line_top(last["line"]) + 2)


## Every value, also those without room, as [name, its text at more length than in the lines].
func all_values() -> Array:
	return _values.map(func(v: Dictionary) -> Array: return [v["name"], CodeInterpreter.short_repr(v["value"], 200, 400)])


func text_of_all() -> String:
	return "\n".join(all_values().map(func(v: Array) -> String: return "%s = %s" % v))


# --- Fitting --------------------------------------------------------------------


func _room() -> float:
	return size.x - MARGIN


## Fits the values into the width again.
func arrange() -> void:
	var before := _hidden
	_fit()
	queue_redraw()
	arranged.emit()
	if _hidden != before:
		hidden_changed.emit(_hidden)


func _fit() -> void:
	_shown = _values
	_hidden = 0
	_things = []
	if _values.is_empty():
		_pieces = []
		return
	_pieces = _flow(_shown, 0.0, GAP_THINGS)
	if line_count() == 1 and _pieces.size() == _shown.size() and _put_things():
		return
	for items in SHORTER:
		var letters := LETTERS if items > SHORTER[-1] else LETTERS_SHORT
		_shown = _values.map(func(v: Dictionary) -> Dictionary: return _shortened(v, items, letters))
		_pieces = _flow(_shown, 0.0)
		if line_count() <= LINES:
			return
	# The values that changed longest ago go first.
	var newest := _values.map(func(v: Dictionary) -> int: return _changes[v["key"]])
	newest.sort()
	var every := _shown
	# A line has room for a certain number at most, so there is no need to try with hundreds.
	var kept := mini(every.size() - 1, 60)
	while kept > 0:
		var oldest: int = newest[-kept]
		_shown = every.filter(func(v: Dictionary) -> bool: return _changes[v["key"]] >= oldest)
		_pieces = _flow(_shown, ALL_WIDTH)
		if line_count() <= LINES:
			break
		kept -= 1
	if kept == 0:
		_shown = [_cut_off(every.filter(func(v: Dictionary) -> bool: return _changes[v["key"]] == newest[-1])[0])]
		_pieces = _flow(_shown, ALL_WIDTH if every.size() > 1 else 0.0)
	_hidden = every.size() - _shown.size()


func _shortened(one: Dictionary, items: int, letters: int) -> Dictionary:
	var out := one.duplicate()
	out["text"] = CodeInterpreter.short_repr(one["value"], items, letters)
	return out


## A value that is too long even alone. The longer one of its name and its text gives way.
func _cut_off(one: Dictionary) -> Dictionary:
	var out := one.duplicate()
	while true:
		_pieces = _flow([out], ALL_WIDTH)
		var part := "name" if out["name"].length() > out["text"].length() else "text"
		var left: String = out[part].trim_suffix("…")
		if line_count() <= LINES or left.length() < 2:
			break
		out[part] = left.substr(0, int(left.length() * 0.8)) + "…"
	return out


## The values in lines, in pieces of one line each. The last line keeps `spare` free.
func _flow(values: Array, spare: float, gap: float = GAP) -> Array:
	var out: Array = []
	var x := 0.0
	var line := 0
	for i in values.size():
		var text: String = "%s = %s" % [values[i]["name"], values[i]["text"]]
		var room := _room() - (spare if i == values.size() - 1 else 0.0)
		if x > 0.0 and x + _wide(text) > room:
			x = 0.0
			line += 1
			if line > LINES:
				return out + [{"value": i, "text": text, "x": 0.0, "line": line, "first": true}]  # too much anyway
		var first := true
		while true:
			var piece := _first_line(text, room - x)
			out.append({"value": i, "text": piece, "x": x, "line": line, "first": first})
			x += _wide(piece)
			text = text.substr(piece.length())
			if text == "":
				break
			first = false
			x = 24.0
			line += 1
			if line > LINES:
				return out + [{"value": i, "text": text, "x": x, "line": line, "first": false}]
		x += gap
	return out


## As much of the text as fits, up to a comma if there is one in the second half.
func _first_line(text: String, room: float) -> String:
	if _wide(text) <= room:
		return text
	var font := Paper.font("code_bold")
	var width := 0.0
	for i in text.length():
		width += font.get_char_size(text.unicode_at(i), TEXT_SIZE).x
		if width > room:
			var part := text.substr(0, maxi(i, 1))
			var comma := part.rfind(", ")
			return part.substr(0, comma + 2) if comma > i / 2.0 else part
	return text


func _wide(text: String) -> float:
	return Paper.font("code_bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x


func _line_top(line: int) -> float:
	if not _things.is_empty():
		return HEIGHT - LINE
	return (WRITING - line_count() * LINE) / 2.0 + line * LINE


# --- Things ---------------------------------------------------------------------


## Puts the pictures above the one line of text. False if there are none, too many or too little room.
func _put_things() -> bool:
	var found: Array = []
	for i in _shown.size():
		var one: Dictionary = _shown[i]
		var from: float = _pieces[i]["x"] + _wide("%s = " % one["name"])
		var value: Variant = one["value"]
		if value is String and value in THINGS:
			found.append({"name": one["name"], "thing": value, "key": "", "value": "", "x": from + _wide(one["text"]) / 2.0})
		elif CodeInterpreter._is_box(value):
			_find_in_box(found, one["name"], value, from)
	if found.is_empty() or found.size() > PICTURES:
		return false
	for i in found.size():
		var next: float = found[i + 1]["x"] + (_left_of(found[i + 1])) if i + 1 < found.size() else _room() + 8.0
		if found[i]["x"] + _right_of(found[i]) > next:
			return false
	_things = found
	return true


## The items of a list, or the entries of a dictionary, in the order and at the place where they are written.
func _find_in_box(found: Array, name: String, value: Variant, from: float) -> void:
	var box := CodeInterpreter._box(value, SHORTER[0], CodeInterpreter.RANKED_ENTRIES)
	var items: Array = box["items"]
	var step := 2 if box["pairs"] else 1
	var at := from + _wide(box["open"])
	for i in range(0, items.size(), step):
		var key := CodeInterpreter.short_repr(items[i], SHORTER[0], LETTERS)
		var entry := CodeInterpreter.short_repr(items[i + 1], SHORTER[0], LETTERS) if step == 2 else ""
		var wide := _wide(key + ": " + entry if step == 2 else key)
		if items[i] is String and items[i] in THINGS:
			found.append({"name": name, "thing": items[i], "key": key if step == 2 else "", "value": entry, "x": at + wide / 2.0})
		at += wide + _wide(", ")


## How far a picture reaches from its middle, the shadow left out.
func _left_of(thing: Dictionary) -> float:
	return -22.0 if thing["key"] == "" else -40.0


func _right_of(thing: Dictionary) -> float:
	return 22.0 if thing["key"] == "" else 28.0 + _value_card(thing["value"])


func _value_card(text: String) -> float:
	return maxf(25.0, Paper.font("code_bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 12.0)


# --- Drawing --------------------------------------------------------------------


func _process(_delta: float) -> void:
	var marks := visible and not marked().is_empty()
	if marks or _had_marks:  # once more after the last one
		queue_redraw()
	_had_marks = marks


## 1 for a new value, then less, 0 after a while.
func _mark_strength(key: String) -> float:
	if not _changed_at.has(key):
		return 0.0
	var age: float = (Time.get_ticks_msec() - _changed_at[key]) / 1000.0
	return clampf((MARK_SECONDS - age) / MARK_FADE, 0.0, 1.0)


func _draw() -> void:
	if _values.is_empty():
		draw_string(Paper.font("body"), Vector2(0, 48), "아직 기억하는 값이 없어요.", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Paper.SOFT)
		return
	var font := Paper.font("code_bold")
	for thing: Dictionary in _things:
		if thing["key"] == "":
			_draw_thing(thing)
		else:
			_draw_box(thing)
	for i in _pieces.size():
		var piece: Dictionary = _pieces[i]
		var one: Dictionary = _shown[piece["value"]]
		var at := Vector2(piece["x"], _line_top(piece["line"]))
		var strength := _mark_strength(one["key"])
		if strength > 0.0:
			draw_rect(Rect2(at + Vector2(-4, 3), Vector2(_wide(piece["text"]) + 8, LINE - 5)), Color(Paper.MARKER, strength))
		var foot := at + Vector2(0, (LINE + font.get_ascent(TEXT_SIZE) - font.get_descent(TEXT_SIZE)) / 2.0)
		var named: int = one["name"].length() + 3 if piece["first"] else 0
		for part: Array in _colored(piece["text"], named):
			draw_string(font, foot, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, part[1])
			foot.x += _wide(part[0])
		if piece["first"] and i > 0 and piece["x"] > 0.0:
			var x: float = at.x - (GAP / 2.0 if _things.is_empty() else GAP_THINGS / 2.0)
			var top := at.y + 4 if _things.is_empty() else 12.0
			draw_polyline([Vector2(x, top), Vector2(x - 0.8, (top + at.y + LINE) / 2.0), Vector2(x + 0.2, at.y + LINE - 4)], Color(Paper.PENCIL, 0.6), 1.4, true)


## The text cut into [text, color]: names, commas and colons are ink, values have the color of values.
static func _colored(text: String, named: int) -> Array:
	var out: Array = [[text.substr(0, named), Paper.INK]]
	var quote := ""
	for i in range(named, text.length()):
		var c := text[i]
		var color := Paper.VALUE
		if quote != "":
			if c == quote and text[i - 1] != "\\":
				quote = ""
		elif c in "\"'":
			quote = c
		elif c in ",:":
			color = Paper.INK
		if out[-1][1] == color:
			out[-1][0] += c
		else:
			out.append([c, color])
	return out


func _draw_thing(thing: Dictionary) -> void:
	var picture: String = "icon_" + thing["thing"]
	var info := Sprites.info(picture)
	var scale_: float = THING_SIZE / info["w"]
	var box: Rect2 = info["box"]
	# The middle of the thing itself over the middle of its word.
	var corner := Vector2(thing["x"] - box.get_center().x * scale_, BOX_FOOT - 4 - box.end.y * scale_)
	draw_texture_rect(Sprites.kept(picture), Rect2(corner, Vector2(info["w"], info["h"]) * scale_), false)


func _draw_box(thing: Dictionary) -> void:
	var picture: String = "box_" + thing["thing"]
	var info := Sprites.info(picture)
	var scale_: float = BOX_CELL / info["cell"]
	var box := Rect2(info["box"].position * scale_, info["box"].size * scale_)
	var corner := Vector2(thing["x"] - box.get_center().x, BOX_FOOT - box.end.y)
	draw_texture_rect(Sprites.kept(picture), Rect2(corner, Vector2(info["w"], info["h"]) * scale_), false)
	var font := Paper.font("code_bold")
	# The label on the front.
	var wide := font.get_string_size(thing["key"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8
	var label := Rect2(thing["x"] - wide / 2.0, BOX_FOOT - 31, wide, 19)
	draw_rect(Rect2(label.position + Vector2(0, 1), label.size), Color(0.27, 0.18, 0.06, 0.35))
	draw_rect(label, Color.WHITE)
	draw_string(font, label.position + Vector2(4, 15), thing["key"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Paper.VALUE)
	# The value on a card beside it.
	var card := Rect2(0, 0, _value_card(thing["value"]), 27)
	draw_set_transform(Vector2(thing["x"] + 28, BOX_FOOT - 69), deg_to_rad(3.0))
	draw_rect(Rect2(card.position + Vector2(0.5, 1.5), card.size), Color(0.16, 0.2, 0.27, 0.3), true, -1.0, true)
	draw_rect(card, CARD_PAPER, true, -1.0, true)
	var value_wide := font.get_string_size(thing["value"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2((card.size.x - value_wide) / 2.0, 20), thing["value"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Paper.VALUE)
	draw_set_transform(Vector2.ZERO)
