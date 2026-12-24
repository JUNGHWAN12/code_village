extends RefCounted
## The values the robot remembers: how they are written (like Python) and which ones can be seen.

const PYTHON := [      # [code, printed]
	["print([\"I'm\"])", "[\"I'm\"]"],
	["print(['a\"b\\'c'])", "['a\"b\\'c']"],
	["print(['x\\\\y'])", "['x\\\\y']"],
	["print(['l\\nm'])", "['l\\nm']"],
	["a = []\na.append(a)\nprint(a)", "[[...]]"],
	["d = {}\nd['x'] = d\nprint(d)", "{'x': {...}}"],
	["a = [1]\nprint([a, a])", "[[1], [1]]"],     # the same list twice is not a loop
]

# Printed by Python 3.13 too.
const PYTHON_MORE := [
	["print(['say \"hi\"', 't\\tr\\r', '\\\\n'])", "['say \"hi\"', 't\\tr\\r', '\\\\n']"],
	["print({\"it's\": (\"I'm\",)}, {\"it's\"})", "{\"it's\": (\"I'm\",)} {\"it's\"}"],
	["print(\"I'm\", f\"{'l' + chr(39)!r}\")", "I'm \"l'\""],
	["print(set(), {(1, 'a')}, (), [], {}, [()], (None,))", "set() {(1, 'a')} () [] {} [()] (None,)"],
	["t = ([],)\nt[0].append(t)\nprint(t, t[0])", "([(...)],) [([...],)]"],
	["a = []\nb = [a]\na.append(b)\nprint([a, b])", "[[[[...]]], [[[...]]]]"],
	["a = []\na.append((a, {'z': a}))\nprint(a)", "[([...], {'z': [...]})]"],
	["from collections import deque\nd = deque([1], maxlen=3)\nd.append(d)\nprint(d, deque([1, 2]))",
			"deque([1, [...]], maxlen=3) deque([1, 2])"],
	["from collections import defaultdict\nd = defaultdict(list)\nd['x'].append(d)\nprint(d)",
			"defaultdict(<class 'list'>, {'x': [defaultdict(<class 'list'>, {...})]})"],
	["from collections import Counter\nc = Counter()\nc['x'] = [c]\nc['y'] = 1\nprint(c)",
			"Counter({'x': [Counter({'x': [...], 'y': 1})], 'y': 1})"],
	["from collections import Counter\nprint(Counter({'a': 1, 'b': 3, 'c': 1, 'd': 3}), Counter())",
			"Counter({'b': 3, 'd': 3, 'a': 1, 'c': 1}) Counter()"],
	["from collections import Counter\nc = Counter()\nc['y'] = [1, 2]\nc['z'] = [0.5]\nprint(c)", "Counter({'y': [1, 2], 'z': [0.5]})"],
	["from collections import Counter\nc = Counter()\nc['x'] = True\nc['y'] = 2\nc['z'] = False\nc['w'] = 1.5\nprint(c)",
			"Counter({'y': 2, 'w': 1.5, 'x': True, 'z': False})"],
	["from collections import Counter\nc = Counter()\nc['x'] = 'a'\nc['y'] = 2\nprint(c)", "Counter({'x': 'a', 'y': 2})"],
]

const BIG: String = "a = list(range(9999))\nb = [a] * 10\n"


## Remembers what could be seen when the program last called move().
class SeeingHost extends WorldHost:
	var interp: CodeInterpreter
	var seen: Dictionary = {}

	func run_command(name: String, line: int, robot: int = 0, args: Array = []) -> String:
		seen = interp.visible_values()
		return super(name, line, robot, args)


func run(t: SceneTree) -> void:
	await test_like_python(t)
	await test_loops(t)
	await test_deep(t)
	test_short(t)
	test_short_is_bounded(t)
	test_big_counters(t)
	await test_outside_functions(t)
	await test_inside_functions(t)
	await test_inside_methods(t)
	await test_fast(t)
	await test_holds_itself(t)
	await test_deep_assignments(t)
	t.done()


## Runs `source` on the first level. The values at the last move() are in "seen", those after the run in "after".
func _see(source: String) -> Dictionary:
	var world := GridWorld.new()
	world.load_level(Levels.ALL[0])
	var interp := CodeInterpreter.new()
	var parsed := interp.parse(source)
	if not parsed["ok"]:
		return {"ok": false, "message": parsed["message"], "seen": {}, "after": {}}
	var host := SeeingHost.new(world)
	host.interp = interp
	var result: Dictionary = await interp.run(parsed["program"], host, 1)
	host.interp = null  # they hold each other
	return {"ok": result["ok"], "message": result.get("message", ""), "seen": host.seen, "after": interp.visible_values()}


## "name=value, ..." in the order they come.
func _text(view: Dictionary) -> String:
	return ", ".join(PackedStringArray(view["values"].map(
			func(e: Dictionary) -> String: return "%s=%s" % [e["name"], CodeInterpreter.short_repr(e["value"])])))


func _value(view: Dictionary, name: String) -> Variant:
	for e in view["values"]:
		if e["name"] == name:
			return e["value"]
	return null


## The fastest of several measurements in ms: a busy moment of the PC must not fail a check.
func _best_ms(work: Callable, times: int = 7) -> float:
	var best := INF
	for i in times:
		var from := Time.get_ticks_usec()
		await work.call()
		best = minf(best, (Time.get_ticks_usec() - from) / 1000.0)
	return best


func test_like_python(t: SceneTree) -> void:
	for case in PYTHON + PYTHON_MORE:
		await t._expect_print(case[0], case[1], "values: %s" % String(case[0]).get_slice("\n", 0))


## Every kind of value that can hold itself. Neither writing it nor reading it may run forever.
func test_loops(t: SceneTree) -> void:
	var r := await _see("from collections import Counter, defaultdict, deque\nclass Box:\n    pass\n"
			+ "a = []\na.append(a)\nt = ([],)\nt[0].append(t)\nd = {}\nd['x'] = d\nq = deque()\nq.append(q)\n"
			+ "c = Counter()\nc['x'] = c\nf = defaultdict(list)\nf['x'] = f\nb = Box()\nb.me = b\nb.all = [b]\nm = [a, t, d, q, c, f, b]\na.append(m)")
	t._expect(r["ok"], "values: loops of every kind run %s" % r["message"])
	for name in ["a", "t", "d", "q", "c", "f", "b", "m"]:
		var v: Variant = _value(r["after"], name)
		var full := CodeInterpreter._repr(v)
		t._expect(full != "" and CodeInterpreter.short_repr(v) != "" and (name == "b" or "..." in full), "values: '%s' holds itself" % name)
	# The program itself has to survive it too, and a factory is not looked into.
	await t._expect_print("from collections import defaultdict\nx = {}\nd = defaultdict(x)\nx['d'] = d\nprint(d)",
			"defaultdict(..., {})", "values: a loop through a factory")


func test_deep(t: SceneTree) -> void:
	var deep: Array = []
	for i in 5000:
		deep = [deep]
	var full := CodeInterpreter._repr(deep)
	t._expect(full.begins_with("[[[[") and full.ends_with("]]]]"), "values: 5000 lists inside each other are written (%d letters)" % full.length())
	var short := CodeInterpreter.short_repr(deep)
	t._expect(short.length() < 1000 and short.contains("… 1개]"), "values: and shortened (%d letters)" % short.length())
	await t._expect_print("a = []\nrepeat 1200:\n    a = [a]\nprint(len(str(a)))", "2402", "values: 1201 lists are written in full")
	# Deep inside functions, where little of the engine's stack is left.
	var r := await _see("def f(n, a):\n    if n > 0:\n        if n > 0:\n            return f(n - 1, a)\n    move()\n    return len(str(a))\n"
			+ "a = []\nrepeat 900:\n    a = [(a,)]\nn = f(20, a)")
	t._expect(r["ok"] and _value(r["after"], "n") == 4502, "values: a deep value inside a recursion %s %s" % [r["message"], _value(r["after"], "n")])


func test_short(t: SceneTree) -> void:
	var short := func(v: Variant, items: int, text: int, expected: String) -> void:
		var got := CodeInterpreter.short_repr(v, items, text)
		t._expect(got == expected, "values: short %s -> %s" % [expected, got])
	var tuple := func(items: Array) -> Dictionary: return {"kind": "tuple", "items": items}
	var dict := {"kind": "dict", "data": {"sa": ["a", 1], "sb": ["b", 2], "sc": ["c", 3]}}
	var counter := {"kind": "dict", "counter": true, "data": {"sa": ["a", 1], "sb": ["b", 3], "sc": ["c", 1], "sd": ["d", 3]}}
	var words := ["apple", "corn", "apple", "corn", "apple", "corn", "apple", "corn", "apple", "corn"]
	short.call(words, 2, 60, "['apple', 'corn', … 10개]")
	short.call(words, 10, 60, CodeInterpreter._repr(words))
	short.call(tuple.call([1, 2, 3]), 2, 60, "(1, 2, … 3개)")
	short.call(tuple.call([1]), 2, 60, "(1,)")
	short.call({"kind": "set", "data": {"i1": 1, "i2": 2, "i3": 3}}, 2, 60, "{1, 2, … 3개}")
	short.call(dict, 2, 60, "{'a': 1, 'b': 2, … 3개}")
	short.call(dict, 3, 60, "{'a': 1, 'b': 2, 'c': 3}")
	short.call(counter, 3, 60, "Counter({'b': 3, 'd': 3, 'a': 1, … 4개})")
	short.call({"kind": "deque", "items": [1, 2, 3], "maxlen": 5}, 1, 60, "deque([1, … 3개], maxlen=5)")
	short.call([[1, 2, 3], 4, 5], 2, 60, "[[1, 2, … 3개], 4, … 3개]")
	short.call("abcdef", 12, 6, "'abcdef'")
	short.call(["abcdefg"], 12, 6, "['abcdef…']")
	short.call("I'm here", 12, 3, "\"I'm…\"")
	t._expect(CodeInterpreter.short_repr(range(13)) == "[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, … 13개]", "values: 12 items unless told otherwise")
	t._expect(CodeInterpreter.short_repr("가".repeat(61)) == "'%s…'" % "가".repeat(60), "values: 60 letters unless told otherwise")
	for v in [null, true, 3, 0.1, "corn", [1, [2.0, "a"]], dict, counter]:
		t._expect(CodeInterpreter.short_repr(v) == CodeInterpreter._repr(v), "values: a small value is written whole: %s" % CodeInterpreter._repr(v))


## 12 items in 12 lists are all written, but not 12 * 12 * 12 * ... of them.
func test_short_is_bounded(t: SceneTree) -> void:
	var grid: Array = []
	for i in 12:
		grid.append(range(12))
	t._expect(CodeInterpreter.short_repr(grid) == CodeInterpreter._repr(grid), "values: a 12 by 12 grid is written whole")
	t._expect(CodeInterpreter.short_repr(range(1000), 1000) == CodeInterpreter._repr(range(1000)), "values: as many items as asked for")
	var twice: Array = [1]
	for i in 40:
		twice = [twice, twice]  # 2 ** 40 numbers
	t._expect(CodeInterpreter.short_repr(twice).length() < 5000, "values: a list doubled 40 times stays short")


## A Counter whose counts go up: 0, 1, 2, ... so the most common one comes last.
func _rising(size: int) -> Dictionary:
	var data := {}
	for i in size:
		data["i%d" % i] = [i, i]
	return {"kind": "dict", "counter": true, "data": data}


## Finding the most common entries means looking at all of them, so a short text does that only for
## RANKED_ENTRIES in all. Written in full, a Counter is always in order.
func test_big_counters(t: SceneTree) -> void:
	var most: int = CodeInterpreter.RANKED_ENTRIES
	var fits := _rising(most)
	var big := _rising(most + 1)
	var got := CodeInterpreter.short_repr(fits, 1)
	t._expect(got == "Counter({%d: %d, … %d개})" % [most - 1, most - 1, most], "values: the most common first -> %s" % got)
	got = CodeInterpreter.short_repr(big, 1)
	t._expect(got == "Counter({0: 0, … %d개})" % (most + 1), "values: a bigger Counter as it comes -> %s" % got)
	got = CodeInterpreter.short_repr([fits, fits], 2)
	t._expect(got.count("Counter({%d:" % (most - 1)) == 1 and got.count("Counter({0:") == 1, "values: one allowance for the whole text -> %s" % got)
	t._expect(CodeInterpreter._repr(big).begins_with("Counter({%d: %d, %d: %d, " % [most, most, most - 1, most - 1]), "values: in full always in order")


func test_outside_functions(t: SceneTree) -> void:
	t._expect(CodeInterpreter.new().visible_values() == {"scope": "", "values": []}, "values: nothing before the first run")
	var r := await _see("count = {'apple': 1}\ndef f():\n    pass\nimport math")
	t._expect(r["after"]["scope"] == "" and _text(r["after"]) == "count={'apple': 1}", "values: only count -> %s" % [r["after"]])
	r = await _see("from math import pi, sqrt\nimport random as rd\nclass W:\n    def go(self):\n        pass\nw = W()\n"
			+ "a = w.go\nb = W.go\nc = lambda x: x\nd = len\ne = 'x'.upper\ng = robots()[0].move\nn = None\nr = robots()[0]")
	t._expect(r["ok"] and _text(r["after"]) == "pi=3.141592653589793, w=<W 객체>, n=None, r=<로봇 주황>",
			"values: no functions, classes, modules -> %s %s" % [_text(r["after"]), r["message"]])
	r = await _see("n = 3\nn = n // 0")
	t._expect(not r["ok"] and _text(r["after"]) == "n=3", "values: they stay after an error")


func test_inside_functions(t: SceneTree) -> void:
	var r := await _see("def walk(n):\n    k = n + 1\n    move()\nwalk(2)")
	t._expect(r["ok"] and r["seen"]["scope"] == "walk" and _text(r["seen"]) == "n=2, k=3", "values: inside walk() -> %s" % [r["seen"]])
	t._expect(r["after"] == {"scope": "", "values": []}, "values: gone after walk()")
	r = await _see("total = 1\ndef inner(x):\n    move()\ndef outer(y, go):\n    go(y + 1)\nouter(5, inner)")
	t._expect(r["seen"]["scope"] == "inner" and _text(r["seen"]) == "x=6", "values: the innermost function -> %s" % [r["seen"]])


func test_inside_methods(t: SceneTree) -> void:
	var r := await _see("class W:\n    def __init__(self):\n        self.steps = 2\n        move()\nW()")
	t._expect(r["ok"] and r["seen"]["scope"] == "__init__" and _text(r["seen"]) == "self.steps=2", "values: inside __init__ -> %s" % [r["seen"]])
	r = await _see("class A:\n    def __init__(self, n):\n        self.n = n\n        self.f = len\n        self.me = self\n        move()\n"
			+ "class B(A):\n    def __init__(self):\n        self.b = 1\n        super().__init__(7)\nB()")
	t._expect(r["ok"] and _text(r["seen"]) == "self.b=1, self.n=7, self.me=<B 객체>, n=7", "values: fields first, then the rest -> %s" % [_text(r["seen"])])
	r = await _see("class A:\n    def go(k):\n        move()\n    def many(*all):\n        move()\nA.go(3)")
	t._expect(r["ok"] and _text(r["seen"]) == "k=3", "values: a method called without an object -> %s" % _text(r["seen"]))
	r = await _see("class A:\n    def many(*all):\n        move()\nA().many(3)")
	t._expect(r["ok"] and _text(r["seen"]) == "all=(<A 객체>, 3)", "values: a method without self -> %s" % _text(r["seen"]))
	r = await _see("class A:\n    def go(self):\n        self = 5\n        move()\nA().go()")
	t._expect(r["ok"] and _text(r["seen"]) == "self=5", "values: self with another value -> %s" % _text(r["seen"]))


func test_fast(t: SceneTree) -> void:
	var interp := CodeInterpreter.new()
	var world := GridWorld.new()
	world.load_level(Levels.ALL[0])
	await interp.run(interp.parse(BIG)["program"], WorldHost.new(world))
	var read := func() -> void:
		for e in interp.visible_values()["values"]:
			CodeInterpreter.short_repr(e["value"])
	var ms := await _best_ms(read)
	t._expect(interp.visible_values()["values"].size() == 2 and ms < 5.0, "values: two big values are read in %.2f ms (< 5)" % ms)
	var a: Array = range(9999)
	var ones := {}
	var lists := {}
	for i in 9999:
		ones["i%d" % i] = [i, 1]
	for i in 12:
		lists["i%d" % i] = [i, a]
	var counter := {"kind": "dict", "counter": true, "data": ones}
	var of_lists := {"kind": "dict", "counter": true, "data": lists}
	var many: Array = []
	var many_of_lists: Array = []
	var many_rising: Array = []
	for i in 12:
		many.append(counter)
		many_of_lists.append(of_lists)
		many_rising.append(_rising(CodeInterpreter.RANKED_ENTRIES / 12))
	var cases := {"a big Counter": counter, "a rising Counter": _rising(9999), "12 big Counters": many,
			"12 rising Counters": many_rising, "a Counter of big lists": of_lists, "12 Counters of big lists": many_of_lists}
	for name in cases:
		ms = await _best_ms(func() -> void: CodeInterpreter.short_repr(cases[name]))
		t._expect(ms < 5.0, "values: %s is shortened in %.2f ms (< 5)" % [name, ms])
	var program: Array = interp.parse(BIG + "repeat 50:\n    c = b")["program"]
	var result: Array = [{}]
	var whole := func() -> void: result[0] = await interp.run(program, WorldHost.new(world))
	ms = await _best_ms(whole, 3)
	t._expect(result[0].get("ok", false) and ms < 500.0, "values: 50 big assignments run in %.0f ms (< 500)" % ms)


## Keeps the arguments of the last say() and report().
class CommandHost extends WorldHost:
	var args_of: Dictionary = {}
	var out: PackedStringArray = []

	func run_command(name: String, line: int, robot: int = 0, args: Array = []) -> String:
		args_of[name] = args
		return super(name, line, robot, args)

	func print_line(text: String) -> void:
		out.append(text)


## Records what show_step() is told; asks for the text only when "stepping".
class StepHost extends WorldHost:
	var stepping := false
	var texts: PackedStringArray = []
	var values: Array = []

	func wants_steps() -> bool:
		return stepping

	func show_step(_line: int, text: String, value: Variant) -> void:
		texts.append(text)
		values.append(value)
		stepping = true  # switched on in the middle of a run


## Runs `source` on level number `number` with `host_class`. {"ok", "message", "host", "ms"}.
func _run_on(number: int, source: String, host_class: GDScript) -> Dictionary:
	var world := GridWorld.new()
	world.load_level(Levels.for_map(Levels.ALL[Levels.order()[number - 1]], 0))
	var host: WorldHost = host_class.new(world)
	var interp := CodeInterpreter.new()
	var parsed := interp.parse(source)
	if not parsed["ok"]:
		return {"ok": false, "message": parsed["message"], "host": host, "ms": 0}
	var from := Time.get_ticks_msec()
	var result: Dictionary = await interp.run(parsed["program"], host, 1)
	return {"ok": result["ok"], "message": String(result.get("message", "")), "host": host, "ms": Time.get_ticks_msec() - from}


func test_holds_itself(t: SceneTree) -> void:
	var loop := "a = []\na.append(a)\n"
	var r := await _run_on(24, loop + "say(a)\nprint(a == a, a != a, a in a, a < a)", CommandHost)
	t._expect(r["ok"] and r["ms"] < 1000 and r["host"].args_of["say"] == ["[[...]]"], "values: say() of a list in itself %s %s" % [r["host"].args_of, r["message"]])
	t._expect("|".join(r["host"].out) == "True False True False", "values: it equals itself -> %s" % [r["host"].out])
	r = await _run_on(24, loop + "report(a)", CommandHost)
	t._expect(not r["ok"] and r["ms"] < 1000 and r["message"].contains("보고한 값: [[...]]"), "values: report() of a list in itself -> %s" % r["message"])
	for value in ["(a, {'z': a})", "{1: a}", "{a == 1}"]:
		r = await _run_on(24, loop + "report(%s)" % value, CommandHost)
		t._expect(not r["ok"] and r["message"].contains("보고가 틀렸어요"), "values: report(%s) -> %s" % [value, r["message"]])
	r = await _run_on(24, "a = []\nrepeat 2000:\n    a = [a]\nreport(a)", CommandHost)
	t._expect(not r["ok"] and r["message"].contains("보고가 틀렸어요"), "values: report() of 2000 lists -> %s" % r["message"].left(80))
	var two := loop + "b = []\nb.append(b)\n"
	r = await _run_on(24, two + "print(a == b, a != b, b in [a])", CommandHost)
	t._expect(r["ok"] and r["ms"] < 1000 and "|".join(r["host"].out) == "False True False", "values: two lists in themselves %s %s" % [r["host"].out, r["message"]])
	r = await _run_on(24, two + "print(a < b)", CommandHost)
	t._expect(not r["ok"] and r["ms"] < 500 and r["message"].contains("너무 깊게"), "values: and which is bigger -> %s (%d ms)" % [r["message"], r["ms"]])
	await t._expect_print("a = []\nb = []\nrepeat 1500:\n    a = [a]\n    b = [b]\nprint(a == b, a == [b])", "True False", "values: 1500 lists inside each other are compared")
	await t._expect_print("print(1 == 1.0, True == 1, 'a' == 'a', 'a' != 'b', None == None, None == 0, '1' == 1)", "True True True True True False False", "values: single values compare as before")
	await t._expect_print("print([1, [2, 3]] < [1, [2, 4]], (1, (2,)) > (1, (2, 0)), {'a': [1]} == {'a': [1.0]}, [[1]] == [[2]])", "True False True False", "values: nested lists compare as before")


func test_deep_assignments(t: SceneTree) -> void:
	var source := "a = []\nrepeat 2000:\n    a = [a]"
	var r := await _run_on(1, source, WorldHost)
	t._expect(r["ok"] and r["ms"] < 1000, "values: 2000 lists inside each other, %d ms %s" % [r["ms"], r["message"]])
	r = await _run_on(1, "x = 1\nif x == 1:\n    x = 2\nif x == 1:\n    x = 3\nx = 4", StepHost)
	var host: StepHost = r["host"]
	t._expect(host.texts == PackedStringArray(["", "x == 1", "x = 2", "x == 1", "x = 4"]) and host.values == [null, true, null, false, null],
			"values: text only when steps are wanted %s %s" % [host.texts, host.values])
