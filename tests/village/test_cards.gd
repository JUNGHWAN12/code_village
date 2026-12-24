extends RefCounted
## Command cards and the level texts that changed with the new screen.

const BEFORE: String = "res://tests/village/cards_before.json"


func run(t: SceneTree) -> void:
	test_same_cards(t)
	test_tips(t)
	test_new_labels(t)
	test_rows(t)
	test_banned_text(t)
	test_level_data(t)
	test_export(t)
	t.done()


## One unit per character makes the widths easy to work out by hand.
func _chars(text: String) -> float:
	return text.length()


func _level(number: int) -> Dictionary:
	return Levels.ALL[Levels.order()[number - 1]]


func _card(label: String, kind: String) -> Dictionary:
	return {"label": label, "snippet": label, "tip": "", "kind": kind, "inline": false}


func _labels(rows: Array) -> Array:
	return rows.map(func(row: Array) -> Array: return row.map(func(c: Dictionary) -> String: return c["label"]))


func test_same_cards(t: SceneTree) -> void:
	var before: Array = JSON.parse_string(FileAccess.get_file_as_string(BEFORE))
	t._expect(before.size() == Levels.ALL.size(), "cards: the old list covers every level")
	var changed: Array = []
	for i in Levels.ALL.size():
		for card: Array in before[i]:
			if card[0] == "not":
				card[3] = "flow"  # it has the color of while and if in the approved picture
		var now: Array = CommandCards.for_level(Levels.ALL[i]).map(
				func(c: Dictionary) -> Array: return [c["label"], c["snippet"], c["inline"], c["kind"]])
		if now != before[i]:
			changed.append(Levels.number(i))
	t._expect(changed.is_empty(), "cards: every level has the cards it had before %s" % [changed])


func test_tips(t: SceneTree) -> void:
	var tips := {}
	for level in Levels.ALL:
		for card in CommandCards.for_level(level):
			tips[card["label"]] = card["tip"]
	t._expect(tips["print()"] == "값을 실행 기록에 보여 줘요", "cards: print() tip -> %s" % tips["print()"])
	t._expect(tips["get_x()"] == "로봇의 가로 위치 (판 위에 적힌 숫자)", "cards: get_x() tip -> %s" % tips["get_x()"])
	t._expect(tips["get_y()"] == "로봇의 세로 위치 (판 왼쪽에 적힌 숫자)", "cards: get_y() tip -> %s" % tips["get_y()"])


func test_new_labels(t: SceneTree) -> void:
	var new_of := func(number: int) -> Array: return Array(CommandCards.new_labels(Levels.order()[number - 1]))
	t._expect(new_of.call(1) == ["move()"], "new: level 1 -> %s" % [new_of.call(1)])
	t._expect(new_of.call(5).is_empty(), "new: level 5 -> %s" % [new_of.call(5)])
	var six: Array = new_of.call(6)
	six.sort()
	var wanted: Array = ["if ...:", "is_blocked()", "on_apple()", "at_goal()", "not"]
	wanted.sort()
	t._expect(six == wanted, "new: level 6 -> %s" % [six])
	var all: Array = []
	for number in range(1, Levels.ALL.size() + 1):
		all.append_array(new_of.call(number))
	var once := {}
	for label: String in all:
		once[label] = true
	t._expect(all.size() == 129 and once.size() == 129, "new: every card is new once -> %d, %d different" % [all.size(), once.size()])


func test_rows(t: SceneTree) -> void:
	# Widths are label + 22 and the gap is 7: two 3-letter cards take 57.
	var cards: Array[Dictionary] = [_card("val", "value"), _card("if:", "flow"), _card("see", "check"),
			_card("go1", "command"), _card("go2", "command")]
	var rows := CommandCards.rows(cards, _chars, 89, 57)
	t._expect(_labels(rows) == [["go1", "go2"], ["see", "if:", "val"]], "cards: kinds in order, no break between them %s" % [_labels(rows)])
	rows = CommandCards.rows(cards, _chars, 89, 56)
	t._expect(_labels(rows) == [["go1"], ["go2", "see", "if:"], ["val"]], "cards: the first row is narrower %s" % [_labels(rows)])
	var wide: Array[Dictionary] = [_card("x".repeat(100), "command"), _card("go", "command")]
	t._expect(_labels(CommandCards.rows(wide, _chars, 89, 57)) == [["x".repeat(100)], ["go"]], "cards: a too wide card gets its own row")
	var none: Array[Dictionary] = []
	t._expect(CommandCards.rows(none, _chars).is_empty(), "cards: no cards, no rows")
	# The default widths at their edges. A label is 22 narrower than its card, and the gap is 7.
	t._expect(_default_row_sizes([100, 239]) == [2], "cards: 390 fits on the first row")
	t._expect(_default_row_sizes([100, 240]) == [1, 1], "cards: 391 does not fit on the first row")
	t._expect(_default_row_sizes([368, 200, 339]) == [1, 2], "cards: 590 fits on the second row")
	t._expect(_default_row_sizes([368, 200, 340]) == [1, 1, 1], "cards: 591 does not fit on the second row")


## Cards per row with the default widths, for labels of the given lengths.
func _default_row_sizes(lengths: Array) -> Array:
	var cards: Array[Dictionary] = []
	for length in lengths:
		cards.append(_card("x".repeat(length), "command"))
	return CommandCards.rows(cards, _chars).map(func(row: Array) -> int: return row.size())


func test_banned_text(t: SceneTree) -> void:
	t._expect(CommandCards.banned_text({}, _chars, 540) == "", "cards: nothing banned, no line")
	var two := {"banned": ["at_goal", "is_blocked"]}
	var full := "못 쓰는 것: at_goal(), is_blocked()"
	t._expect(CommandCards.banned_text(two, _chars, full.length()) == full, "cards: banned names -> %s" % CommandCards.banned_text(two, _chars, full.length()))
	var many := {"banned": ["a", "b", "c", "d", "e", "f", "g", "h"]}
	var cut := "못 쓰는 것: a(), b() … 외 6개"
	t._expect(CommandCards.banned_text(many, _chars, cut.length()) == cut, "cards: a long list is cut -> %s" % CommandCards.banned_text(many, _chars, cut.length()))
	t._expect(CommandCards.banned_text(many, _chars, 1) == "못 쓰는 것: a() … 외 7개", "cards: one name always stays")


func test_level_data(t: SceneTree) -> void:
	var names: Array = Levels.SKINS.map(func(s: Dictionary) -> String: return s["name"])
	var colors: Array = Levels.SKINS.map(func(s: Dictionary) -> String: return (s["color"] as Color).to_html(false))
	t._expect(Levels.SKINS.size() == 7, "skins: seven colors")
	t._expect(names == ["청록", "하늘", "솔잎", "분홍", "자두", "하양", "황금"], "skins: names %s" % [names])
	t._expect([colors[0], colors[2], colors[4]] == ["12b5ae", "1e6b4f", "8e3b6e"], "skins: new colors %s" % [colors])
	var kept: Array = [Color(0.36, 0.68, 0.9), Color(0.92, 0.55, 0.68), Color(0.9, 0.9, 0.86), Color(0.98, 0.8, 0.25)]
	t._expect([1, 3, 5, 6].map(func(i: int) -> Color: return Levels.SKINS[i]["color"]) == kept, "skins: the other colors stay")
	t._expect(Levels.SKINS.map(func(s: Dictionary) -> int: return s["stars"]) == [0, 15, 30, 50, 75, 100, -1], "skins: the same star counts")
	t._expect(Levels.star_text({"kind": "clear"}) == "부탁 해결", "stars: first star text")
	for number in [24, 25, 27]:
		var goal: String = _level(number)["goal"]
		t._expect(goal.contains("{'apple': ") and not goal.contains("{\"apple\""), "level %d: the dictionary looks as it is shown" % number)
	var hint: String = Dialogue.LEVELS[2]["hints"][0]
	t._expect(hint.contains("로봇 머리 위의 화살표") and not hint.contains("발밑"), "level 3: hint -> %s" % hint)
	# The last hint of the levels with a step behind the repeat tells the way out of it.
	for number in [4, 5]:
		hint = _level(number)["hint"]
		t._expect("반복 밖" in hint and "코드 아래 빈 곳을 누르" in hint, "level %d: the last hint -> %s" % [number, hint])
	hint = _level(8)["hint"]
	t._expect("첫째 if 밖" in hint and "코드 아래 '조건 밖에 써요' 를 눌러" in hint, "level 8: the last hint -> %s" % hint)


func test_export(t: SceneTree) -> void:
	t._expect(ProgressExport.HEADER[0] == "이름" and ProgressExport.HEADER[5] == "클리어", "export: name column first, clear column kept")
	var file_name := ProgressExport.file_name("김/코딩", "2026-12-22_101500")
	t._expect(file_name == "code_village_김_코딩_2026-12-22_101500.csv", "export: file name -> %s" % file_name)
