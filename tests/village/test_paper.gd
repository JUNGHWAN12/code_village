extends RefCounted
## The paper look: colors, fonts, the pencil outline and the text rules every screen uses.

const WIDTH := 540.0
const SIZE := 18
const FONTS: PackedStringArray = ["NanumSquareRoundB.ttf", "NanumSquareRoundEB.ttf", "Pretendard-Medium.otf",
		"Pretendard-Bold.otf", "Pretendard-ExtraBold.otf", "D2Coding-Regular.ttf", "D2Coding-Bold.ttf"]
const LICENSES: PackedStringArray = ["NanumSquareRound-LICENSE.txt", "Pretendard-LICENSE.txt", "D2Coding-LICENSE.txt"]
const ROLES: PackedStringArray = ["title", "body", "bold", "face", "code", "code_bold"]
## Buttons and labels set in the title font.
const PHRASES: PackedStringArray = ["실행", "계속", "한 단계", "빨리", "끝까지", "처음으로", "지도", "힌트 1/3", "소리",
		"명령 책", "접기", "펼치기", "명령", "확인", "흐름", "값", "실행 기록", "부탁 보기", "다시 볼까요", "느림", "빠름", "아직", "지금 8줄",
		"지금 20번", "확인할 길 1 / 3", "주운 물건 3 / 6", "로봇이 기억하는 값", "외 2개", "레벨 클리어!", "모든 레벨 완료!",
		"다시 하기", "▶ 다음 레벨", "마을 보기", "이어 하기", "시작하기", "닫기", "로봇 꾸미기", "진행 내보내기", "설정", "전체 화면",
		"새 이름", "네, 이어서 할래요", "아니요", "이름 고치기", "목록에서 빼기", "모든 레벨 열기", "만든 사람과 글꼴"]
## Symbols of the screen texts that no role may lose.
const SYMBOLS := "★☆▶→✕…×·"


func run(t: SceneTree) -> void:
	test_files(t)
	test_rich(t)
	test_code_in_plain_text(t)
	test_line_counts(t)
	await test_label_lines(t)
	await test_code_stays_together(t)
	test_contrast(t)
	test_title_letters(t)
	test_no_blank_letters(t)
	test_card_rows(t)
	test_theme(t)
	await test_sketch(t)
	t.done()


func _numbers(from: Dictionary) -> Array:
	var out: Array = from.keys()
	out.sort()
	return out


func test_files(t: SceneTree) -> void:
	for file in FONTS:
		t._expect(ResourceLoader.exists("res://fonts/" + file), "fonts: %s" % file)
	for file in LICENSES:
		var text := FileAccess.get_file_as_string("res://fonts/" + file).replace("\n", " ")
		t._expect(text.contains("SIL OPEN FONT LICENSE") and text.contains("bundled, redistributed and/or sold"), "fonts: %s" % file)


func test_rich(t: SceneTree) -> void:
	var code := Paper.rich("a [code]s[0][/code] b")
	t._expect(code == "a [code]s[lb]0][/code] b", "rich: a bracket in code -> %s" % code)
	var marked := Paper.rich("[color=#e6b8e0]딕셔너리[/color]")
	t._expect(marked == "[bgcolor=#FBDF86]딕셔너리[/bgcolor]", "rich: one marker for every color -> %s" % marked)
	var both := Paper.rich("[color=#9fd4ff][code]d[k][/code][/color]")
	t._expect(both == "[bgcolor=#FBDF86][code]d[lb]k][/code][/bgcolor]", "rich: marked code -> %s" % both)
	t._expect(Paper.rich("[code]n[/code] s[i] [b]x[/b]") == "[code]n[/code] s[lb]i] [lb]b]x[lb]/b]", "rich: brackets that are not our tags stay letters")
	t._expect(Paper.rich("[code]a[0]") == "[lb]code]a[lb]0]", "rich: code that never ends stays letters")
	# What the player sees is the text without the tags.
	var label := Paper.label(SIZE)
	var tags := RegEx.create_from_string("\\[/?code\\]|\\[color=[^\\]]*\\]|\\[/color\\]")
	var wrong: Array = []
	for i in Levels.ALL.size():
		for text in _texts(i):
			label.text = Paper.rich(text)
			if Paper.plain(label.get_parsed_text()) != tags.sub(text, "", true):
				wrong.append(Levels.number(i))
	label.free()
	t._expect(wrong.is_empty(), "rich: no letter of a request or hint gets lost %s" % [wrong])


## The runs that get the code font, tags of the marker taken out.
func _runs(text: String) -> Array:
	return RegEx.create_from_string("\\[code\\](.*?)\\[/code\\]").search_all(Paper.rich(text)).map(
			func(m: RegExMatch) -> String: return Paper.plain(m.get_string(1).replace("[lb]", "[")))


func test_code_in_plain_text(t: SceneTree) -> void:
	var cases := {
		"목표에서 report(count) 로 보고하세요.": ["report(count)"],
		"목표에서 report(count)로 보고하세요.": ["report(count)"],
		"예: {'apple': 2, 'corn': 1}": ["{'apple': 2, 'corn': 1}"],
		"이에요. count[item] = count.get(item, 0) + 1 로 세요.": ["count[item] = count.get(item, 0) + 1"],
		"사과 3개를 주워 n 에 넣고 repeat 로 16번, 1.5 배 (왼쪽으로 돌기).": [],
		"빵을 배달(deliver)하세요. (F 앞으로) 'n칸 걷기'": [],
		"튜플 (x, y) 로, 글자 \"apple\" 이에요.": ["(x, y)", "\"apple\""],
		"예: [\"F\", \"R\"] (F 앞으로, R 오른쪽).": ["[\"F\", \"R\"]"],
		"if on_apple(): 아래, .lower() 는 소문자": ["if on_apple()", ".lower()"],
		"dx = goal_x() - get_x(). dx 가 음수면": ["dx = goal_x() - get_x()"],
		"True. total = sum(a) 을": ["total = sum(a)"],
		# A bracket or quote that opens inside code goes on to its partner, Korean and all.
		"예: say(\"사과 3개 왔어요!\"). f\"{이름}님\"": ["say(\"사과 3개 왔어요!\")", "f\"{이름}님\""],
		"목표에서 say(f\"{customer()}님, 사과 {n}개 왔어요!\") 하세요.": ["say(f\"{customer()}님, 사과 {n}개 왔어요!\")"],
		"sorted(목록, key=lambda p: 거리) 로 줄을": ["sorted(목록, key=lambda p: 거리)"],
		"count[\"사과\"] 는 (가로 칸) 이고 say(끝 이 없어요": ["count[\"사과\"]"],
		"n = input(\"몇 개 (사과)? :) \") 로 물어요": ["n = input(\"몇 개 (사과)? :) \")"],
		"[code]pick()[/code] 하고 move() 해요.": ["pick()"],
	}
	for text in cases:
		t._expect(_runs(text) == cases[text], "code: %s -> %s" % [text, _runs(text)])
	var marked := Paper.rich("위치로 가는 [color=#9fd4ff]go(tx, ty)[/color] 함수")
	t._expect(Paper.plain(marked) == "위치로 가는 [bgcolor=#FBDF86][code]go(tx, ty)[/code][/bgcolor] 함수", "code: inside a color tag -> %s" % marked)
	# 20 code letters of 17 px are 170 wide; in the body font the same letters are not.
	t._expect(Paper.line_count("report(countcountco)", 170, SIZE) == 1 and Paper.line_count("가 report(countcountc)", 170, SIZE) == 2,
			"code: line_count() measures the code font")


func _texts(index: int) -> Array:
	var out: Array = [Levels.ALL[index]["goal"], Levels.ALL[index]["hint"]]
	out.append_array(Dialogue.LEVELS[index]["hints"])
	return out


func _code_width(text: String) -> float:
	return Paper.font("code").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE - 1).x


func test_line_counts(t: SceneTree) -> void:
	t._expect(Paper.line_count("한 줄", WIDTH, SIZE) == 1 and Paper.line_count("한 줄\n두 줄", WIDTH, SIZE) == 2, "lines: line breaks count")
	# Lines break between words, never inside one.
	var width := Paper.font("body").get_string_size("가나다라마 바사", HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	t._expect(Paper.line_count("가나다라마 바사아자차", width, SIZE) == 2 and Paper.line_count("가나다 라마바사아 자차카타파", width, SIZE) == 3,
			"lines: words stay whole")
	var long := {}
	var over := {}
	var long_hints := {}
	for i in Levels.ALL.size():
		var level: Dictionary = Levels.ALL[i]
		var text: String = level["goal"]
		var banned := CommandCards.banned_text(level, _code_width, WIDTH)
		if banned != "":
			text += "\n" + banned
		var lines := Paper.line_count(text, WIDTH, SIZE)
		if lines >= 5:
			long[Levels.number(i)] = lines
		if lines > 6:
			over[Levels.number(i)] = lines
		for hint in _texts(i).slice(1):
			if Paper.line_count(hint, WIDTH, SIZE) > 4:
				long_hints[Levels.number(i)] = true
	t._expect(over.is_empty(), "lines: a request with its banned line fits in 6 %s" % [over])
	t._expect(_numbers(long) == [43], "lines: requests of 5 lines or more %s" % [long])
	t._expect(long_hints.is_empty(), "lines: a hint fits in 4 %s" % [_numbers(long_hints)])


## The block on the screen breaks its lines where line_count() says.
func test_label_lines(t: SceneTree) -> void:
	await t.process_frame
	var label := Paper.label(SIZE)
	t.root.add_child(label)
	label.size.x = WIDTH
	var wrong: Array = []
	for i in Levels.ALL.size():
		for text in _texts(i):
			label.text = Paper.rich(text)
			if label.get_line_count() != Paper.line_count(text, WIDTH, SIZE):
				wrong.append(Levels.number(i))
	label.free()
	t._expect(wrong.is_empty(), "lines: the text block has as many %s" % [wrong])


## Code that fits on one line is not cut in two.
func test_code_stays_together(t: SceneTree) -> void:
	var code := RegEx.create_from_string("\\[code\\](.*?)\\[/code\\]")
	var label := Paper.label(SIZE)
	t.root.add_child(label)
	label.size.x = WIDTH
	await t.process_frame
	var cut: Array = []
	var long: Array = []
	for i in Levels.ALL.size():
		for text: String in _texts(i) + Dialogue.LEVELS[i]["intro"]:
			label.text = Paper.rich(text)
			var parsed := label.get_parsed_text()
			var at := 0
			for found in code.search_all(label.text):
				var run := found.get_string(1).replace("[lb]", "[")
				at = parsed.find(run, at)
				if _code_width(Paper.plain(run)) > WIDTH:
					long.append(Levels.number(i))
					if run != Paper.plain(run):
						cut.append(run)
				elif label.get_character_line(at) != label.get_character_line(at + run.length() - 1):
					cut.append("%d %s" % [Levels.number(i), run])
				at += run.length()
	label.free()
	t._expect(cut.is_empty(), "code: stays on one line if it fits %s" % [cut])
	t._expect(long.size() < 6, "code: too long for one line in %s" % [long])
	t._expect(Paper.rich("a [code]b c[/code]", 10.0) == "a [code]b c[/code]", "code: breaks at its spaces where the line is too short")


func test_contrast(t: SceneTree) -> void:
	t._expect(is_equal_approx(Paper.contrast(Color.BLACK, Color.WHITE), 21.0) and is_equal_approx(Paper.contrast(Color.WHITE, Color.BLACK), 21.0),
			"contrast: black and white are 21 to 1, either way around")
	t._expect(absf(Paper.contrast(Color("#767676"), Color.WHITE) - 4.54) < 0.01, "contrast: a known gray")
	var pairs := {"ink": [Paper.INK, Paper.PAPER], "soft": [Paper.SOFT, Paper.PAPER], "teal": [Paper.TEAL, Paper.PAPER],
			"value": [Paper.VALUE, Paper.PAPER], "code": [Paper.CODE_TEXT, Paper.CODE_BG], "line number": [Paper.LINE_NO, Paper.CODE_BG],
			"marked": [Paper.INK, Paper.MARKER], "chapter tag": [Paper.PAPER, Paper.CHAPTER_TAG]}
	for kind in CommandCards.KINDS:
		pairs["code " + kind] = [Paper.CODE_KIND[kind], Paper.CODE_BG]
		pairs["card " + kind] = [Paper.INK, Paper.CARD_KIND[kind]]
		pairs["disabled on card " + kind] = [Paper.theme().get_color("font_disabled_color", "Button"), Paper.CARD_KIND[kind]]
	pairs["disabled"] = [Paper.theme().get_color("font_disabled_color", "Button"), Paper.PAPER]
	for pair in pairs:
		var ratio := Paper.contrast(pairs[pair][0], pairs[pair][1])
		t._expect(ratio >= 4.5 and pairs[pair][0].a == 1.0, "contrast: %s %.1f" % [pair, ratio])


## Whether the first file of `font` itself has the letter, fallbacks not counted.
func _has(font: Font, letter: String) -> bool:
	return TextServerManager.get_primary_interface().font_has_char(font.get_rids()[0], letter.unicode_at(0))


func test_title_letters(t: SceneTree) -> void:
	var texts: PackedStringArray = PHRASES.duplicate()
	for chapter in Levels.CHAPTERS:
		texts.append(chapter["title"])
	for i in Levels.ALL.size():
		texts.append("%d. %s" % [Levels.number(i), Levels.title(i)])
		for goal in Levels.star_goals(Levels.ALL[i]):
			texts.append(Levels.star_text(goal))
	for who in Dialogue.CAST.values():
		texts.append(who["name"])
	var title := Paper.font("title")
	var missing := {}
	for text in texts:
		for letter in text:
			if not title.has_char(letter.unicode_at(0)) or not _has(title, letter):
				missing[letter] = text
	t._expect(missing.is_empty(), "title: the font draws every fixed phrase by itself %s" % [missing])


## The font file claims all 11,172 syllables but draws 2,479 and leaves the others blank.
func test_no_blank_letters(t: SceneTree) -> void:
	var title := Paper.font("title")
	var own := 0
	var nowhere := 0
	for c in range(0xAC00, 0xD7A4):
		own += int(_has(title, String.chr(c)))
		nowhere += int(not title.has_char(c))
	t._expect(own == 2479 and nowhere == 0, "title: %d syllables of its own, %d nowhere" % [own, nowhere])
	# Fonts whose glyph offsets are written another way come back as they are.
	var short := FontFile.new()
	var data := (load("res://fonts/NanumSquareRoundEB.ttf") as FontFile).data
	for i in Paper._u16(data, 4):
		if data.slice(12 + 16 * i, 16 + 16 * i).get_string_from_ascii() == "head":
			data[Paper._u32(data, 20 + 16 * i) + 51] = 0
	short.data = data
	t._expect(Paper._without_blanks(short) == short, "title: short glyph offsets are left alone")
	var outlines: FontFile = load("res://fonts/Pretendard-Medium.otf")
	t._expect(Paper._without_blanks(outlines) == outlines, "title: a font without glyph offsets is left alone")
	var server := TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string("각갂", title, 24)
	var fonts: Array = server.shaped_text_get_glyphs(line.get_rid()).map(func(g: Dictionary) -> RID: return g["font_rid"])
	t._expect(fonts == title.get_rids().slice(0, 2),
			"title: a blank syllable comes from the next font")
	var used := {}
	for i in Levels.ALL.size():
		var texts: Array = _texts(i) + Dialogue.LEVELS[i]["intro"] + [Dialogue.LEVELS[i]["success"]]
		for card in CommandCards.for_level(Levels.ALL[i]):
			texts.append_array([card["label"], card["snippet"], card["tip"]])
		for letter in "".join(texts):
			used[letter] = true
	for role in ["body", "code"]:
		var lost: Array = used.keys().filter(func(c: String) -> bool: return c != "\n" and not Paper.font(role).has_char(c.unicode_at(0)))
		t._expect(lost.is_empty(), "%s: every letter of the texts %s" % [role, lost])
	for role in ROLES:
		var lost := ""
		for letter in SYMBOLS:
			if not Paper.font(role).has_char(letter.unicode_at(0)):
				lost += letter
		t._expect(lost == "", "%s: symbols %s" % [role, lost])


func test_card_rows(t: SceneTree) -> void:
	var code := Paper.font("code")
	var measure := func(text: String) -> float: return code.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	t._expect(measure.call("is_blocked()") == 96.0 and measure.call("d[키]") == 40.0, "cards: a letter is 8 wide, Hangul 16")
	var folded: Array = []
	for i in Levels.ALL.size():
		if CommandCards.rows(CommandCards.for_level(Levels.ALL[i]), measure).size() > 4:
			folded.append(Levels.number(i))
	folded.sort()
	t._expect(folded == [20, 23, 39, 41, 42, 43, 45, 46], "cards: levels that start folded %s" % [folded])


func test_theme(t: SceneTree) -> void:
	var theme := Paper.theme()
	t._expect(theme == Paper.theme() and Paper.font("title") == Paper.font("title"), "theme: made once")
	t._expect(theme.default_font == Paper.font("body") and theme.default_font_size == 18, "theme: reading text")
	t._expect(theme.get_font("font", "Button") == Paper.font("title") and theme.get_color("font_color", "Button") == Paper.INK, "theme: buttons")
	t._expect(theme.get_font("mono_font", "RichTextLabel") == Paper.font("code") and theme.get_font("font", "CodeEdit") == Paper.font("code"), "theme: code")
	for type in ["CodeEdit", "TextEdit", "LineEdit"]:
		var color := "font_uneditable_color" if type == "LineEdit" else "font_readonly_color"
		var box := theme.get_stylebox("read_only", type) as StyleBoxFlat
		t._expect(box != null and box.bg_color == Paper.CODE_BG and theme.get_color(color, type) == Paper.CODE_TEXT,
				"theme: a read-only %s looks the same" % type)
	t._expect(ProjectSettings.get_setting("internationalization/locale/include_text_server_data") == true,
			"theme: the exported game can break lines between words")
	var small: Array = []
	var label := Paper.label(16)
	for item in ["normal_font_size", "bold_font_size", "mono_font_size"]:
		if label.get_theme_font_size(item) < 16:
			small.append("label/" + item)
	label.free()
	for type in theme.get_font_size_type_list():
		for item in theme.get_font_size_list(type):
			if theme.get_font_size(item, type) < 16:
				small.append(type + "/" + item)
	t._expect(small.is_empty(), "theme: no letters under 16 px %s" % [small])


## Draws nothing in a headless run, but the calls must be valid for every size.
func test_sketch(t: SceneTree) -> void:
	var canvas := Control.new()
	var drawn := [0]
	canvas.draw.connect(func() -> void:
		for box in [Vector2(142, 60), Vector2(44, 42), Vector2(20, 33), Vector2(8, 8), Vector2(1, 1), Vector2.ZERO]:
			Paper.sketch(canvas, Rect2(Vector2(5, 5), box), Paper.CARD_KIND["value"], false, 3)
			Paper.sketch(canvas, Rect2(Vector2(5, 5), box), Color.TRANSPARENT, true, 3)
			Paper.sketch(canvas, Rect2(Vector2(5, 5), box), Color.TRANSPARENT, false, 3, true)
			drawn[0] += 1)
	t.root.add_child(canvas)
	await t.process_frame
	await t.process_frame
	t._expect(drawn[0] >= 6, "sketch: draws at every size")
	canvas.free()
