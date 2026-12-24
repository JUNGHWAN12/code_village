class_name CommandHelp
extends RefCounted
## Short programs for the command cards and book, with the results to expect from the interpreter.

const LEVEL_CARD := {2: "turn_right()", 3: "repeat N:", 5: "if ...:", 6: "while ...:", 23: "d[키]"}

const PRINT_N: PackedStringArray = ["2"]
const PRINT_PAIR: PackedStringArray = ["apple 2"]

const PAGES: Dictionary = {
	"move()": {
		"code": "move()\nmove()",
		"maps": [["#####", "#S..#", "#####"]],
		"ends": {},
		"note": "적은 줄마다 한 칸씩 가요.",
	},
	"pick()": {
		"code": "move()\npick()",
		"maps": [["#####", "#SA.#", "#####"]],
		"ends": {},
		"note": "사과가 있는 칸에 선 다음에 주워요.",
	},
	"turn_left()": {
		"code": "turn_left()\nmove()",
		"maps": [["####", "#.##", "#S.#", "####"]],
		"ends": {},
		"note": "돌아도 제자리예요. move()를 해야 그쪽으로 가요.",
	},
	"turn_right()": {
		"code": "turn_right()\nmove()",
		"maps": [["####", "#S.#", "#.##", "####"]],
		"ends": {},
		"note": "돌아도 제자리예요. move()를 해야 그쪽으로 가요.",
	},
	"repeat N:": {
		"code": "repeat 3:\n    move()\npick()",
		"maps": [["######", "#S..A#", "######"]],
		"ends": {},
		"note": "들여쓴 줄만 되풀이해요. pick()은 되풀이가 끝나고 한 번만 해요.",
	},
	"if ...:": {
		"code": "move()\nif on_apple():\n    pick()",
		"maps": [["####", "#SA#", "####"], ["####", "#S.#", "####"]],
		"ends": {},
		"note": "사과가 있으면 줍고, 없으면 들여쓴 줄을 건너뛰어요.",
	},
	"is_blocked()": {
		"code": "if is_blocked():\n    turn_right()",
		"maps": [["###", "#S#", "#.#", "###"]],
		"ends": {},
		"note": "앞이 막혔을 때만 돌아요.",
	},
	"on_apple()": {
		"code": "repeat 2:\n    move()\nif on_apple():\n    pick()",
		"maps": [["#####", "#S.A#", "#####"]],
		"ends": {},
		"note": "로봇이 서 있는 칸에 사과가 있는지 확인해요.",
	},
	"at_goal()": {
		"code": "move()\nif not at_goal():\n    move()",
		"maps": [["#####", "#S.G#", "#####"]],
		"ends": {},
		"note": "아직 목표가 아니면 한 칸 더 가요.",
	},
	"not": {
		"code": "if not is_blocked():\n    move()",
		"maps": [["#####", "#S..#", "#####"]],
		"ends": {},
		"note": "앞이 막히지 않았을 때만 가요.",
	},
	"while ...:": {
		"code": "while not is_blocked():\n    move()",
		"maps": [["######", "#S...#", "######"]],
		"ends": {},
		"note": "한 칸 갈 때마다 조건을 다시 확인하고, 앞이 막히면 끝나요.",
	},
	"else:": {
		"code": "move()\nif on_apple():\n    pick()\nelse:\n    turn_left()",
		"maps": [["####", "#SA#", "####"], ["####", "#S.#", "####"]],
		"ends": {},
		"note": "둘 가운데 하나만 실행해요.",
	},
	"n = 0": {
		"code": "n = 0",
		"ends": {"n": "0"},
		"note": "n이라는 이름으로 0을 기억해요.",
	},
	"n += 1": {
		"code": "n = 0\nrepeat 3:\n    move()\n    n += 1",
		"maps": [["######", "#S...#", "######"]],
		"ends": {"n": "3"},
		"note": "한 칸 갈 때마다 n이 1씩 커져요.",
	},
	"n": {
		"code": "n = 2\nrepeat n:\n    move()",
		"maps": [["#####", "#S..#", "#####"]],
		"ends": {"n": "2"},
		"note": "n이라고 적은 자리에 기억한 값이 들어가요.",
	},
	"print()": {
		"code": "n = 2\nprint(n)",
		"ends": {"n": "2"}, "prints": PRINT_N,
		"note": "실행 기록에서 값을 볼 수 있어요.",
	},
	"item_here()": {
		"code": "move()\nitem = item_here()",
		"maps": [["####", "#SK#", "####"]],
		"ends": {"item": "'corn'"},
		"note": "발밑에 있는 물건의 이름을 알려 줘요.",
	},
	"is not None": {
		"code": "move()\nif item_here() is not None:\n    pick()",
		"maps": [["####", "#SC#", "####"], ["####", "#S.#", "####"]],
		"ends": {},
		"note": "물건이 있을 때만 주워요.",
	},
	"{}": {
		"code": "count = {}\ncount['corn'] = 1",
		"ends": {"count": "{'corn': 1}"},
		"note": "빈 딕셔너리를 만든 다음 하나씩 담아요.",
	},
	"d[키]": {
		"code": "count = {}\ncount['apple'] = 1\ncount['apple'] += 1\ncount['corn'] = 1",
		"ends": {"count": "{'apple': 2, 'corn': 1}"},
		"note": "이름표(키)마다 값을 하나씩 따로 기억해요.",
	},
	".get(키, 0)": {
		"code": "count = {'apple': 1}\na = count.get('apple', 0)\nb = count.get('corn', 0)",
		"ends": {"count": "{'apple': 1}", "a": "1", "b": "0"},
		"note": "아직 없는 키를 물으면 0을 줘요.",
	},
	".items()": {
		"code": "count = {'apple': 2}\nfor name, n in count.items():\n    print(name, n)",
		"ends": {"count": "{'apple': 2}", "name": "'apple'", "n": "2"}, "prints": PRINT_PAIR,
		"note": "키와 값을 한 쌍씩 꺼내요.",
	},
	"report()": {
		"code": "move()\npick()\nreport({'apple': 1})",
		"maps": [["####", "#SA#", "####"]], "level": {"report": "count"},
		"ends": {},
		"note": "센 값을 괄호 안에 넣어 알려 줘요.",
	},
}


static func page(label: String) -> Dictionary:
	return PAGES.get(label, {})


## Even a program with no board needs a host. Give it a single square, never shown.
static func world(label: String, map: int) -> GridWorld:
	var example := page(label)
	var level: Dictionary = example.get("level", {}).duplicate()
	level["map"] = example.get("maps", [["S"]])[map]
	level["facing"] = example.get("facing", "E")
	var out := GridWorld.new()
	out.load_level(level)
	return out


## A line with an error may be incomplete. Find the first familiar piece from left to right.
static func label_in(line: String, index: int) -> String:
	# A missing closing quote still makes the rest of the line a string.
	var literals := RegEx.create_from_string("#.*|'(?:\\\\.|[^'\\\\])*'?|\"(?:\\\\.|[^\"\\\\])*\"?")
	var code := literals.sub(line, " ", true)
	var found := ""
	var first := code.length()
	for card in CommandCards.for_level(Levels.ALL[index]):
		var label: String = card.label
		if not PAGES.has(label):
			continue
		var hit := RegEx.create_from_string(_pattern(label)).search(code)
		if hit and hit.get_start() < first:
			first = hit.get_start()
			found = label
	return found


static func _pattern(label: String) -> String:
	match label:
		"repeat N:", "if ...:", "while ...:", "else:":
			return "\\b%s\\b" % label.get_slice(" ", 0).trim_suffix(":")
		"not", "n": return "\\b%s\\b" % label
		"n = 0": return "\\bn\\s*=(?!=)"
		"n += 1": return "\\bn\\s*\\+="
		"is not None": return "\\bis\\s+not\\s+None\\b"
		"{}": return "\\{\\s*\\}"
		"d[키]": return "\\b(?!(?:%s)\\b)[^\\W\\d]\\w*\\[" % "|".join(CodeInterpreter.KEYWORDS)
		".get(키, 0)": return "\\.get\\s*\\("
		".items()": return "\\.items\\s*\\("
	# A bare command is a common mistake: the student forgot its parentheses.
	return "\\b%s\\b(?!\\s*=)" % label.trim_suffix("()")
