extends SceneTree
## Headless checks for the interpreter and level data.
## Run: godot --headless --path . --script res://tests/run_tests.gd
## Each tests/village/test_<name>.gd has `func run(t: SceneTree) -> void` (may await);
## add `-- --only=<name>` to run just that one.

## WorldHost that also records print() output.
class CaptureHost:
	extends WorldHost
	var out: PackedStringArray = []

	func _init(w: GridWorld) -> void:
		super(w)

	func print_line(text: String) -> void:
		out.append(text)


var _failures: int = 0
var _checks: int = 0


func _init() -> void:
	await process_frame
	await _run_all()
	print("\n%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


func _run_source(level: Dictionary, source: String) -> Dictionary:
	var world := GridWorld.new()
	world.load_level(Levels.for_map(level, 0) if level.has("variants") else level)
	var interp := CodeInterpreter.new()
	var parsed := interp.parse(source, PackedStringArray(level.get("banned", [])),
			PackedStringArray(level.get("required", [])))
	if not parsed["ok"]:
		return {"parsed": parsed, "world": world}
	var result: Dictionary = await interp.run(parsed["program"], WorldHost.new(world), 1)
	return {"parsed": parsed, "result": result, "world": world}


## Runs `source` on level 1's map and returns {"ok", "message", "out": printed text joined by "|"}.
func _run_print(source: String, rng_seed: int = 0) -> Dictionary:
	var world := GridWorld.new()
	world.load_level(Levels.ALL[0])
	var interp := CodeInterpreter.new()
	var parsed := interp.parse(source)
	if not parsed["ok"]:
		return {"ok": false, "message": "parse: " + String(parsed["message"]), "out": ""}
	var host := CaptureHost.new(world)
	var result: Dictionary = await interp.run(parsed["program"], host, rng_seed)
	return {"ok": result["ok"], "message": String(result.get("message", "")), "out": "|".join(host.out)}


func _expect_print(source: String, expected: String, label: String) -> void:
	var r := await _run_print(source)
	_expect(r["ok"] and r["out"] == expected, "%s -> %s %s" % [label, r["out"], r["message"]])


func _expect_run_error(source: String, needle: String, label: String) -> void:
	var r := await _run_print(source)
	_expect(not r["ok"] and String(r["message"]).contains(needle), "%s -> %s" % [label, r["message"]])


## Runs a shortcut program on the maps of the level titled `title` (all, or `only`) and expects it to
## fail: either a runtime error containing `expect`, or a finished run whose failure() kind is `expect`.
func _shortcut_fails(title: String, source: String, expect: String, only: Array = []) -> void:
	var level: Dictionary = {}
	for lvl in Levels.ALL:
		if lvl["title"] == title:
			level = lvl
	var parsed := CodeInterpreter.new().parse(source)
	if not parsed["ok"]:
		_expect(false, "%s shortcut parses -> %s" % [title, parsed["message"]])
		return
	for i in Levels.maps(level).size():
		if not only.is_empty() and not i in only:
			continue
		var run: Dictionary = await WorldHost.run_on_map(level, i, parsed["program"])
		var result: Dictionary = run["result"]
		var w: GridWorld = run["world"]
		var failed: bool = String(result.get("message", "")).contains(expect) if not result["ok"] else w.failure().get("kind") == expect
		_expect(failed, "%s map %d: a shortcut fails (%s) -> %s %s" % [title, i, expect, result.get("message", ""), w.failure()])


## Every .gd file under `folder`, subfolders included, sorted.
func _scripts(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder.path_join(sub)))
	found.sort()
	return found


func _run_village(path: String) -> void:
	print("== %s ==" % path.get_file())
	var scr := load(path) as GDScript
	if scr == null or not scr.can_instantiate():
		_expect(false, "%s loads" % path.get_file())
		return
	var test: RefCounted = scr.new()
	await test.call("run", self)


func _run_all() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			await _run_village("res://tests/village/test_%s.gd" % arg.trim_prefix("--only="))
			return

	print("== Every script compiles ==")
	for path in _scripts("res://scripts"):
		var scr := load(path) as GDScript
		_expect(scr != null and scr.can_instantiate(), "%s compiles" % path.get_file())

	print("== Level solutions ==")
	for level in Levels.ALL:
		var out := await _run_source(level, level["solution"])
		var world: GridWorld = out["world"]
		var ok: bool = out["parsed"]["ok"] and out["result"]["ok"] and world.is_solved()
		var why: String = out["parsed"].get("message", "") if not out["parsed"]["ok"] else String(out["result"].get("message", ""))
		_expect(ok, "%s solved (apples %d/%d) %s" % [level["title"], world.collected, world.apple_total, why])
		var lines := CodeInterpreter.count_code_lines(level["solution"])
		_expect(lines <= int(level["par"]), "%s solution %d lines <= par %d" % [level["title"], lines, level["par"]])
		var starter_parse := CodeInterpreter.new().parse(level["starter"]) if level["starter"] != "" else {"ok": true}
		_expect(starter_parse["ok"], "%s starter code parses" % level["title"])
		var maps := Levels.maps(level)
		for i in maps.size():
			var text := "\n".join(PackedStringArray(maps[i]))
			# Flag-choice levels have several G; delivery-order levels end at the last house, not on a G.
			var flags_ok: bool = text.count("G") >= 2 if level.get("rule", "") == "nearest_flag" else (
					text.count("G") == 0 if level.get("deliver", "") == "order" else text.count("G") == 1 + text.count("R"))
			_expect(text.count("S") == 1 and flags_ok, "%s map %d has one S and the right goals" % [level["title"], i])
			var plates: Array = Levels.for_map(level, i).get("houses", [])
			_expect(text.count("M") == plates.size(), "%s map %d has a name plate per house" % [level["title"], i])
		if not out["parsed"]["ok"]:
			continue
		# The reference solution earns all three stars on every map (also with a level's own "star_steps").
		for i in maps.size():
			var ref := WorldHost.reference_steps(level, i)
			var goals := Levels.star_goals(level, i, ref)
			_expect(int(goals[2]["max"]) >= 0, "%s map %d: every star has a target" % [level["title"], i])
			# Seeded levels with "star_steps" are checked per seed below.
			_expect(goals.size() == 3 and Levels.star_mask(goals, lines, maxi(ref, 0)) == 7,
					"%s map %d: the solution earns 3 stars %s" % [level["title"], i, goals])
		var program: Array = out["parsed"]["program"]
		for check in WorldHost.checks(level):
			var run: Dictionary = await WorldHost.run_on_map(level, check["map"], program, check["seed"])
			var vw: GridWorld = run["world"]
			_expect(run["result"]["ok"] and vw.is_solved(), "%s solves map %d seed %d %s" % [
				level["title"], check["map"], check["seed"], run["result"].get("message", "")])
			if level.has("star_steps"):
				var top := int(Levels.star_goals(level, check["map"])[2]["max"])
				_expect(int(run["commands"]) <= top, "%s map %d seed %d: the solution meets star_steps %d -> %d" % [
					level["title"], check["map"], check["seed"], top, run["commands"]])
			if level.has("star_ops"):
				# The target leaves room for another way to write it, but not for twice the work.
				var most := int(Levels.star_goals(level, check["map"])[2]["max"])
				_expect(int(run["ops"]) <= most and most < int(run["ops"]) * 2, "%s map %d seed %d: star_ops %d fits the solution's %d" % [
					level["title"], check["map"], check["seed"], most, run["ops"]])

	print("== Stars ==")
	var plain := {"par": 5}
	var g := Levels.star_goals(plain, 0, 8)
	_expect(g[1] == {"kind": "lines", "max": 5} and g[2] == {"kind": "steps", "max": 8}, "stars: clear, lines, steps %s" % [g])
	_expect(Levels.star_mask(g, 5, 8) == 7, "stars: all three")
	_expect(Levels.star_mask(g, 6, 8) == 5, "stars: too many lines keeps the commands star")
	_expect(Levels.star_mask(g, 5, 9) == 3, "stars: too many commands keeps the lines star")
	_expect(Levels.star_mask(g, 9, 9) == 1, "stars: a clear is always one star")
	_expect(Levels.star_mask(Levels.star_goals(plain), 5, 0) == 3, "stars: unknown commands target is not earned")
	_expect(Levels.star_goals({"par": 5, "star_steps": 12}, 1, 8)[2]["max"] == 12, "stars: star_steps overrides the solution")
	_expect(Levels.star_goals({"par": 5, "star_steps": [12, 20]}, 1, 8)[2]["max"] == 20, "stars: star_steps per map")
	var dice := Levels.star_goals({"par": 5, "seeds": [2]})
	_expect(dice[1] == {"kind": "lines", "max": 8} and dice[2] == {"kind": "lines", "max": 5}, "stars: seeded level has two line stars %s" % [dice])
	_expect(Levels.star_mask(dice, 7, 99) == 3 and Levels.star_mask(dice, 9, 0) == 1, "stars: seeded level ignores commands")
	_expect(Levels.star_goals({"par": 5, "seeds": [2], "star_steps": 9})[2] == {"kind": "steps", "max": 9}, "stars: seeded level with star_steps")
	var calc := Levels.star_goals({"par": 5, "star_ops": [40, 60]}, 1, 8)
	_expect(calc[2] == {"kind": "ops", "max": 60} and not Levels.scores_steps({"par": 5, "star_ops": 40}), "stars: star_ops replaces the commands star %s" % [calc])
	_expect(Levels.star_mask(calc, 5, 99, 60) == 7 and Levels.star_mask(calc, 5, 0, 61) == 3, "stars: run count decides the third star")
	_expect(Levels.star_text(calc[2]) == "실행 60번 이하", "stars: run-count text")
	_expect(Levels.star_marks(5) == "★☆★" and Levels.star_count(5) == 2, "stars: marks and count")
	_expect(Levels.star_text(g[1]) == "코드 5줄 이하" and Levels.star_text(g[2]) == "명령 8번 이하", "stars: goal text")

	var tip := ChapterMenu.star_tip(0, 5, WorldHost.reference_steps(Levels.ALL[0], 0))
	_expect(tip == "%s\n★ 부탁 해결\n☆ 코드 4줄 이하\n★ 명령 4번 이하" % Levels.title(0), "stars: chapter menu tooltip -> %s" % tip)
	_expect(ChapterMenu.star_tip(0, 1).ends_with("☆ 명령 수 줄이기"), "stars: tooltip before the target is known")

	_expect(Levels.SKINS[0]["stars"] == 0 and Levels.skin_unlocked(0, 0), "skins: the first color is free")
	for i in range(1, Levels.SKINS.size()):
		_expect(Levels.skin_stars(i) > Levels.skin_stars(i - 1) and Levels.skin_stars(i) <= Levels.ALL.size() * 3,
				"skins: %s needs more stars than the one before, and no more than there are" % Levels.SKINS[i]["name"])
	_expect(not Levels.skin_unlocked(1, 14) and Levels.skin_unlocked(1, 15), "skins: unlock at the star count")
	_expect(Levels.skin_stars(Levels.SKINS.size() - 1) == Levels.ALL.size() * 3, "skins: the last color needs every star")
	_expect(not Levels.skin_unlocked(99, 999) and not Levels.skin_unlocked(-1, 999), "skins: unknown index is locked")

	print("== Progress export ==")
	var ex_masks: Array = []
	var ex_codes: Array = []
	for i in Levels.ALL.size():
		ex_masks.append(0)
		ex_codes.append("")
	ex_masks[0] = 5
	ex_codes[0] = "move()\nprint(\"a, b\")\n"
	ex_masks[1] = 7
	var table := ProgressExport.csv(ex_masks, ex_codes, "김 하늘")
	var ex_rows := table.trim_prefix(ProgressExport.BOM).split("\r\n")
	_expect(table.begins_with(ProgressExport.BOM), "export: starts with a BOM so Excel reads Korean")
	_expect(ex_rows[0] == "\"" + "\",\"".join(ProgressExport.HEADER) + "\"", "export: header row -> %s" % ex_rows[0])
	_expect(ex_rows[1] == "\"김 하늘\",\"1\",\"첫 걸음\",\"첫 걸음\",\"2\",\"O\",\"코드 4줄 이하\",\"\",\"명령 4번 이하\",\"O\",\"2\",\"4\",\"move()\nprint(\"\"a, b\"\")\n\"",
			"export: a level row keeps stars, targets and quoted code -> %s" % ex_rows[1])
	_expect(table.count("\r\n") == Levels.ALL.size() + 2, "export: a row per level, a header and a total (%d)" % table.count("\r\n"))
	_expect(table.ends_with("\"김 하늘\",\"\",\"\",\"합계\",\"5 / %d\"\r\n" % (Levels.ALL.size() * 3)), "export: total row")
	_expect(ProgressExport._row(["=1+1", "-x", "a\"b"]) == "\"'=1+1\",\"'-x\",\"a\"\"b\"", "export: formulas are shown, not run; quotes doubled")
	var ex_path := OS.get_user_data_dir().path_join("export_test.csv")
	_expect(ProgressExport.csv(ex_masks, ex_codes).contains("\r\n\"\",\"1\",\"첫 걸음\""), "export: without a name the first cell is empty")
	_expect(ProgressExport.file_name(" 김 하늘 ", "2026-01-02_0304") == "code_village_김_하늘_2026-01-02_0304.csv", "export: file name carries the name -> %s" % ProgressExport.file_name(" 김 하늘 ", "2026-01-02_0304"))
	_expect(ProgressExport.file_name("", "s") == "code_village_s.csv" and ProgressExport.file_name("../a\\b:c", "s") == "code_village_a_b_c_s.csv",
			"export: file name is safe -> %s" % ProgressExport.file_name("../a\\b:c", "s"))
	_expect(ProgressExport.save(ex_path, ex_masks, ex_codes, "김 하늘") == "" and FileAccess.get_file_as_bytes(ex_path) == table.to_utf8_buffer(), "export: writes the file")
	_expect(FileAccess.get_file_as_bytes(ex_path).slice(0, 3) == PackedByteArray([0xEF, 0xBB, 0xBF]), "export: the file starts with the UTF-8 BOM bytes")
	DirAccess.remove_absolute(ex_path)
	_expect(ProgressExport.save("Z:/no/such/folder/x.csv", ex_masks, ex_codes).contains("쓸 수 없어요"), "export: reports a path it cannot write")

	print("== Villager clips ==")
	_expect(Villager.load_clip("no_such_clip").is_empty(), "clips: a missing clip is empty (pose from code)")
	for clip_name in Villager.IDLE_CLIPS:
		var clip := Villager.load_clip(clip_name)
		if clip.is_empty():
			print("  skip ", clip_name, " (not converted: run tools/convert_unity_anims.py)")
			continue
		var frames: int = clip["frames"]
		var sized := true
		for bone in clip["rot"]:
			sized = sized and (clip["rot"][bone] as PackedFloat32Array).size() == frames * 4
		for bone in clip["pos"]:
			sized = sized and (clip["pos"][bone] as PackedFloat32Array).size() == frames * 3
		_expect(frames >= 2 and float(clip["length"]) > 0.0 and sized, "clips: %s has a value per frame for every bone" % clip_name)
		for kind in Villager.MODELS:
			var rig: Node3D = (load(Villager.MODELS[kind]) as PackedScene).instantiate()
			var rig_skel: Skeleton3D = rig.find_children("*", "Skeleton3D", true, false)[0]
			var unknown: Array = []
			var far := 0.0
			for bone in clip["rot"]:
				var at := rig_skel.find_bone(Villager.B + bone)
				if at < 0:
					unknown.append(bone)
			# The mirrored axes are right when the legs stay near the rest pose in an idle clip.
			for bone in ["thigh.L", "thigh.R"]:
				var at := rig_skel.find_bone(Villager.B + bone)
				if at >= 0 and clip["rot"].has(bone):
					var d: PackedFloat32Array = clip["rot"][bone]
					far = maxf(far, Quaternion(d[0], d[1], d[2], d[3]).normalized().angle_to(rig_skel.get_bone_rest(at).basis.get_rotation_quaternion()))
			_expect(unknown.is_empty() and far < 0.6, "clips: %s fits the %s rig (unknown bones %s, legs %.2f rad from rest)" % [clip_name, kind, unknown, far])
			rig.free()

	print("== Parser errors ==")
	var lvl: Dictionary = Levels.ALL[0]
	var cases := {
		"move": "괄호",
		"repeat 3\n    move()": "':'",
		"repeat 3:\nmove()": "들여써야",
		"move()\n    move()": "들여쓰기",
		"jump()": "모르는 명령",
		"is_blocked()": "조건",
		"else:\n    move()": "if",
		"while maybe():\n    move()": "모르는 조건",
		"": "비어",
	}
	for src in cases:
		var parsed := CodeInterpreter.new().parse(src)
		var msg: String = parsed.get("message", "")
		_expect(not parsed["ok"] and msg.contains(cases[src]), "error for %s -> %s" % [JSON.stringify(src), msg])

	print("== Syntax variants ==")
	var out := await _run_source(lvl, "for i in range(4):\n\tmove()  # tab indent\n")
	_expect(out["result"]["ok"] and out["world"].is_solved(), "for-range + tab indent + comment")
	out = await _run_source(Levels.ALL[5], "repeat 8:\n    move()\n    if not on_apple():\n        turn_left()\n        turn_right()\n    elif on_apple():\n        pick()\n")
	_expect(out["result"]["ok"] and out["world"].is_solved(), "if not / elif")

	print("== Hidden variants ==")
	var hard := "move()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\npick()\nmove()\nmove()\npick()\nmove()\n"
	out = await _run_source(Levels.ALL[5], hard)
	_expect(out["result"]["ok"] and out["world"].is_solved(), "hard-coded moves solve level 6's visible map")
	var hard_prog: Array = CodeInterpreter.new().parse(hard)["program"]
	var hard_run: Dictionary = await WorldHost.run_on_map(Levels.ALL[5], 1, hard_prog)
	_expect(not hard_run["result"]["ok"] or not hard_run["world"].is_solved(), "hard-coded moves fail a level 6 variant")

	print("== Runtime errors ==")
	out = await _run_source(lvl, "repeat 5:\n    move()\n")
	_expect(not out["result"]["ok"] and out["result"]["line"] == 1, "bump into wall reports line 1")
	out = await _run_source(lvl, "pick()")
	_expect(not out["result"]["ok"], "pick on empty cell fails")
	out = await _run_source(lvl, "while not at_goal():\n    turn_left()\n")
	_expect(not out["result"]["ok"] and String(out["result"]["message"]).contains("반복"), "infinite loop is stopped")
	out = await _run_source(Levels.ALL[1], "repeat 4:\n    move()\n")
	_expect(out["result"]["ok"] and not out["world"].is_solved(), "goal without apples is not solved")

	print("== Banned names ==")
	for level in Levels.ALL:
		for name in level.get("banned", []):
			var src := "while not %s():\n    move()\n" % name
			var parsed := CodeInterpreter.new().parse(src, PackedStringArray(level["banned"]))
			_expect(not parsed["ok"] and String(parsed["message"]).contains("쓸 수 없어요"), "%s bans %s()" % [level["title"], name])

	print("== Values and operators ==")
	await _expect_print("print(7 // 2, 7 % 3, -7 // 2, -7 % 3, 2 ** 10, 7 / 2)", "3 1 -4 2 1024 3.5", "integer math like Python")
	await _expect_print("print(1 + 2 * 3, (1 + 2) * 3, -2 ** 2, 10 - 2 - 3)", "7 9 -4 5", "precedence")
	await _expect_print("print(1 < 2 < 3, 2 in [1, 2], 'a' not in 'abc', True and 0, None or 5, not [])", "True True False 0 5 True", "comparisons and logic")
	await _expect_print("n = 5\nn += 2\nn *= 3\nn //= 4\nn -= 1\nprint(n)", "4", "augmented assignment")
	await _expect_print("print('사과' + str(3), 'ab' * 2, len('hello'), int('42') + 1, float(2), str(2.0))", "사과3 abab 5 43 2.0 2.0", "strings and conversion")
	await _expect_print("a = [3, 1]\na.append(2)\na[0] = 9\nprint(a, len(a), a[-1], a.pop(), a, [0] * 3)", "[9, 1] 3 2 2 [9, 1] [0, 0, 0]", "lists (same list object, like Python)")
	await _expect_print("print(abs(-3), min(4, 2), max([1, 9, 5]), round(2.5), round(3.5), round(2.567, 2))", "3 2 9 2 4 2.57", "builtins")
	await _expect_print("print('a#b')  # real comment", "a#b", "# inside a string is not a comment")
	_expect(CodeInterpreter.count_code_lines("x = '#'\n# note\n\nmove()") == 2, "count_code_lines ignores comments, not # in strings")

	print("== Loops and functions ==")
	await _expect_print("t = 0\nfor i in range(1, 11):\n    if i % 2 == 1:\n        continue\n    if i > 8:\n        break\n    t += i\nprint(t)", "20", "for / continue / break")
	await _expect_print("for c in 'abc':\n    print(c)", "a|b|c", "for over a string")
	await _expect_print("i = 0\nwhile True:\n    i += 1\n    if i == 3:\n        break\nprint(i)", "3", "while True with break")
	await _expect_print("def f(n):\n    if n <= 1:\n        return 1\n    return n * f(n - 1)\nprint(f(5))", "120", "recursion and return")
	await _expect_print("def hi():\n    pass\nprint(hi())", "None", "function without return gives None")
	await _expect_print("n = 0\ndef inc():\n    global n\n    n += 1\ninc()\ninc()\nprint(n)", "2", "global")
	await _expect_print("n = 1\ndef show():\n    print(n)\nshow()", "1", "read a global without global")
	await _expect_print("x = 1\ndef f():\n    x = 2\n    return x\nprint(f(), x)", "2 1", "assignment in a function is local")

	print("== Modules ==")
	await _expect_print("import math\nprint(math.sqrt(16), math.floor(2.7), math.ceil(2.1), math.floor(-0.5), round(math.pi, 2))", "4.0 2 3 -1 3.14", "math")
	var r1 := await _run_print("import random\nprint(random.randint(1, 6), random.randint(1, 6), random.choice(['a', 'b', 'c']))", 7)
	var r2 := await _run_print("import random\nprint(random.randint(1, 6), random.randint(1, 6), random.choice(['a', 'b', 'c']))", 7)
	_expect(r1["ok"] and r1["out"] == r2["out"], "random repeats for the same seed -> %s" % r1["out"])
	await _expect_print("import random\nok = True\nfor i in range(200):\n    v = random.randint(1, 6)\n    if v < 1 or v > 6:\n        ok = False\nprint(ok)", "True", "random.randint stays in range")

	print("== New error messages ==")
	var parse_cases := {
		"if x = 3:\n    move()": "==",
		"if True:\n    move()\nelse if True:\n    move()": "elif",
		"break": "반복문",
		"return 1": "def",
		"print('hi)": "따옴표",
		"mvoe()": "move",
		"import os": "math, random",
		"move() move()": "이해할 수 없는",
		"x = (1 + 2": "괄호",
		"get_x()": "값을 알려",
		"1 + 2": "print",
		"move = 3": "이미 있는 이름",
		"def move():\n    pass": "이미 있는 이름",
		"x = 1 if True": "else",
		"def f(a=1, b):
    pass": "기본값",
		"a, *b, *c = [1]": "하나만",
		"from os import path": "math, random",
		"from math import nope": "있는 것",
		"with x:\n    pass": "아직",
		"raise": "except 안에서",
		"raise Oops(1)": "오류 이름",
		"f(a=1, 2)": "이름 붙은 값",
		"class A:\n    move()": "메서드",
		"class A:\n    def go():\n        pass": "self",
		"x = 1\ndef f():\n    class B:\n        pass": "바깥",
		"x = 3 @ 2": "글자",
	}
	for src in parse_cases:
		var parsed := CodeInterpreter.new().parse(src)
		var msg: String = parsed.get("message", "")
		_expect(not parsed["ok"] and msg.contains(parse_cases[src]), "parse error for %s -> %s" % [JSON.stringify(src), msg])
	await _expect_run_error("print(math.sqrt(4))", "import math", "module used before import")
	await _expect_run_error("print(y)", "아직 만들지 않은 변수", "unknown variable")
	await _expect_run_error("print('a' + 1)", "str()", "string + number")
	await _expect_run_error("print(1 / 0)", "0으로", "division by zero")
	await _expect_run_error("repeat 7 / 2:\n    move()", "//", "repeat needs an integer")
	await _expect_run_error("move(1)", "아무것도", "command takes no values")
	await _expect_run_error("walk(2)\ndef walk(n):\n    move()", "위에", "function called before def")
	await _expect_run_error("def f(n):\n    return f(n + 1)\nf(0)", "깊이", "runaway recursion is stopped")
	await _expect_run_error("n = 0\ndef inc():\n    n += 1\ninc()", "global", "local read before assignment")
	await _expect_run_error("a = [1]\nprint(a[3])", "범위", "index out of range")
	await _expect_run_error("def f(a, b):\n    pass\nf(1)", "2개", "wrong number of values")

	print("== Classes ==")
	var counter := "class Counter:\n    start = 10\n    def __init__(self, step):\n        self.n = Counter.start\n        self.step = step\n    def add(self):\n        self.n += self.step\n        return self.n\n"
	await _expect_print(counter + "c = Counter(5)\nd = Counter(1)\nc.add()\nprint(c.add(), d.add(), c.n, d.n, c == d, c == c)", "20 11 20 11 False True", "fields are per object")
	var shapes := "class Animal:\n    def __init__(self, name):\n        self.name = name\n    def sound(self):\n        return '...'\n    def speak(self):\n        return self.name + ': ' + self.sound()\nclass Dog(Animal):\n    def __init__(self, name):\n        super().__init__(name)\n        self.tricks = []\n    def sound(self):\n        return '멍멍'\n"
	await _expect_print(shapes + "print(Animal('고양이').speak())\nprint(Dog('바둑이').speak())", "고양이: ...|바둑이: 멍멍", "inheritance, override, super()")
	await _expect_print("class A:\n    pass\na = A()\na.x = 3\nprint(a.x, A)", "3 <class A>", "attributes set from outside")
	await _expect_run_error("class A:\n    pass\nprint(A().missing)", "self.missing", "missing attribute")
	await _expect_run_error("class A:\n    def __init__(self, x):\n        self.x = x\nA()", "self 말고 값 1개", "constructor arity")
	await _expect_run_error("class A:\n    def go(self):\n        super().go()\nA().go()", "물려받은", "super() without a base")
	await _expect_run_error("x = 5\nclass B(x):\n    pass", "class 이름", "base must be a class")
	var need_class := CodeInterpreter.new().parse("move()", PackedStringArray(), PackedStringArray(["class"]))
	_expect(not need_class["ok"] and String(need_class["message"]).contains("class"), "required class is enforced")
	var need_inherit := CodeInterpreter.new().parse("class A:\n    pass", PackedStringArray(), PackedStringArray(["class", "inherit"]))
	_expect(not need_inherit["ok"] and String(need_inherit["message"]).contains("물려받는"), "required inheritance is enforced")

	print("== Tuples ==")
	await _expect_print("p = (3, 4)\nx, y = p\nprint(p, x + y, len(p), p[0], (5,), (), (1, 2) + (3,))", "(3, 4) 7 2 3 (5,) () (1, 2, 3)", "tuple basics")
	await _expect_print("a, b = 1, 2\na, b = b, a\nprint(a, b)", "2 1", "swap with tuples")
	await _expect_print("def mm(xs):\n    return min(xs), max(xs)\nlo, hi = mm([4, 1, 9])\nprint(lo, hi)", "1 9", "return a tuple")
	await _expect_print("for i, x in enumerate(['a', 'b']):\n    print(i, x)", "0 a|1 b", "enumerate")
	await _expect_print("for x, y in [(1, 2), (3, 4)]:\n    print(x * y)", "2|12", "for unpacks tuples")
	await _expect_print("print((1, 5) < (2, 0), (1, 2) == (1, 2), min([(3, 'c'), (1, 'z')]), sorted([(2, 1), (1, 9)]))", "True True (1, 'z') [(1, 9), (2, 1)]", "tuples compare item by item")
	await _expect_print("print(list(zip([1, 2], ['a', 'b'])), 2 in (1, 2), (0, 1).count(1))", "[(1, 'a'), (2, 'b')] True 1", "zip, in, count")
	await _expect_run_error("p = (1, 2)\np[0] = 5", "튜플은", "tuples cannot change")
	await _expect_run_error("a, b = (1, 2, 3)", "3개", "unpack count mismatch")

	print("== Dictionaries ==")
	await _expect_print("d = {'apple': 2, 'corn': 1}\nd['apple'] += 1\nd['carrot'] = 4\nprint(d, len(d), d['apple'], d.get('x', 0), 'corn' in d)", "{'apple': 3, 'corn': 1, 'carrot': 4} 3 3 0 True", "dict basics")
	await _expect_print("d = {'a': 1, 'b': 2}\nfor k, v in d.items():\n    print(k, v)\nprint(d.keys(), d.values(), sorted(d))", "a 1|b 2|['a', 'b'] [1, 2] ['a', 'b']", "items, keys, values")
	await _expect_print("c = {}\nfor w in ['x', 'y', 'x']:\n    c[w] = c.get(w, 0) + 1\nprint(c)", "{'x': 2, 'y': 1}", "counting pattern")
	await _expect_print("d = {(1, 2): 'a', 1: 'one'}\nprint(d[(1, 2)], d[1.0], dict([('k', 9)]), d.pop(1), d)", "a one {'k': 9} one {(1, 2): 'a'}", "tuple keys, 1 == 1.0, dict(), pop")
	await _expect_print("d = {'a': 1}\ndel d['a']\nx = [1, 2, 3]\ndel x[0]\nprint(d, x, {} == {}, {'a': 1} == {'a': 1})", "{} [2, 3] True True", "del and equality")
	await _expect_print("act = {'p': print}\nact['p']('hi')\nprint(sum([1, 2, 3]), None is None, 1 is not None)", "hi|6 True True", "functions in a dict, sum, is")
	await _expect_run_error("d = {}\nprint(d['nope'])", ".get(", "missing key")
	await _expect_run_error("d = {[1]: 2}", "키로 쓸 수 없어요", "lists cannot be keys")

	print("== Strings and list methods ==")
	await _expect_print("s = 'Hello World'\nprint(s.lower(), s.upper(), s.split(), '-'.join(['a', 'b']), s.replace('o', '0'), s.count('l'), s.startswith('He'))", "hello world HELLO WORLD ['Hello', 'World'] a-b Hell0 W0rld 3 True", "string methods")
	await _expect_print("x = [3, 1, 2]\nx.sort()\nx.insert(0, 9)\nx.remove(1)\nprint(x, x.index(3))\nx.reverse()\nprint(x)", "[9, 2, 3] 2|[3, 2, 9]", "list methods")

	print("== Slicing, f-strings, sets ==")
	await _expect_print("s = 'ELPPA'
x = [0, 1, 2, 3, 4]
print(s[::-1].lower(), s[1:3], s[-2:], x[::2], x[3:1:-1], x[:], (1, 2, 3)[1:])", "apple LP PA [0, 2, 4] [3, 2] [0, 1, 2, 3, 4] (2, 3)", "slicing")
	await _expect_print("n = 3
name = '마르타'
print(f'{name}님, 사과 {n}개!', f'{n * 2 + 1}', f'{{}}', f'{2 / 3:.2f}')", "마르타님, 사과 3개! 7 {} 0.67", "f-strings")
	await _expect_print("s = {1, 2, 2}
s.add(5)
t = set([2, 3])
print(s, len(s), 2 in s, s | t, s & t, s - t, set(), {1, 2} == {2, 1})", "{1, 2, 5} 3 True {1, 2, 5, 3} {2} {1, 5} set() True", "sets")
	await _expect_run_error("n = 1
print(f'{n:q}')", "형식", "unknown f-string spec")
	await _expect_run_error("s = set()
s.remove(1)", "집합 안에", "remove missing from set")

	print("== try / except ==")
	await _expect_print("try:
    print(1 / 0)
except ZeroDivisionError as e:
    print('잡았다', e)
print('계속')", "잡았다 0으로 나눌 수 없어요.|계속", "catch with as")
	await _expect_print("d = {}
try:
    v = d['x']
except (IndexError, KeyError):
    print('k')
finally:
    print('f')", "k|f", "tuple of names and finally")
	await _expect_print("try:
    v = [1][5]
except Exception:
    print('any')", "any", "Exception catches all")
	await _expect_print("for i in range(3):
    try:
        if i == 1:
            int('x')
        print(i)
    except ValueError:
        print('bad')", "0|bad|2", "try inside a loop")
	await _expect_run_error("try:
    print(1 / 0)
except KeyError:
    pass", "0으로", "unmatched except lets the error through")
	await _expect_run_error("try:
    while True:
        pass
except Exception:
    print('no')", "너무 길어요", "endless loops cannot be caught")
	var try_cases := {
		"try:
    move()": "except",
		"except Blocked:
    pass": "try",
		"try:
    move()
except Oops:
    pass": "모르는 예외",
	}
	for src in try_cases:
		var parsed := CodeInterpreter.new().parse(src)
		_expect(not parsed["ok"] and String(parsed["message"]).contains(try_cases[src]), "parse error for %s -> %s" % [JSON.stringify(src), parsed.get("message", "")])
	var lvl1: Dictionary = Levels.ALL[0]
	var caught := await _run_source(lvl1, "repeat 9:
    try:
        move()
    except Blocked:
        pass")
	_expect(caught["result"]["ok"] and caught["world"].at_goal(), "Blocked from a wall can be caught")

	print("== Doors, horses, speech ==")
	var dw := GridWorld.new()
	dw.load_level({"map": ["#####", "#SDG#", "#####"], "facing": "E", "sign": "X", "password": "open"})
	_expect(dw.is_blocked() and dw.say(0, "nope") != "" and dw.say(0, "open") == "" and not dw.is_blocked(), "door opens with the password")
	var hw := GridWorld.new()
	hw.load_level({"map": ["##.##", "#SH.G", "##.##"], "facing": "E", "horse_dir": "S"})
	_expect(hw.horse_ahead() and not hw.move(), "horse blocks the robot")
	hw.tick()
	_expect(hw.horses[0] == Vector2i(2, 2) and hw.move(), "horse steps away, robot passes")
	var sw := GridWorld.new()
	sw.load_level({"map": ["#####", "#SAG#", "#####"], "facing": "E", "customer": "이반", "speech": "{customer}님, 사과 {apples}개"})
	sw.move()
	sw.pick()
	sw.move()
	_expect(sw.failure().get("kind") == "speech" and sw.say(0, "이반님, 사과 1개") == "" and sw.is_solved(), "speech must match the template")

	print("== Comprehensions, lambda, keyword args, raise ==")
	await _expect_print("x = 9\nprint([n * 2 for n in range(4)], [n for n in range(10) if n % 3 == 0], x)", "[0, 2, 4, 6] [0, 3, 6, 9] 9", "list comprehension keeps outer x")
	await _expect_print("n = 'outer'\nsq = [n * n for n in [1, 2, 3]]\nprint(sq, n)", "[1, 4, 9] outer", "comprehension variable has its own scope")
	await _expect_print("print({k: v for k, v in [('a', 1), ('b', 2)]}, {c for c in 'abca'}, sum(x for x in range(5)))", "{'a': 1, 'b': 2} {'a', 'b', 'c'} 10", "dict/set comprehension and sum(generator)")
	await _expect_print("pts = [(3, 1), (1, 5), (2, 2)]\nprint(sorted(pts, key=lambda p: p[1]), sorted([3, 1, 2], reverse=True), max(pts, key=lambda p: p[0] + p[1]), min(['bb', 'a', 'ccc'], key=len))", "[(3, 1), (2, 2), (1, 5)] [3, 2, 1] (1, 5) a", "sorted/min/max with key and reverse")
	await _expect_print("ws = ['b', 'a', 'c']\nws.sort(reverse=True)\nf = lambda a, b: a * 10 + b\nprint(ws, f(4, 2), print == print)", "['c', 'b', 'a'] 42 True", "list.sort(reverse), lambda call")
	await _expect_print("def area(w, h):\n    return w * h\nprint(area(h=3, w=2), area(4, h=5))", "6 20", "keyword arguments for def")
	await _expect_print("print(1, 2, 3, sep='-')", "1-2-3", "print sep=")
	await _expect_print("try:\n    raise ValueError('너무 커요')\nexcept ValueError as e:\n    print('잡음:', e)", "잡음: 너무 커요", "raise and catch")
	await _expect_print("try:\n    try:\n        x = 1 / 0\n    except ZeroDivisionError:\n        print('안쪽')\n        raise\nexcept ZeroDivisionError:\n    print('바깥')", "안쪽|바깥", "bare raise re-raises")
	await _expect_run_error("raise KeyError('없음')", "KeyError: 없음", "uncaught raise shows its name")
	await _expect_run_error("print(sorted([1, 2], key=3))", "부를 수 있는 함수가 아니에요", "key must be callable")
	await _expect_run_error("print(len([1], key=1))", "key=", "len has no key=")

	var naive: String = Levels.ALL[22]["solution"]  # level 23 picks in reading order
	var near_prog: Array = CodeInterpreter.new().parse(naive)["program"]
	var near_run: Dictionary = await WorldHost.run_on_map(Levels.ALL[33], 0, near_prog)
	_expect(not near_run["result"]["ok"] and String(near_run["result"]["message"]).contains("가까운"), "reading-order picking fails nearest_first")

	print("== Item worlds ==")
	var iw := GridWorld.new()
	iw.load_level({"map": ["#######", "#SACKG#", "#######"], "facing": "E", "report": "count"})
	_expect(iw.item_kinds() == ["apple", "carrot", "corn"] and iw.apples_left() == 1, "mixed items load")
	iw.move()
	_expect(iw.item_here() == "apple" and iw.pick() and iw.picked == {"apple": 1}, "pick counts by kind")
	_expect(iw.report({"apple": 2}) != "" and iw.report({"apple": 1}) == "", "report checks counts")
	_expect(iw.face(0, "S") == 1 and iw.face(0, "N") == 2 and iw.face(0, "x") == -1, "face turns")
	var ow := GridWorld.new()
	ow.load_level({"map": ["####", "#SG#", "####"], "facing": "E", "order": {"corn": 2}})
	_expect(ow.drop(0, "corn") != "", "drop only at the goal")
	ow.move()
	ow.drop(0, "corn")
	_expect(ow.failure().get("kind") == "order", "half an order is not solved")
	ow.drop(0, "corn")
	_expect(ow.is_solved(), "full order is solved")

	print("== Chapters and reference steps ==")
	var listed: Array = []
	for ch in Levels.CHAPTERS:
		listed.append_array(ch["levels"])
	var sorted_listed := listed.duplicate()
	sorted_listed.sort()
	_expect(sorted_listed == range(Levels.ALL.size()), "chapters list every level exactly once")
	# self and inheritance are the hardest ideas in the course, so the data chapters come before them.
	var class_chapter := Levels.chapter_of(18)
	_expect(Levels.CHAPTERS[class_chapter]["title"] == "객체와 클래스" and class_chapter + 1 == 14, "the class chapter is chapter 14 (now %d)" % (class_chapter + 1))
	for i in Levels.ALL.size():
		var level: Dictionary = Levels.ALL[i]
		if level.has("seeds"):
			continue
		var w := GridWorld.new()
		w.load_level(Levels.for_map(level, 0))
		var host := WorldHost.new(w)
		await CodeInterpreter.new().run(CodeInterpreter.new().parse(level["solution"])["program"], host, 1)
		_expect(host.commands > 0 and w.is_solved(), "%s reference needs %d commands" % [level["title"], host.commands])

	print("== Villagers and dialogue ==")
	_expect(Dialogue.LEVELS.size() == Levels.ALL.size(), "one dialogue entry per level (%d / %d)" % [Dialogue.LEVELS.size(), Levels.ALL.size()])
	for i in Dialogue.LEVELS.size():
		var d: Dictionary = Dialogue.LEVELS[i]
		var ok_entry: bool = Dialogue.CAST.has(d.get("who", "")) and not d.get("intro", []).is_empty() \
				and String(d.get("success", "")) != "" and d.get("hints", []).size() >= 1
		_expect(ok_entry, "dialogue %d has a known speaker, intro, hints and success" % (i + 1))
	for style in Dialogue.FAIL:
		for kind in ["apples", "goal", "error", "other", "order", "report", "rule", "speech"]:
			_expect(Dialogue.FAIL[style].has(kind), "fail style %s has %s" % [style, kind])
	for style in Dialogue.FAIL:
		for kind in ["lines", "steps", "ops"]:
			_expect(String(Dialogue.STAR.get(style, {}).get(kind, "")) != "", "star hint style %s has %s" % [style, kind])
	for i in Levels.ALL.size():
		for goal in Levels.star_goals(Levels.ALL[i]):
			if goal["kind"] != "clear":
				_expect(Dialogue.star_hint(i, goal["kind"]) != "", "level %d has a hint for its %s star" % [i + 1, goal["kind"]])
	_expect(SpeechBubble.format("a [code]s[0][/code] b") == "a [color=#2f6db5][code]s[lb]0][/code][/color] b", "bubble formats code and escapes [")
	var holder := Node3D.new()
	get_root().add_child(holder)
	for who in Dialogue.CAST:
		var look: Dictionary = Dialogue.CAST[who]["look"]
		var v := Villager.new()
		holder.add_child(v)
		v.setup(look)
		var names := {}
		for mi in v.find_children("*", "MeshInstance3D", true, false):
			names[String(mi.name)] = mi.visible
		var prefix := "Villager_Male_" if look["model"] == "male" else "Villager_Female_"
		var missing := []
		for p in look["parts"]:
			if not names.get(prefix + p, false) and not names.get(p, false):
				missing.append(p)
		if look.get("item", "") != "" and not names.get(look["item"], false):
			missing.append(look["item"])
		_expect(missing.is_empty(), "villager %s outfit parts exist %s" % [who, missing])
		var head := v.head_position()
		_expect(head.y > 1.6 and head.y < 2.3, "villager %s stands about %.2f m tall" % [who, head.y])
	holder.queue_free()

	print("== Robots and routes ==")
	await _expect_print("r = robots()\nprint(len(r), r[0].name, r[0].get_x(), r[0] == robots()[0])", "1 주황 1 True", "robots() list")
	await _expect_print("print(route(), segments())", "['F', 'F', 'F', 'F'] [4]", "route() on level 1")
	var two := {"map": ["#####", "#S.G#", "#R.G#", "#####"], "facing": "E"}
	var tw := GridWorld.new()
	tw.load_level(two)
	var tp := CodeInterpreter.new().parse("for r in robots():\n    while not r.at_goal():\n        r.move()\n")
	var tr: Dictionary = await CodeInterpreter.new().run(tp["program"], WorldHost.new(tw))
	_expect(tr["ok"] and tw.is_solved() and tw.robot_count() == 2, "two robots each reach a goal")
	var block := {"map": ["#####", "#S.R#", "#..G#", "#..G#", "#####"], "facing": "E"}
	var bw := GridWorld.new()
	bw.load_level(block)
	bw.move(0)
	_expect(bw.is_blocked(0), "a robot blocks another robot")
	await _run_python_more()

	for path in _scripts("res://tests/village"):
		await _run_village(path)


## Python syntax, builtins and methods added for the "all of Python" chapters.
## The expected texts come from running the same code in real Python 3.
func _run_python_more() -> void:
	print("== More Python (checked against real Python) ==")
	await _expect_print("x = 5\nprint('big' if x > 3 else 'small', [n if n % 2 else -n for n in range(4)])", "big [0, 1, -2, 3]", "conditional expression")
	await _expect_print("for n in [3, 5, 7]:\n    if n % 2 == 0:\n        print('even', n)\n        break\nelse:\n    print('no even')\ni = 0\nwhile i < 3:\n    i += 1\n    if i == 2:\n        break\nelse:\n    print('never')\nprint(i)", "no even|2", "for/while else")
	await _expect_print("a = b = [0]\nb.append(1)\nprint(a, a is b)\nfirst, *rest = [1, 2, 3]\n*init, last = 'abc'\nprint(first, rest, init, last)\nx, (y, z) = 1, (2, 3)\nprint(x + y + z)", "[0, 1] True|1 [2, 3] ['a', 'b'] c|6", "chained and starred assignment")
	await _expect_print("x = 2\nx **= 3\nx |= 1\nx ^= 3\nx <<= 2\nx >>= 1\nx &= 7\nprint(x)", "4", "augmented bit operators")
	await _expect_print("def greet(name, greeting='안녕', *rest, **opts):\n    return f'{greeting}, {name}{len(rest)}{sorted(opts)}'\nprint(greet('철수'))\nprint(greet('영희', '반가워', 1, 2, mark='!'))\nprint(greet(greeting='hi', name='a'))\ndef add(*nums):\n    return sum(nums)\nprint(add(), add(1, 2, 3), add(*[4, 5]))\ndef show(**kw):\n    return kw\nprint(show(a=1, **{'b': 2}))", "안녕, 철수0[]|반가워, 영희2['mark']|hi, a0[]|0 6 9|{'a': 1, 'b': 2}", "defaults, *args, **kwargs")
	await _expect_print("def push(x, box=[]):\n    box.append(x)\n    return box\npush(1)\nprint(push(2))", "[1, 2]", "default values are made once")
	await _expect_print("def f(x: int, y: float = 1.5) -> float:\n    return x * y\nn: int = 4\nprint(f(n))", "6.0", "type hints")
	await _expect_print("total = (1 +\n         2 +\n         3)\nitems = [\n    'a',\n    'b',\n]\ns = 'x' + \\\n    'y'\nprint(total, items, s)", "6 ['a', 'b'] xy", "lines joined in brackets and after a backslash")
	await _expect_print("def f():\n    \"\"\"두 줄\n    설명\"\"\"\n    return 1\ntext = \"\"\"a\nb\"\"\"\nprint(f(), text.split('\\n'), len(text))", "1 ['a', 'b'] 3", "docstrings and triple-quoted strings")
	await _expect_print("a = 1; b = 2\nif a < b: print('lt'); print('both')\nfor i in range(2): print(i)\nwhile False: pass\nprint(a + b)", "lt|both|0|1|3", "semicolons and one-line blocks")
	await _expect_print("print(r'a\\nb', len(r'\\t'), 'q\\'s', \"tab\\tend\")", "a\\nb 2 q's tab\tend", "raw strings and escapes")
	await _expect_print("print(0x1F, 0o17, 0b101, 1_000, 1e3, 2.5e-1)", "31 15 5 1000 1000.0 0.25", "number literals")
	await _expect_print("print(5 ^ 3, ~5, 1 << 3, 16 >> 2, 6 & 3, 6 | 3, {1, 2} ^ {2, 3})", "6 -6 8 4 2 7 {1, 3}", "bit operators")
	await _expect_print("print('a', 'b', sep='-', end='')\nprint('!')\nprint(1, 2, end=' ')\nprint(3)\nprint(*[1, 2, 3], sep=',')", "a-b!|1 2 3|1,2,3", "print sep and end")
	await _expect_print("print('%d개 %s %.2f %5.1f|%-4s|%03d %x %%' % (3, 'a', 3.14159, 2.26, 'ab', 7, 255))\nprint('%s님' % '철수', '%r' % 'a', '%+d' % 5)", "3개 a 3.14   2.3|ab  |007 ff %|철수님 'a' +5", "% formatting")
	await _expect_print("print('{}님 {}개'.format('a', 3), '{1}{0}'.format('x', 'y'), '{name:>4}|{0:.1%}'.format(0.25, name='b'), '{{}}'.format(), '{!r}'.format('q'))", "a님 3개 yx    b|25.0% {} 'q'", "str.format")
	await _expect_print("x = 7\nname = 'ab'\npi = 3.14159\nprint(f'{x:>3}|{x:<3}|{x:^5}|{x:03}|{name:*^6}|{pi:.3f}|{1234567:,}|{0.5:.0%}|{255:#x}|{5:b}|{-3:+d}|{x=}|{name!r}')\nprint(f'{12345.678:.2e}|{1.5:g}|{100000.0:g}|{1e6:g}|{0.000123:g}|{123456789:g}|{3.0}|{2:5.1f}|{-2.5:08.2f}|{1234.5:,.1f}')", "  7|7  |  7  |007|**ab**|3.142|1,234,567|50%|0xff|101|-3|x=7|'ab'|1.23e+04|1.5|100000|1e+06|0.000123|1.23457e+08|3.0|  2.0|-0002.50|1,234.5", "f-string format specs")
	await _expect_print("print(format(3.14159, '.1f'), format(42, '>5'), format('a', '^3') + '|', format(10, 'x'))", "3.1    42  a | a", "format()")
	await _expect_print("print(any([0, 1]), all([]), list(map(abs, [-1, 2])), list(map(lambda a, b: a * b, [1, 2], [3, 4])), list(filter(None, [0, 3, ''])), list(filter(lambda n: n > 1, [1, 2, 3])))\nprint(list(reversed('abc')), divmod(-7, 2), pow(2, 10), pow(3, 4, 5), ord('A'), chr(44032), bin(5), hex(-255), oct(8), int('ff', 16), int('0b11', 0), bool(''), bool([0]), round(2.567, 2))", "True True [1, 2] [3, 8] [3] [2, 3]|['c', 'b', 'a'] (-4, 1) 1024 1 65 가 0b101 -0xff 0o10 255 3 False True 2.57", "more builtins")
	await _expect_print("class A:\n    pass\nclass B(A):\n    pass\nprint(isinstance(B(), A), isinstance(A(), B), isinstance(3, (str, int)), isinstance(True, int), type(3) == int, type('a'), type(A()) == A, type([]) is list, type(2.0))", "True False True True True <class 'str'> True True <class 'float'>", "isinstance and type")
	await _expect_print("it = iter([1, 2])\nprint(next(it), next(it), next(it, 'end'))\nfor x in iter('ab'):\n    print(x)", "1 2 end|a|b", "iter and next")
	await _expect_print("s = '  Hello World  '\nprint(s.strip().find('o'), s.rfind('o'), s.find('z'), '12'.isdigit(), 'ab'.isalpha(), '한글'.isalpha(), 'a1'.isalnum(), 'AB'.isupper(), 'ab'.islower(), ' '.isspace(), ''.isdigit())\nprint(s.lstrip() + '|', s.rstrip() + '|', 'hello world'.title(), 'hELLO'.capitalize(), '7'.zfill(3), '-7'.zfill(4), 'ab'.center(6, '*'), 'abc'.center(6, '*'), 'ab'.ljust(4) + '|', 'ab'.rjust(4), 'xxhixx'.strip('x'), 'aBc'.swapcase(), 'a  b\\tc'.split())", "4 9 -1 True True True True True True True False|Hello World  |   Hello World| Hello World Hello 007 -007 **ab** *abc** ab  |   ab hi AbC ['a', 'b', 'c']", "more string methods")
	await _expect_print("x = [1, 2]\nx.extend((3, 4))\ny = x.copy()\nx.clear()\nx += 'ab'\nprint(x, y)\nx = [0, 1, 2, 3, 4]\nx[1:3] = ['a']\ndel x[::2]\nprint(x)\nd = {'a': 1}\nd.update({'b': 2})\nd.update([('c', 3)])\nprint(d.setdefault('a', 9), d.setdefault('z', 0), d)\ne = d.copy()\nd.clear()\nprint(d, len(e), d | {'q': 1})\ns = {1, 2, 3}\nprint(s.union([4]), s.intersection({2, 9}), s.difference([1]), s.symmetric_difference({3, 4}), {1}.issubset(s), s.issuperset({1, 2}), s.isdisjoint({7}), {1, 2} <= s, s > {1})", "['a', 'b'] [1, 2, 3, 4]|['a', 4]|1 0 {'a': 1, 'b': 2, 'c': 3, 'z': 0}|{} 4 {'q': 1}|{1, 2, 3, 4} {2} {2, 3} {1, 2, 4} True True True True True", "list, dict and set methods")
	await _expect_print("a = [1]\nb = a\nb += [2]\nprint(a)", "[1, 2]", "+= changes the list itself")
	await _expect_print("from math import sqrt, pi as PI\nimport math as m\nimport random as r\nfrom random import *\nprint(sqrt(16), round(PI, 2), m.floor(2.5), randint(1, 1), choice('a'), r.randint(2, 2))", "4.0 3.14 2 1 a 2", "from/as imports")
	await _expect_print("assert 1 + 1 == 2\ntry:\n    assert 2 < 1, '틀림'\nexcept AssertionError as e:\n    print('잡음', e)", "잡음 틀림", "assert")
	await _expect_print("print([a * b for a in [1, 2] for b in [3, 4]], [(i, j) for i in range(3) for j in range(i)], {k: v for k, v in [('a', 1)]}, [x for x in range(10) if x % 2 if x > 4], [x if x > 0 else 0 for x in [-1, 2]])", "[3, 4, 6, 8] [(1, 0), (2, 0), (2, 1)] {'a': 1} [5, 7, 9] [0, 2]", "nested comprehensions")
	await _expect_print("for i, (a, b) in enumerate([(1, 2), (3, 4)], start=1):\n    print(i, a + b)\nprint(list(enumerate('ab', 1)), sum([1, 2], 10))", "1 3|2 7|[(1, 'a'), (2, 'b')] 13", "for with nested targets")
	await _expect_print("x = 1\ndel x\ntry:\n    print(x)\nexcept NameError:\n    print('gone')", "gone", "del a variable")
	await _expect_print("class P:\n    def __init__(self, x=0, y=0):\n        self.x = x\n        self.y = y\np = P(y=5)\nprint(p.x, p.y)", "0 5", "keyword arguments to a class")
	await _expect_print("print([*'ab', *[1]], (*range(2),), [*{'k': 1}])", "['a', 'b', 1] (0, 1) ['k']", "unpacking into lists and tuples")
	await _expect_print("x = [1, 2, 3]\nx[1:] = [9]\nprint(x)\nx[1:1] = [7, 8]\nprint(x)\nx[::2] = ['a', 'b']\nprint(x)", "[1, 9]|[1, 7, 8, 9]|['a', 7, 'b', 9]", "slice assignment grows and shrinks")
	await _expect_print("print(0.1 + 0.2, 1 / 3, 2 ** 0.5, 1e-5, 1e16, 1e15, 123456789.123, -0.5, 2.0, 1e22, 0.0001, 3.14e-10)", "0.30000000000000004 0.3333333333333333 1.4142135623730951 1e-05 1e+16 1000000000000000.0 123456789.123 -0.5 2.0 1e+22 0.0001 3.14e-10", "float printing")
	await _expect_print("import math\nprint(math.gcd(12, 18), math.gcd(4, 6, 10), math.lcm(4, 6), math.factorial(5), math.isqrt(10), math.comb(5, 2), math.perm(5, 2), math.prod([1, 2, 3, 4]))\nprint(math.sin(0), math.cos(0), round(math.sin(math.pi / 2), 3), math.degrees(math.pi), math.radians(180), math.log(math.e), math.log10(1000), math.log2(8), math.log(8, 2), math.exp(0))\nprint(math.hypot(3, 4), math.dist((0, 0), (3, 4)), math.fabs(-2), math.trunc(-2.7), math.floor(-2.5), math.ceil(2.1), math.inf > 10 ** 9, math.e, math.tau, math.isclose(0.1 + 0.2, 0.3), math.atan2(1, 1) == math.pi / 4)", "6 2 12 120 3 10 20 24|0.0 1.0 1.0 180.0 3.141592653589793 1.0 3.0 3.0 3.0 1.0|5.0 5.0 2.0 -2 -3 3 True 2.718281828459045 6.283185307179586 True True", "math functions")
	await _expect_print("import random\nx = [1, 2, 3, 4, 5]\nrandom.shuffle(x)\nprint(sorted(x), len(random.sample(x, 3)), len(set(random.sample(x, 5))), 1 <= random.uniform(1, 2) <= 2, random.randrange(10) < 10, random.randrange(2, 3), random.randrange(0, 10, 5) in [0, 5])\nrandom.seed(5)\na = random.random()\nrandom.seed(5)\nprint(a == random.random())", "[1, 2, 3, 4, 5] 3 5 True True 2 True|True", "random module")
	await _expect_print("from collections import Counter\nc = Counter('banana')\nprint(c, c['a'], c['z'], c.most_common(1), c.most_common(2))\nc.update(['a', 'z'])\nprint(c['a'], c['z'], c.total(), sorted(c.elements())[:3], len(c))\nprint(Counter([1, 1, 2]) + Counter([2, 3]), Counter('aab') - Counter('a'), dict(Counter('xyx')), Counter())", "Counter({'a': 3, 'n': 2, 'b': 1}) 3 0 [('a', 3)] [('a', 3), ('n', 2)]|4 1 8 ['a', 'a', 'a'] 4|Counter({1: 2, 2: 2, 3: 1}) Counter({'a': 1, 'b': 1}) {'x': 2, 'y': 1} Counter()", "collections.Counter")
	await _expect_print("from collections import defaultdict\nd = defaultdict(int)\nfor w in ['a', 'b', 'a']:\n    d[w] += 1\nprint(d, d['a'], dict(d))\ng = defaultdict(list)\ng['x'].append(1)\ng['x'].append(2)\nprint(g['x'], len(g), 'y' in g)", "defaultdict(<class 'int'>, {'a': 2, 'b': 1}) 2 {'a': 2, 'b': 1}|[1, 2] 1 False", "collections.defaultdict")
	await _expect_print("from collections import deque\nq = deque([1, 2, 3])\nq.append(4)\nq.appendleft(0)\nprint(q, q.popleft(), q.pop(), q, len(q), q[0], q[-1], 2 in q)\nq.rotate(1)\nprint(q)\nq.rotate(-1)\nq.extendleft([9, 8])\nprint(q, list(q))\nr = deque(maxlen=2)\nfor i in range(4):\n    r.append(i)\nprint(r)", "deque([1, 2, 3]) 0 4 deque([1, 2, 3]) 3 1 3 True|deque([3, 1, 2])|deque([8, 9, 1, 2, 3]) [8, 9, 1, 2, 3]|deque([2, 3], maxlen=2)", "collections.deque")
	await _expect_print("import statistics\nprint(statistics.mean([1, 2, 3]), statistics.mean([1, 2]), statistics.mean([1.5, 2.5]), statistics.median([3, 1, 2]), statistics.median([1, 2, 3, 4]), statistics.mode(['a', 'b', 'b', 'a', 'b']), statistics.median([5, 1]))", "2 1.5 2.0 2 2.5 b 3.0", "statistics")
	await _expect_print("import itertools\nprint(list(itertools.permutations([1, 2, 3])))\nprint(list(itertools.permutations('abc', 2)), list(itertools.combinations([1, 2, 3, 4], 2)))\nprint(list(itertools.product('ab', [0, 1])), list(itertools.product([0, 1], repeat=2)), list(itertools.chain([1], (2, 3))), list(itertools.accumulate([1, 2, 3, 4])))\nit = itertools.combinations('xyz', 2)\nprint(next(it), min(itertools.permutations([3, 1, 2])))", "[(1, 2, 3), (1, 3, 2), (2, 1, 3), (2, 3, 1), (3, 1, 2), (3, 2, 1)]|[('a', 'b'), ('a', 'c'), ('b', 'a'), ('b', 'c'), ('c', 'a'), ('c', 'b')] [(1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 4)]|[('a', 0), ('a', 1), ('b', 0), ('b', 1)] [(0, 0), (0, 1), (1, 0), (1, 1)] [1, 2, 3] [1, 3, 6, 10]|('x', 'y') (1, 2, 3)", "itertools")
	await _expect_print("import string, time\ntime.sleep(0)\nprint(string.ascii_lowercase[:5], string.ascii_uppercase[-3:], string.digits, len(string.ascii_letters), '!' in string.punctuation)", "abcde XYZ 0123456789 52 True", "string and time")
	await _expect_print("time = 3\nstring = 'abc'\nprint(time + 1, string)", "4 abc", "module names are free before import")

	print("== More Python: errors and input() ==")
	await _expect_run_error("def f(a, b=1):\n    pass\nf(1, 2, 3)", "1~2개", "too many values with a default")
	await _expect_run_error("def f(a, b=1):\n    pass\nf(b=2)", "'a' 값이 빠졌어요", "missing value with a default")
	await _expect_run_error("def f(*a):\n    pass\nf(x=1)", "이름의 값이 없어요", "unknown keyword")
	await _expect_run_error("print('%d' % 'a')", "숫자", "%d needs a number")
	await _expect_run_error("print('%s %s' % ('a',))", "서식 칸", "too few % values")
	await _expect_run_error("print('{} {}'.format(1))", "칸이", "format() needs enough values")
	await _expect_run_error("print(f'{\"a\":d}')", "숫자에만", "d on a string")
	await _expect_run_error("x = input()", "입력", "input() without prepared answers")
	await _expect_run_error("it = iter([])\nnext(it)", "꺼낼", "next() past the end")
	await _expect_run_error("assert False", "AssertionError", "failed assert")
	await _expect_run_error("a, b, *c = [1]", "나눠 담을", "too few values for a starred target")
	await _expect_run_error("x = [1, 2, 3]\nx[::2] = [1]", "같아야", "extended slice needs the same size")
	await _expect_run_error("print(isinstance(1, 2))", "자료형", "isinstance needs a type")
	var iw := GridWorld.new()
	iw.load_level(Levels.ALL[0])
	iw.inputs = ["철수", "3"]
	var ih := CaptureHost.new(iw)
	var interp := CodeInterpreter.new()
	var ip := interp.parse("name = input('이름? ')\nn = int(input())\nprint(name * n, end='')\nprint('!')")
	var ir: Dictionary = await interp.run(ip["program"], ih, 1)
	_expect(ir["ok"] and "|".join(ih.out) == "이름? 철수|3|철수철수철수!", "input() takes the prepared answers -> %s %s" % ["|".join(ih.out), ir.get("message", "")])
	_expect(CodeInterpreter.count_code_lines("x = (1,\n     2)\n\"\"\"doc\"\"\"") == 3, "count_code_lines counts physical lines")

	print("== Module levels ==")
	var shortest: Dictionary = {}
	for lvl in Levels.ALL:
		if lvl.get("rule", "") == "shortest":
			shortest = lvl
	var greedy := "def go(tx, ty):\n    x, y = get_pos()\n    face(\"E\" if tx > x else \"W\")\n    repeat abs(tx - x):\n        move()\n    face(\"S\" if ty > y else \"N\")\n    repeat abs(ty - y):\n        move()\nwhile treasure_map():\n    x, y = get_pos()\n    tx, ty = min(treasure_map(), key=lambda p: abs(p[0] - x) + abs(p[1] - y))\n    go(tx, ty)\n    pick()\ngo(*goal_pos())\n"
	var in_order := greedy.substr(0, greedy.find("while")) + "for x, y in treasure_map():\n    go(x, y)\n    pick()\ngo(*goal_pos())\n"
	for naive in [greedy, in_order]:
		for i in Levels.maps(shortest).size():
			var gp := CodeInterpreter.new().parse(naive)
			var gr: Dictionary = await WorldHost.run_on_map(shortest, i, gp["program"])
			var gw: GridWorld = gr["world"]
			_expect(gr["result"]["ok"] and gw.failure().get("kind") == "route", "a naive order loses on the shortest-route map %d -> %s" % [i, gw.failure()])
	# Levels where the computed answer decides what the robot does: shortcuts must fail on every map.
	var go_fn := greedy.substr(0, greedy.find("while"))
	await _shortcut_fails("짝수 우편함", "while not at_goal():\n    move()\n    n = house_here()\n    if n is not None and n % 2 == 0:\n        deliver()\n", "delivery")
	await _shortcut_fails("당번 뽑기", "import random\nk = int(input())\nwhile not at_goal():\n    move()\n    if house_here() is not None:\n        deliver()\n", "delivery")
	await _shortcut_fails("당번 뽑기", "import random\nk = int(input())\nmove()\nmove()\ndeliver()\ndeliver()\n", "이미 배달")
	await _shortcut_fails("빵집 대기줄", "while not is_blocked():\n    move()\n    if house_here() in ['민지', '할머니', '철수', '다솜', '가온', '나래', '해', '달', '별', '구름']:\n        deliver()\n", "delivery")
	await _shortcut_fails("곧은 거리", go_fn + "x, y = get_pos()\nfx, fy = min(flags(), key=lambda f: abs(f[0] - x) + abs(f[1] - y))\ngo(fx, fy)\n", "flag")
	await _shortcut_fails("숫자만 골라 더하기", "while not at_goal():\n    if is_blocked():\n        say(len(mailboxes()))\n    move()\n", "열리지 않아요")
	await _shortcut_fails("사과 무게", "import statistics\nw = mailboxes()\ncodes = [statistics.median(w), statistics.mean(w)]\nwhile not at_goal():\n    if is_blocked():\n        say(codes.pop(0))\n    move()\n", "열리지 않아요", [0])
	var blocked := CodeInterpreter.new().parse("import os")
	_expect(not blocked["ok"] and String(blocked["message"]).contains("파일"), "import os explains why -> %s" % blocked["message"])
	await _expect_run_error("import math\nprint(math.factorial(25))", "20", "factorial range")
	await _expect_run_error("import statistics\nprint(statistics.mean([]))", "값이 없어요", "mean of nothing")
	await _expect_run_error("import random\nrandom.sample([1], 2)", "뽑을 수 없어요", "sample too large")
	await _expect_run_error("from collections import deque\ndeque().popleft()", "popleft", "popleft on empty")
	var reuse := CodeInterpreter.new().parse("import math\nmath = 3")
	_expect(not reuse["ok"] and String(reuse["message"]).contains("이미 있는 이름"), "an imported module name cannot be reused")
