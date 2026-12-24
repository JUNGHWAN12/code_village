class_name LevelScreen
extends Control
## The screen of one level: the code and its buttons on the left, the villager's request, the village and
## what the robot remembers on the right. It shows what it is told and collects the signals; running and
## judging is not done here.

signal run_pressed
signal step_pressed
signal fast_pressed
signal reset_pressed
signal list_pressed
signal mute_pressed
## The hint button, or a click on the villager while nothing runs.
signal hint_pressed
signal book_pressed
signal speed_changed(value: float)
signal code_changed
signal sheet_opened
## `place` could not be pressed while the sheet was there.
signal sheet_closed(place: Rect2)

## The places are those of a window of this size. What a window has more goes to the village and, in height,
## to the editor too.
const BASE := Vector2(1600, 900)
const LEFT := 28.0
const LEFT_WIDTH := 592.0
const TOP_ROW := 34.0
const STARS_TOP := 94.0
const CODE_TOP := 152.0
const CARDS_TOP := 584.0
const CARDS_TOP_FOLDED := 712.0
const FOOT_TOP := 776.0
const FOLD_LINE := 643.0
const VILLAGE := Rect2(672, 206, 905, 560)
const HINT_PAPER := Color("#FBE59A")
const SLOWEST := 0.5
const FASTEST := 10.0
const FIRST_STEP_RUN := "이제 [실행]을 눌러요."

var code := CodePanel.new()
var cards := CardPanel.new()
var request := RequestPanel.new()
var values := ValueStrip.new()
var stage := Stage.new()
var result := ResultCard.new()
var book := CommandBook.new(stage, code)
## How many times faster than normal.
var speed: float:
	get:
		return _speed.value
	set(value):
		_speed.value = value

var _level: int = -1
var _goals: Array[Dictionary] = []
var _mask: int = 0  # the stars earned
var _lines: int = 0
var _count: int = 0
var _running: bool = false
var _sheets: Array[PaperSheet] = []  # of these only one is open
var _first_step_args: Array = []
var _clicked_at := Vector2.INF  # the mouse went down here

var _list := PaperButton.new("지도", "map", 21)
var _title := Label.new()
var _hint := PaperButton.new("힌트", "bulb", 20)
var _mute := PaperButton.new("", "sound", 22)
var _stars := Control.new()
var _run := RunButton.new()
var _step := PaperButton.new("한 단계")
var _fast := PaperButton.new("빨리")
var _reset := PaperButton.new("처음으로", "back", 19)
var _speed := HSlider.new()
var _speed_words := Control.new()
var _meter := Meter.new()


func _init() -> void:
	theme = Paper.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.add_theme_font_override("font", Paper.font("title"))
	_title.add_theme_font_size_override("font_size", 28)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.fill = HINT_PAPER
	for button: PaperButton in [_step, _fast, _reset]:
		button.add_theme_font_size_override("font_size", 19)
	_reset.add_theme_constant_override("h_separation", 5)
	_set_up_speed()
	for drawn: Control in [_stars, _speed_words]:
		drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	_speed_words.draw.connect(_draw_speed)
	# The village first: roofs and shadows go under everything else. The cards after the code: they open over it.
	for part: Control in [stage, _list, _title, _hint, _mute, _stars, code, cards, _run, _step, _fast, _reset, _speed_words, _speed,
			request, _meter, values, result]:
		add_child(part)
	add_child(book)
	_tips()
	_connect()
	set_running(false, false)


func _tips() -> void:
	_list.tooltip_text = "다른 레벨을 골라요"
	_hint.tooltip_text = "마을 사람에게 힌트를 물어봐요"
	_step.tooltip_text = "한 번에 하나씩 실행해요 (F6)"
	_reset.tooltip_text = "실행을 멈추고 처음 상태로 돌아가요 (Esc)"


func _connect() -> void:
	_list.pressed.connect(list_pressed.emit)
	_hint.pressed.connect(hint_pressed.emit)
	_mute.pressed.connect(mute_pressed.emit)
	# After a click the keyboard goes to the code, so that Space or Enter does not start the program again.
	for button: Button in [_run, _step, _fast]:
		button.pressed.connect(code.edit.grab_focus)
	_run.pressed.connect(run_pressed.emit)
	_step.pressed.connect(step_pressed.emit)
	_fast.pressed.connect(fast_pressed.emit)
	_reset.pressed.connect(reset_pressed.emit)
	_speed.value_changed.connect(func(value: float) -> void:
		_speed_words.queue_redraw()
		_speed.tooltip_text = _speed_tip()
		speed_changed.emit(value))
	code.code_changed.connect(code_changed.emit)
	cards.picked.connect(code.insert)
	cards.folded_changed.connect(_lay_out)
	cards.book_pressed.connect(book_pressed.emit)
	request.book_pressed.connect(func() -> void: book.open_banned(_level))
	for sheet: PaperSheet in [result, book, values.all_sheet(), cards.kind_sheet()]:
		share(sheet)
	request.mood_changed.connect(stage.villager.mood)
	stage.villager.mood_changed.connect(request.show_mood)
	stage.villager_pressed.connect(func() -> void:
		if not _running:
			hint_pressed.emit())
	result.resized.connect(_place_result)
	result.visibility_changed.connect(_place_result)
	resized.connect(_lay_out)


## From now on `sheet` gives way to the other sheets and they to it. The code has the focus when none is left.
func share(sheet: PaperSheet) -> void:
	_sheets.append(sheet)
	sheet.opened.connect(_on_sheet_opened.bind(sheet))
	sheet.closed.connect(_on_sheet_closed.bind(sheet))


func sheet_open() -> bool:
	return _sheets.any(func(sheet: PaperSheet) -> bool: return sheet.visible)


## Without choosing anything on them.
func close_sheets(except: PaperSheet = null) -> void:
	for sheet in _sheets:
		if sheet != except:
			sheet.dismiss()


func _on_sheet_opened(sheet: PaperSheet) -> void:
	close_sheets(sheet)
	request.set_intro_paused(true)
	sheet_opened.emit()


func _on_sheet_closed(sheet: PaperSheet) -> void:
	var place := sheet.get_global_rect()
	if sheet == result:
		place = place.merge(stage.area)  # a press there closes it and goes no further
	elif sheet.beside != null:
		place = place.merge(sheet.beside.get_global_rect())
	sheet_closed.emit(place)
	if not sheet_open():
		request.set_intro_paused(false)
		if code.is_visible_in_tree():
			code.edit.grab_focus()


## After a click on a button or on the speed the pupil can type on. A key leaves the focus on the button.
func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_clicked_at = event.position
		return
	# The button has the focus since the press and does its work after this. That may move or hide it.
	var clicked := get_viewport().gui_get_focus_owner()
	if (clicked is BaseButton or clicked is Slider) and is_ancestor_of(clicked) and clicked.get_global_rect().has_point(_clicked_at) \
			and not _sheets.any(func(sheet: PaperSheet) -> bool: return sheet.is_ancestor_of(clicked)):
		_leave_button.call_deferred(clicked)
	_clicked_at = Vector2.INF


## Unless it has opened a sheet, or the result is still there, behind which nobody types.
func _leave_button(button: Control) -> void:
	if not code.is_visible_in_tree() or result.visible or values.all_sheet().visible:
		return
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now == null or owner_now == button:
		code.edit.grab_focus()


## Opens a level: names, stars, cards, request. The map comes with stage.show_map() after this, the code
## with code.text. `goals` are Levels.star_goals(), `mask` the stars earned before.
func show_level(index: int, goals: Array[Dictionary], mask: int) -> void:
	_level = index
	_title.text = Levels.title(index)
	code.set_level(Levels.ALL[index])
	code.clear_marks()
	code.clear_log()
	cards.show_cards(index)
	_first_step_args.clear()
	_run.pulsing = false
	request.show_request(index)
	values.clear_log()
	values.clear()
	set_stars(goals, mask)
	_lay_out()


## After a run, or for a map with other goals.
func set_stars(goals: Array[Dictionary], mask: int) -> void:
	_goals = goals
	_mask = mask
	_stars.queue_redraw()


## `stepping`: the program waits for the next step, so it can also go on by itself.
func set_running(running: bool, stepping: bool) -> void:
	_running = running
	_run.text = "계속" if running else "실행"
	_run.disabled = running and not stepping
	_run.tooltip_text = "이어서 실행해요 (F5)" if running else "코드를 실행해요 (F5, Ctrl+Enter)"
	_fast.text = "끝까지" if running else "빨리"
	_fast.tooltip_text = "남은 부분을 움직임 없이 끝내요 (F7)" if running else "움직임 없이 바로 결과를 봐요 (F7)"
	_list.disabled = running
	code.editable = not running
	cards.disabled = running
	stage.villager_pressable = not running
	_refresh_first_step()


## First-step guidance for level 1, shown under the move() card.
## `outcome` of the last run of the current text: "" (not run since last change),
## "short" (finished without error, short of the goal), or "other" (error or stopped).
static func first_step(solved: bool, running: bool, starter: bool, outcome: String) -> String:
	if solved or running:
		return ""
	if starter and outcome != "short":
		return "눌러서 한 줄 더 넣어요."
	if outcome == "":
		return FIRST_STEP_RUN
	if outcome == "short":
		return "다시 실행하면 출발한 칸부터 시작해요. 한 줄 더 넣어 볼까요?"
	return ""


func set_first_step(solved: bool, starter: bool, outcome: String) -> void:
	_first_step_args = [solved, starter, outcome]
	_refresh_first_step()


func _refresh_first_step() -> void:
	if _level != 0 or _first_step_args.is_empty():
		cards.note = ""
		_run.pulsing = false
		return
	cards.note = first_step(_first_step_args[0], _running, _first_step_args[1], _first_step_args[2])
	_run.pulsing = not _running and cards.note == FIRST_STEP_RUN


## `count`: commands or executed steps, whichever the third star counts. `map` counts from 0. `picked` are
## the things picked up so far ("apple"), `total` all there are on the map.
func set_counts(lines: int, count: int, map: int, maps: int, picked: Array, total: int) -> void:
	_lines = lines
	_count = count
	_stars.queue_redraw()
	_meter.set_counts(map, maps, picked, total, _things_of(map) if total > Meter.MOST_PICTURES else {})


## One entry for the last line of the editor and for the whole log. Kinds: "info", "value", "true", "false",
## "warn", "error", "ok". The text is shown as it is.
func log_line(text: String, kind: String) -> void:
	code.show_log(text, kind)
	values.add_log(text, kind)


func set_muted(on: bool) -> void:
	_mute.icon = PaperButton.drawing("mute" if on else "sound", 22)
	_mute.tooltip_text = "소리 켜기" if on else "소리 끄기"


## The three stars as shown: [goal, number now, earned, over the goal].
func star_lines() -> Array:
	var out: Array = []
	for i in _goals.size():
		var most := int(_goals[i]["max"])
		var won := _mask & (1 << i) != 0
		match String(_goals[i]["kind"]):
			"clear":
				out.append([Levels.star_text(_goals[i]), "해결했어요" if won else "아직", won, false])
			"lines":
				out.append([Levels.star_text(_goals[i]), "지금 %d줄" % _lines, won, _lines > most])
			_:
				out.append([Levels.star_text(_goals[i]), "지금 %d번" % _count, won, most >= 0 and _count > most])
	return out


func meter() -> Meter:
	return _meter


## {"apple": 8, "carrot": 12}: what lies on a map of this level.
func _things_of(map: int) -> Dictionary:
	var world := GridWorld.new()
	world.load_level(Levels.for_map(Levels.ALL[_level], map))
	var out := {}
	for kind: String in GridWorld.ITEM_NAMES:
		var count := world.apples.values().count(kind)
		if count > 0:
			out[kind] = count
	return out


# --- Layout ---------------------------------------------------------------------


func _lay_out() -> void:
	if not is_inside_tree() or size.x < 1.0 or size.y < 1.0:
		return
	var more := (size - BASE).max(Vector2.ZERO)
	_place(_list, Rect2(LEFT, TOP_ROW, 100, 42))
	_place(_title, Rect2(LEFT + 116, TOP_ROW, LEFT_WIDTH - 116 - 98 - 44 - 32, 42))
	_place(_hint, Rect2(LEFT + LEFT_WIDTH - 98 - 16 - 44, TOP_ROW, 98, 42))
	_place(_mute, Rect2(LEFT + LEFT_WIDTH - 44, TOP_ROW, 44, 42))
	_place(_stars, Rect2(LEFT, STARS_TOP, LEFT_WIDTH, 44))
	code.position = Vector2(LEFT, CODE_TOP)
	code.size.x = LEFT_WIDTH
	code.spare = more.y
	code.set_folded(cards.folded)
	cards.position = Vector2(LEFT, (CARDS_TOP_FOLDED if cards.folded else CARDS_TOP) + more.y)
	var foot := FOOT_TOP + more.y
	_place(_run, Rect2(LEFT, foot, 142, 64))
	_place(_step, Rect2(LEFT + 156, foot + 6, 92, 52))
	_place(_fast, Rect2(LEFT + 262, foot + 6, 84, 52))
	_place(_reset, Rect2(LEFT + 360, foot + 6, 110, 52))
	_place(_speed_words, Rect2(LEFT + 486, foot, 106, 64))
	_place(_speed, Rect2(LEFT + 484, foot + 32, 110, 26))
	request.position = Vector2(664, 28)
	_place(_meter, Rect2(1336 + more.x, 34, 241, 112))
	_place(values, Rect2(668, foot, 904 + more.x, ValueStrip.HEIGHT))
	if _level >= 0:
		# A long request pushes the village down.
		var push := maxi(0, RequestPanel.request_lines(_level) - RequestPanel.LINES) * RequestPanel.LINE
		stage.position = Vector2.ZERO
		stage.size = size
		stage.area = Rect2(VILLAGE.position + Vector2(0, push), VILLAGE.size + more - Vector2(0, push))
	_place_result()
	queue_redraw()


func _place_result() -> void:
	if is_inside_tree() and size.x >= 1.0 and size.y >= 1.0:
		result.place_in(stage.area, Rect2(Vector2.ZERO, size))


static func _place(what: Control, rect: Rect2) -> void:
	what.position = rect.position
	what.size = rect.size


# --- Drawing --------------------------------------------------------------------


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Paper.PAPER)
	# The fold in the paper between the two halves.
	var line := PackedVector2Array()
	var second := PackedVector2Array()
	var foot := size.y - 38.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var y := 40.0
	while y < foot:
		line.append(Vector2(FOLD_LINE + rng.randf_range(-0.7, 0.7), y))
		second.append(Vector2(FOLD_LINE + 1.2 + rng.randf_range(-0.9, 0.9), y + 3))
		y += 48.0
	line.append(Vector2(FOLD_LINE, foot))
	draw_polyline(line, Color(Paper.PENCIL, 0.45), 1.3, true)
	draw_polyline(second, Color(Paper.PENCIL, 0.22), 0.8, true)


func _draw_stars() -> void:
	var title := Paper.font("title")
	var body := Paper.font("bold")
	var all := star_lines()
	var wide: Array = all.map(func(one: Array) -> float: return 39.0 + maxf(
			title.get_string_size(one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, body.get_string_size(one[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x))
	var free: float = LEFT_WIDTH - wide.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var x := 0.0
	for i in all.size():
		_stars.draw_texture_rect(PaperButton.drawing("star_won" if all[i][2] else "star", 30), Rect2(x, 7, 30, 30), false)
		_stars.draw_string(title, Vector2(x + 39, 17), all[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Paper.INK)
		_stars.draw_string(body, Vector2(x + 39, 38), all[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Paper.CORAL if all[i][3] else Paper.SOFT)
		x += wide[i] + free / maxi(all.size() - 1, 1)


# --- Speed ----------------------------------------------------------------------


func _set_up_speed() -> void:
	_speed.min_value = SLOWEST
	_speed.max_value = FASTEST
	_speed.step = 0.5
	_speed.exp_edit = true
	_speed.value = 1.0
	_speed.tooltip_text = _speed_tip()
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		_speed.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_speed.add_theme_icon_override(state, PaperButton.drawing("knob", 24))


func _speed_tip() -> String:
	return "속도 %s배" % String.num(_speed.value, 1).trim_suffix(".0")


func _draw_speed() -> void:
	var font := Paper.font("title")
	_speed_words.draw_string(font, Vector2(0, 18), "느림", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Paper.INK)
	_speed_words.draw_string(font, Vector2(0, 18), "빠름", HORIZONTAL_ALIGNMENT_RIGHT, _speed_words.size.x, 16, Paper.INK)
	_speed_words.draw_polyline([Vector2(1, 45.5), Vector2(34, 44.4), Vector2(70, 44.4), Vector2(105, 45)], Paper.PENCIL, 2.0, true)


# --- Parts ----------------------------------------------------------------------


## Which map of the level this is, and what the robot has picked up.
class Meter:
	extends Control

	const MOST_PICTURES := 8
	const ROW := 38.0
	const ICON := 42.0

	var _map: int
	var _maps: int = 1
	var _picked: Array = []
	var _total: int
	var _kinds: Dictionary = {}  # with too many things for pictures: how many there are of each kind

	func set_counts(map: int, maps: int, picked: Array, total: int, kinds: Dictionary) -> void:
		_map = map
		_maps = maps
		_picked = picked
		_total = total
		_kinds = kinds
		queue_redraw()

	func path_text() -> String:
		return "확인할 길 %d / %d" % [_map + 1, _maps] if _maps > 1 else ""

	## Which square is filled: the map on show.
	func squares() -> Array:
		return range(_maps).map(func(i: int) -> bool: return i == _map) if _maps > 1 else []

	func item_text() -> String:
		return "주운 물건 %d / %d" % [_picked.size(), _total] if _total > 0 else ""

	## The things in their places, "" for one that is still to come.
	func pictures() -> Array:
		if _total == 0 or _total > MOST_PICTURES:
			return []
		return range(_total).map(func(i: int) -> String: return String(_picked[i]) if i < _picked.size() else "")

	## "사과 5/8, 당근 3/12" when there are too many for pictures.
	func kinds_text() -> String:
		return ", ".join(_kinds.keys().map(func(kind: String) -> String:
			return "%s %d/%d" % [GridWorld.ITEM_NAMES[kind], _picked.count(kind), _kinds[kind]]))

	func _get_tooltip(at: Vector2) -> String:
		return "같은 코드로 모든 길을 통과해야 해요." if _maps > 1 and at.y < 28.0 else ""

	func _draw() -> void:
		var top := 0.0
		if _maps > 1:
			_draw_words(path_text(), 18)
			var step := 33.0 if _maps < 4 else 29.0
			for i in _maps:
				var square := Rect2(232.0 - (_maps - i) * step + step - 24.0, 0, 24, 24)
				if squares()[i]:
					_draw_square(square.grow(-1.5), Paper.TEAL, true)
				else:
					_draw_square(square.grow(-2), Color("#7F879A"), false)
			top = ROW
		if _total == 0:
			return
		_draw_words(item_text(), top + 18)
		if _total > MOST_PICTURES:
			var font := Paper.font("body")
			draw_multiline_string(font, Vector2(0, top + 47), kinds_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x, 17, -1, Paper.INK)
			return
		var pitch := minf(41.0, 240.0 / _total)
		for i in _total:
			var middle := Vector2(14 + i * pitch, top + 48)
			if pictures()[i] == "":
				for arc in 8:
					draw_arc(middle, 12.5, arc * TAU / 8.0, (arc + 0.56) * TAU / 8.0, 6, Color("#7F879A"), 1.7, true)
			else:
				var info := Sprites.info("icon_" + pictures()[i])
				var scale_: float = ICON / info["w"]
				var corner: Vector2 = middle - info["box"].get_center() * scale_
				draw_texture_rect(Sprites.kept("icon_" + pictures()[i]), Rect2(corner, Vector2(info["w"], info["h"]) * scale_), false)

	## The words in ink, the numbers softer.
	func _draw_words(text: String, foot: float) -> void:
		var font := Paper.font("title")
		var words := text.get_slice(" ", 0) + " " + text.get_slice(" ", 1) + " "
		draw_string(font, Vector2(0, foot), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Paper.INK)
		draw_string(font, Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, foot), text.substr(words.length()),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Paper.SOFT)

	func _draw_square(rect: Rect2, color: Color, full: bool) -> void:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(3)
		box.bg_color = color
		box.draw_center = full
		box.border_color = color
		box.set_border_width_all(0 if full else 2)
		draw_style_box(box, rect)
