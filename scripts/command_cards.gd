class_name CommandCards
extends RefCounted
## The command cards under the code editor: the table, the cards of one level, and how they are
## laid out in rows.

const COMMAND: String = "command"
const CHECK: String = "check"
const FLOW: String = "flow"
const VALUE: String = "value"
## Row order of the kinds.
const KINDS: PackedStringArray = [COMMAND, CHECK, FLOW, VALUE]
## A card is as wide as its label plus the padding.
const PADDING: float = 22.0
const GAP: float = 7.0

## The part of a snippet that is selected after it went in. Labels that are not here have none.
const SLOTS: Dictionary = {
	"if ...:": "is_blocked()", "elif ...:": "is_blocked()", "while ...:": "not at_goal()",
	"repeat N:": "3", "for i in range(3):": "3", "for x in 목록:": "route()", "for tx, ty in 목록:": "treasure_map()",
}

## Palette tool groups: [label, snippet, tip, kind, inline]
const PALETTE: Dictionary = {
	"move": [["move()", "move()", "앞으로 한 칸 가요", COMMAND, false]],
	"turn": [
		["turn_left()", "turn_left()", "왼쪽으로 90도 돌아요", COMMAND, false],
		["turn_right()", "turn_right()", "오른쪽으로 90도 돌아요", COMMAND, false],
	],
	"pick": [["pick()", "pick()", "발밑의 사과를 주워요", COMMAND, false]],
	"repeat": [["repeat N:", "repeat 3:\n    ", "아래에 들여쓴 줄들을 N번 반복해요", FLOW, false]],
	"while": [["while ...:", "while not at_goal():\n    ", "조건이 참인 동안 계속 반복해요", FLOW, false]],
	"if": [["if ...:", "if is_blocked():\n    ", "조건이 참일 때만 실행해요", FLOW, false]],
	"else": [["else:", "else:\n    ", "if 조건이 거짓일 때 실행해요 (if 와 같은 칸에 맞춰요)", FLOW, false]],
	"cond": [
		["is_blocked()", "is_blocked()", "조건: 앞 칸이 막혀 있나요?", CHECK, true],
		["on_apple()", "on_apple()", "조건: 발밑에 사과가 있나요?", CHECK, true],
		["at_goal()", "at_goal()", "조건: 목표에 도착했나요?", CHECK, true],
		["not", "not ", "조건을 반대로 뒤집어요", FLOW, true],
	],
	"var": [
		["n = 0", "n = 0", "변수 n 을 만들고 0을 넣어요", VALUE, false],
		["n += 1", "n += 1", "n 에 1을 더해요", VALUE, false],
		["n", "n", "변수 n 의 값", VALUE, true],
	],
	"ops": [
		["//", " // ", "나눗셈의 몫 (정수): 7 // 2 → 3", VALUE, true],
		["%", " % ", "나눗셈의 나머지: 7 % 2 → 1", VALUE, true],
	],
	"print": [["print()", "print()", "값을 실행 기록에 보여 줘요", COMMAND, false]],
	"for": [["for i in range(3):", "for i in range(3):\n    ", "i 가 0, 1, 2 로 바뀌며 반복해요", FLOW, false]],
	"def": [
		["def walk(n):", "def walk(n):\n    ", "새 명령(함수)을 만들어요. n 은 넣어 줄 값이에요", FLOW, false],
		["return", "return ", "함수에서 값을 돌려줘요", FLOW, false],
	],
	"pos": [
		["get_x()", "get_x()", "로봇의 가로 위치 (판 위에 적힌 숫자)", CHECK, true],
		["get_y()", "get_y()", "로봇의 세로 위치 (판 왼쪽에 적힌 숫자)", CHECK, true],
		["goal_x()", "goal_x()", "목표의 가로 위치", CHECK, true],
		["goal_y()", "goal_y()", "목표의 세로 위치", CHECK, true],
	],
	"apples": [["apples_left()", "apples_left()", "보드에 남은 사과 수", CHECK, true]],
	"abs": [["abs()", "abs()", "절댓값: abs(-3) → 3", VALUE, true]],
	"math": [
		["import math", "import math", "math 모듈을 가져와요 (맨 위에 적어요)", FLOW, false],
		["math.sqrt()", "math.sqrt()", "제곱근: math.sqrt(16) → 4.0", VALUE, true],
		["int()", "int()", "정수로 바꿔요: int(4.0) → 4", VALUE, true],
	],
	"not": [["not", "not ", "조건을 반대로 뒤집어요", FLOW, true]],
	"elif": [["elif ...:", "elif is_blocked():\n    ", "앞의 if 가 거짓일 때 다른 조건을 확인해요", FLOW, false]],
	"for_in": [["for x in 목록:", "for step in route():\n    ", "목록에서 하나씩 꺼내며 반복해요", FLOW, false]],
	"route": [
		["route()", "route()", "목표까지 가는 방법 목록: F 앞으로, L 왼쪽, R 오른쪽", CHECK, true],
		["\"F\"", "\"F\"", "글자 F (따옴표로 감싸요)", VALUE, true],
		["\"L\"", "\"L\"", "글자 L", VALUE, true],
	],
	"segments": [["segments()", "segments()", "곧게 가는 칸 수의 목록. 예: [3, 2, 1]", CHECK, true]],
	"list": [
		["len()", "len()", "목록의 길이: len([3, 2, 1]) → 3", VALUE, true],
		["s[i]", "s[i]", "목록 s 의 i 번째 값 (0번부터)", VALUE, true],
		["[]", "[]", "빈 목록", VALUE, true],
		[".append()", ".append()", "목록 끝에 값을 넣어요", VALUE, true],
	],
	"random": [
		["import random", "import random", "random 모듈을 가져와요 (맨 위에 적어요)", FLOW, false],
		["random.randint(1, 3)", "random.randint(1, 3)", "1, 2, 3 중 하나를 무작위로", VALUE, true],
		["random.choice()", "random.choice([\"L\", \"R\"])", "목록에서 하나를 무작위로 골라요", VALUE, true],
	],
	"robots": [
		["robots()", "robots()", "로봇 객체 목록 (주황, 파랑, 초록, 보라 순서)", CHECK, true],
		["r.move()", "r.move()", "로봇 r 을 한 칸 움직여요", COMMAND, false],
		["r.pick()", "r.pick()", "로봇 r 이 사과를 주워요", COMMAND, false],
		["r.turn_left()", "r.turn_left()", "로봇 r 이 왼쪽으로 돌아요", COMMAND, false],
		["r.on_apple()", "r.on_apple()", "로봇 r 의 발밑에 사과가 있나요?", CHECK, true],
		["r.at_goal()", "r.at_goal()", "로봇 r 이 목표에 있나요?", CHECK, true],
		["r.is_blocked()", "r.is_blocked()", "로봇 r 의 앞이 막혔나요?", CHECK, true],
	],
	"for_robots": [["for r in robots():", "for r in robots():\n    ", "로봇을 하나씩 r 에 담아 반복해요", FLOW, false]],
	"class": [
		["class 이름:", "class Walker:\n    ", "새 객체의 설계도(class)를 만들어요", FLOW, false],
		["def __init__(self, robot):", "def __init__(self, robot):\n    ", "객체를 만들 때 처음 실행돼요", FLOW, false],
		["self.robot = robot", "self.robot = robot", "객체 안에 값을 저장해요", VALUE, false],
		["def 메서드(self):", "def go(self):\n    ", "객체의 명령(메서드)을 만들어요", FLOW, false],
		["self.", "self.", "이 객체 자신", VALUE, true],
		["super()", "super()", "물려받은 class 의 메서드를 불러요", VALUE, true],
	],
}
## More palette groups (same format as PALETTE) for the tuple and dictionary chapters.
const PALETTE_MORE: Dictionary = {
	"tuple_pos": [
		["x, y = get_pos()", "x, y = get_pos()", "지금 위치 튜플 (x, y) 를 두 변수에 나눠 담아요", VALUE, false],
		["gx, gy = goal_pos()", "gx, gy = goal_pos()", "목표 위치 튜플을 두 변수에 나눠 담아요", VALUE, false],
		["face(\"E\")", "face(\"E\")", "방향을 바꿔요: \"N\" 북, \"E\" 동, \"S\" 남, \"W\" 서", COMMAND, false],
	],
	"treasure": [
		["treasure_map()", "treasure_map()", "보물 위치 튜플의 목록", CHECK, true],
		["for tx, ty in 목록:", "for tx, ty in treasure_map():\n    ", "튜플을 두 변수에 나눠 꺼내며 반복해요", FLOW, false],
	],
	"items": [
		["item_here()", "item_here()", "발밑 물건 이름 (\"apple\", \"carrot\", \"corn\") 또는 None", CHECK, true],
		["is not None", " is not None", "None 이 아닌지 확인해요", FLOW, true],
	],
	"dict": [
		["{}", "{}", "빈 딕셔너리", VALUE, true],
		["d[키]", "count[item]", "딕셔너리에서 키의 값", VALUE, true],
		[".get(키, 0)", ".get(item, 0)", "키가 없으면 0 을 줘요", VALUE, true],
		[".items()", ".items()", "(키, 값) 튜플의 목록", VALUE, true],
	],
	"order": [
		["order()", "order()", "손님의 주문서 딕셔너리", CHECK, true],
		["drop(item)", "drop(item)", "목표에서 물건 하나를 배달해요", COMMAND, false],
	],
	"market": [["market()", "market()", "가격표 딕셔너리", CHECK, true]],
	"report": [["report()", "report()", "알아낸 값을 보고해요", COMMAND, false]],
	"strings": [
		["read_sign()", "read_sign()", "표지판에 적힌 글자", CHECK, true],
		["[::-1]", "[::-1]", "글자나 목록을 거꾸로 뒤집어요", VALUE, true],
		[".lower()", ".lower()", "소문자로 바꿔요", VALUE, true],
		["say()", "say()", "로봇이 말해요. 문 앞에서는 암호가 돼요", COMMAND, false],
	],
	"fstring": [
		["f\"...{n}...\"", "f\"{n}\"", "f-문자열: { } 안의 값이 글자 속에 들어가요", VALUE, true],
		["customer()", "customer()", "손님 이름", CHECK, true],
		["say()", "say()", "로봇이 말해요", COMMAND, false],
	],
	"set": [
		["set()", "set()", "빈 집합 (같은 값은 한 번만 들어가요)", VALUE, true],
		[".add()", ".add()", "집합에 값을 넣어요", VALUE, true],
		["not in", " not in ", "들어 있지 않은지 확인해요", FLOW, true],
	],
	"input": [
		["input(\"질문\")", "input(\"\")", "마을 사람에게 묻고, 대답(글자)을 돌려받아요", VALUE, true],
		["name = input(...)", "name = input(\"이름이 뭐예요? \")\n", "대답을 변수에 담아 둬요", VALUE, false],
	],
	"fstring_say": [
		["say(f\"...\")", "say(f\"{name}\")", "f-문자열로 만든 말을 해요", COMMAND, false],
	],
	"int_input": [
		["int(input(...))", "int(input(\"\"))", "대답을 숫자로 바꿔요: \"3\" → 3", VALUE, true],
	],
	"drop": [["drop(\"apple\")", "drop()", "목표에서 하나 배달해요", COMMAND, false]],
	"format_spec": [
		["{x:,}", "{total:,}", "f-문자열 안에서 세 자리마다 쉼표: 12500 → 12,500", VALUE, true],
		["{x:>5}", "{x:>5}", "다섯 칸 오른쪽 정렬", VALUE, true],
		["{x:.2f}", "{x:.2f}", "소수 둘째 자리까지", VALUE, true],
	],
	"ord_chr": [
		["ord(\"a\")", "ord()", "글자의 번호: ord(\"a\") → 97", VALUE, true],
		["chr(97)", "chr()", "번호의 글자: chr(97) → \"a\"", VALUE, true],
		["% 26", " % 26", "26으로 나눈 나머지: 알파벳 끝에서 처음으로 돌아가요", VALUE, true],
	],
	"map_filter": [
		["filter(함수, 목록)", "filter(lambda s: s.isdigit(), )", "함수가 True 인 값만 골라요", VALUE, true],
		["map(함수, 목록)", "map(int, )", "값마다 함수를 적용해요: map(int, [\"1\"]) → [1]", VALUE, true],
		["sum()", "sum()", "모두 더해요", VALUE, true],
		[".isdigit()", ".isdigit()", "숫자로만 된 글자인지", VALUE, true],
	],
	"math_more": [
		["math.hypot(a, b)", "math.hypot(, )", "가로 a, 세로 b 만큼 떨어진 곳까지 곧은 거리", VALUE, true],
		["math.gcd(a, b)", "math.gcd(, )", "a 와 b 를 모두 나누어떨어지게 하는 가장 큰 수", VALUE, true],
		["round(x, 2)", "round(, 2)", "소수 둘째 자리까지 반올림", VALUE, true],
	],
	"random_more": [
		["random.sample(목록, k)", "random.sample(, )", "목록에서 겹치지 않게 k개를 무작위로 뽑아요", VALUE, true],
		["random.shuffle(목록)", "random.shuffle()", "목록의 순서를 무작위로 섞어요", COMMAND, false],
	],
	"counter": [
		["from collections import Counter", "from collections import Counter\n", "Counter 를 가져와요", FLOW, false],
		["Counter(목록)", "Counter()", "값마다 개수를 세어 딕셔너리처럼 돌려줘요", VALUE, true],
		[".most_common(1)", ".most_common(1)", "가장 많은 것: [(값, 개수)]", VALUE, true],
	],
	"deque": [
		["from collections import deque", "from collections import deque\n", "deque 를 가져와요", FLOW, false],
		["deque()", "deque()", "양쪽 끝에 넣고 뺄 수 있는 줄", VALUE, true],
		[".appendleft()", ".appendleft()", "맨 앞에 넣어요", COMMAND, true],
		[".popleft()", ".popleft()", "맨 앞을 꺼내요", VALUE, true],
	],
	"statistics": [
		["import statistics", "import statistics\n", "statistics 모듈을 가져와요", FLOW, false],
		["statistics.mean()", "statistics.mean()", "평균", VALUE, true],
		["statistics.median()", "statistics.median()", "가운데 값(중앙값)", VALUE, true],
	],
	"itertools": [
		["from itertools import permutations", "from itertools import permutations\n", "permutations 를 가져와요", FLOW, false],
		["permutations(목록)", "permutations()", "가능한 모든 순서 (튜플들)", VALUE, true],
		["min(..., key=함수)", "min(, key=)", "함수 값이 가장 작은 것", VALUE, true],
	],
	"house": [
		["house_here()", "house_here()", "지금 서 있는 집의 이름표 (집이 아니면 None)", CHECK, true],
		["deliver()", "deliver()", "지금 서 있는 집에 배달해요", COMMAND, false],
	],
	"houses": [
		["houses()", "houses()", "이름표 → 집 위치 (x, y) 딕셔너리", CHECK, true],
		["deliver()", "deliver()", "지금 서 있는 집에 배달해요", COMMAND, false],
	],
	"door_say": [["say(값)", "say()", "문 앞에서 말하면 암호가 돼요. 숫자도 말할 수 있어요", COMMAND, false]],
	"flags": [["flags()", "flags()", "깃발 위치 튜플의 목록", CHECK, true]],
	"comprehension": [
		["[x for x in 목록]", "[x for x in ]", "목록의 값마다 계산해서 새 목록을 만들어요", VALUE, true],
		["... if 조건]", " if ", "조건에 맞는 값만 골라요: [n for n in 목록 if n > 0]", FLOW, true],
	],
	"mailboxes": [["mailboxes()", "mailboxes()", "우편함 번호 목록", CHECK, true]],
	"sort_key": [
		["sorted(목록, key=...)", "sorted(, key=lambda p: )", "key 가 돌려준 값 순서대로 줄을 세워요", VALUE, true],
		["lambda p: ...", "lambda p: ", "이름 없는 작은 함수: 값 p 를 받아 계산 결과를 돌려줘요", FLOW, true],
		["sx, sy = get_pos()", "sx, sy = get_pos()", "지금(출발) 위치를 기억해요", VALUE, false],
	],
	"try": [
		["try / except", "try:\n    \nexcept NoItem:\n    pass", "오류가 나도 멈추지 않고 except 아래를 실행해요", FLOW, false],
		["except Blocked:", "except Blocked:\n    ", "부딪혔을 때의 오류를 잡아요", FLOW, false],
		["pass", "pass", "아무것도 하지 않아요", FLOW, false],
		["wait()", "wait()", "한 번 기다려요 (말이 한 칸 움직여요)", COMMAND, false],
	],
}
const TOOL_ORDER: PackedStringArray = [
	"move", "turn", "pick", "repeat", "for", "for_in", "for_robots", "while", "if", "elif", "else",
	"cond", "not", "var", "ops", "print", "def", "pos", "apples", "abs", "math", "route", "segments",
	"list", "random", "robots", "class", "tuple_pos", "treasure", "items", "dict", "order", "market", "report",
	"strings", "fstring", "set", "try", "comprehension", "mailboxes", "sort_key",
	"input", "fstring_say", "int_input", "drop", "format_spec", "ord_chr", "map_filter",
	"math_more", "random_more", "counter", "deque", "statistics", "itertools", "house", "houses", "door_say",
	"flags",
]


## The cards of `level` in TOOL_ORDER, each {"label", "snippet", "tip", "kind", "inline", "slot"}.
## Cards that call a banned command are left out, and a label appears once.
static func for_level(level: Dictionary) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	var seen := {}
	for group in TOOL_ORDER:
		if not group in level["tools"]:
			continue
		for entry in PALETTE.get(group, PALETTE_MORE.get(group, [])):
			var label: String = entry[0]
			var hidden := false
			for b in level.get("banned", []):
				if label.contains(b + "("):
					hidden = true
			if not hidden and not seen.has(label):
				seen[label] = true
				cards.append({"label": label, "snippet": entry[1], "tip": entry[2], "kind": entry[3], "inline": entry[4],
						"slot": SLOTS.get(label, "")})
	return cards


## The labels of the cards that no earlier level (in play order) has, in the order of for_level().
static func new_labels(index: int) -> PackedStringArray:
	var seen := {}
	for earlier: int in Levels.order():
		if earlier == index:
			break
		for card in for_level(Levels.ALL[earlier]):
			seen[card["label"]] = true
	var out := PackedStringArray()
	for card in for_level(Levels.ALL[index]):
		if not seen.has(card["label"]):
			out.append(card["label"])
	return out


## The cards as rows, commands first, then checks, flow and values; a new kind does not start a
## new row. `measure` gives the width of a label. The first row is narrower: two buttons sit
## beside it.
static func rows(cards: Array[Dictionary], measure: Callable, width: float = 590.0, first: float = 390.0) -> Array:
	var out: Array = []
	var row: Array[Dictionary] = []
	var used := 0.0
	for kind in KINDS:
		for card in cards:
			if card["kind"] != kind:
				continue
			var w: float = float(measure.call(card["label"])) + PADDING
			var limit := first if out.is_empty() else width
			if not row.is_empty() and used + GAP + w > limit:
				out.append(row)
				row = []
			used = w if row.is_empty() else used + GAP + w
			row.append(card)
	if not row.is_empty():
		out.append(row)
	return out


## The line under the request that names the banned commands, "" when there are none. When they do
## not fit in `width`, the rest is counted.
static func banned_text(level: Dictionary, measure: Callable, width: float) -> String:
	var names := PackedStringArray()
	for b in level.get("banned", []):
		names.append(b + "()")
	if names.is_empty():
		return ""
	var text := "못 쓰는 것: " + ", ".join(names)
	var shown := names.size()
	while shown > 1 and float(measure.call(text)) > width:
		shown -= 1
		text = "못 쓰는 것: %s … 외 %d개" % [", ".join(names.slice(0, shown)), names.size() - shown]
	return text
