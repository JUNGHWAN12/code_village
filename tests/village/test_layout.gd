extends RefCounted
## Where everything of a level stands (StageLayout.plan), checked on every map of the game.

const AREA := Rect2(672, 206, 905, 560)
## A 5:4 screen leaves more height.
const TALL_AREA := Rect2(672, 206, 905, 940)
## A request of six lines leaves less.
const SHORT_AREA := Rect2(672, 256, 905, 510)
const NUMBERED: Array[int] = [13, 21, 22, 23, 43, 45, 46]
const FOGGY: Array[int] = [9, 31, 39]
## Pixels of the pictures for one cell.
const PICTURE_CELL := 192.0
## Maps where the flag, at rest or put aside, and the villager cannot help overlapping near the goal.
const FLAG_BEFORE: Dictionary = {"16:9": ["7.2"], "5:4": ["7.2"], "long request": ["7.2", "39.1"]}
## Maps without room for a road to the chapter's building.
const NO_ROAD: Dictionary = {"16:9": ["3.1"], "5:4": [], "long request": ["3.1"]}

var _plans: Array[Dictionary] = []  # {"name", "level", "map", "rows", "plan"} on AREA


func run(t: SceneTree) -> void:
	_plans = _all_plans(AREA)
	t._expect(_plans.size() == 125, "layout: 125 maps -> %d" % _plans.size())
	test_cells(t)
	test_point(t)
	test_village(t, _plans, AREA, "16:9")
	test_coast(t)
	test_same_and_different(t)
	test_numbers_and_fog(t)
	test_sizes(t)
	test_note(t)
	test_village(t, _all_plans(TALL_AREA), TALL_AREA, "5:4")
	test_village(t, _all_plans(SHORT_AREA), SHORT_AREA, "long request")
	t.done()


func test_village(t: SceneTree, plans: Array[Dictionary], area: Rect2, screen: String) -> void:
	test_path(t, plans, area, screen)
	test_nothing_covers_the_path(t, plans, screen)
	test_signs_and_numbers_are_free(t, plans, screen)
	test_lived_in(t, plans, screen)
	test_things_do_not_mix(t, plans, screen)
	test_roads_and_pond(t, plans, screen)
	test_near_the_path(t, plans, screen)


func _index(number: int) -> int:
	return Levels.order()[number - 1]


func _plan(number: int, map: int, area: Rect2 = AREA) -> Dictionary:
	var i := _index(number)
	var rows: Array = Levels.for_map(Levels.ALL[i], map)["map"]
	return StageLayout.plan(rows, Levels.chapter_of(i), i, map, area)


func _all_plans(area: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for number in range(1, Levels.ALL.size() + 1):
		var level := _index(number)
		for map in Levels.maps(Levels.ALL[level]).size():
			out.append({"name": "%d.%d" % [number, map + 1], "level": level, "map": map,
					"rows": Levels.maps(Levels.ALL[level])[map], "plan": _plan(number, map, area)})
	return out


## The top face of a path cell on screen, worked out from the cell's middle.
func _top_face(plan: Dictionary, cell: Vector2i) -> Rect2:
	var size := Vector2(plan["cell"], plan["cell"] * StageLayout.TILT)
	return Rect2(StageLayout.point(plan, Vector2(cell)) - size / 2.0, size)


func _picture(plan: Dictionary, name: String, at: Vector2, size: float) -> Rect2:
	var info := StageLayout.size_of(name)
	var scale: float = plan["cell"] * size / PICTURE_CELL
	var box: Rect2 = info["box"]
	return Rect2(StageLayout.point(plan, at, 0.0) + (box.position - info["foot"]) * scale, box.size * scale)


func _villager(e: Dictionary) -> Rect2:
	return _picture(e["plan"], StageLayout.villager_name(e["level"]), e["plan"]["villager"], 1.0)


func test_cells(t: SceneTree) -> void:
	for want in [[3, 0, 104.0], [6, 0, 91.4], [24, 0, 83.0], [24, 2, 101.7]]:
		var cell: float = _plan(want[0], want[1])["cell"]
		t._expect(absf(cell - want[2]) < 0.1, "layout: level %d map %d has cells of %.1f -> %.1f" % [want[0], want[1] + 1, want[2], cell])
	var following: Array = []
	var smallest := INF
	for e in _plans:
		if e["plan"]["follow"]:
			following.append(e["name"])
			t._expect(e["plan"]["cell"] == 64.0, "layout: %s follows the robot with cells of 64" % e["name"])
		else:
			smallest = minf(smallest, e["plan"]["cell"])
	t._expect(following == ["41.2", "41.3"], "layout: only two maps follow the robot %s" % [following])
	t._expect(absf(smallest - 56.9) < 0.1, "layout: the smallest cell is 56.9 -> %.2f" % smallest)
	t._expect(_plan(3, 0)["box"] == Rect2i(1, 1, 5, 4), "layout: the box holds every cell that is not blocked")


func test_point(t: SceneTree) -> void:
	var plan := _plan(3, 0)
	var ground := StageLayout.point(plan, Vector2(2, 1), 0.0)
	t._expect(ground.is_equal_approx(plan["origin"] + Vector2(208.0, 104.0 * 0.766044)), "layout: point() steps one cell right and down")
	t._expect(is_equal_approx(ground.y - StageLayout.point(plan, Vector2(2, 1)).y, 104.0 * 0.642788 * 0.145),
			"layout: the top of the boards is a little higher")


func test_path(t: SceneTree, plans: Array[Dictionary], area: Rect2, screen: String) -> void:
	var outside: Array = []
	var wrong: Array = []
	for e in plans:
		var plan: Dictionary = e["plan"]
		var want := 0
		for row: String in e["rows"]:
			for letter in row:
				want += int(letter not in "#I")
		if plan["path"].size() != want:
			wrong.append(e["name"])
		for cell: Vector2i in plan["path"]:
			var face := _top_face(plan, cell)
			var room := area
			if plan["follow"]:
				room.size.x = maxf(room.size.x, (plan["box"].size.x + 0.9) * plan["cell"])
			if not room.encloses(face):
				outside.append("%s %s" % [e["name"], cell])
	t._expect(wrong.is_empty(), "layout %s: path has every cell with a board %s" % [screen, wrong])
	t._expect(outside.is_empty(), "layout %s: the path is on the screen %s" % [screen, outside.slice(0, 5)])


func test_nothing_covers_the_path(t: SceneTree, plans: Array[Dictionary], screen: String) -> void:
	var covered: Array = []
	var seen := 0
	for e in plans:
		var plan: Dictionary = e["plan"]
		var pictures: Array = [["villager", _villager(e)]]
		for prop: Dictionary in plan["props"]:
			pictures.append([prop["sprite"], _picture(plan, prop["sprite"], prop["at"], prop["size"])])
		for cell: Vector2i in plan["path"]:
			var face := _top_face(plan, cell)
			for picture: Array in pictures:
				seen += 1
				if face.intersects(picture[1]):
					covered.append("%s %s over %s" % [e["name"], picture[0], cell])
	t._expect(covered.is_empty() and seen > 10000, "layout %s: no picture covers the path (%d pairs) %s" % [screen, seen, covered.slice(0, 5)])


## The signpost stands on a cell without a board; the numbers are written above and left of the path.
func test_signs_and_numbers_are_free(t: SceneTree, plans: Array[Dictionary], screen: String) -> void:
	var covered: Array = []
	var signs := 0
	for e in plans:
		var plan: Dictionary = e["plan"]
		var free: Array[Rect2] = []
		for y in e["rows"].size():
			var x: int = e["rows"][y].find("I")
			if x >= 0:
				signs += 1
				free.append(_top_face(plan, Vector2i(x, y)))
		if plan["numbers"]:
			var box: Rect2i = plan["box"]
			var board := _top_face(plan, box.position)
			board.size *= Vector2(box.size)
			free.append(Rect2(board.position - Vector2(0, StageLayout.NUMBERS_ROOM), Vector2(board.size.x, StageLayout.NUMBERS_ROOM)))
			free.append(Rect2(board.position - Vector2(StageLayout.NUMBERS_ROOM, 0), Vector2(StageLayout.NUMBERS_ROOM, board.size.y)))
		var pictures: Array[Rect2] = [_villager(e)]
		for prop: Dictionary in plan["props"]:
			pictures.append(_picture(plan, prop["sprite"], prop["at"], prop["size"]))
		for place in free:
			if pictures.any(place.intersects):
				covered.append(e["name"])
	t._expect(covered.is_empty() and signs == 6, "layout %s: signposts and numbers are free %s" % [screen, covered])


func test_lived_in(t: SceneTree, plans: Array[Dictionary], screen: String) -> void:
	var poor: Array = []
	var outside: Array = []
	var order: Array = []
	for e in plans:
		var plan: Dictionary = e["plan"]
		var props: Array = plan["props"]
		var building := "ch%02d" % (Levels.chapter_of(e["level"]) + 1)
		var buildings := props.filter(func(p: Dictionary) -> bool: return p["sprite"].begins_with("ch"))
		var green := props.filter(func(p: Dictionary) -> bool: return p["sprite"].begins_with("house_") or p["sprite"].begins_with("tree_"))
		if buildings.size() != 1 or buildings[0]["sprite"] != building or green.size() < 3:
			poor.append("%s: %d buildings, %d houses and trees" % [e["name"], buildings.size(), green.size()])
		var lawn: PackedVector2Array = plan["coast"]
		if not Geometry2D.is_point_in_polygon(StageLayout.point(plan, plan["villager"], 0.0), lawn):
			outside.append(e["name"] + " villager")
		for i in props.size():
			var prop: Dictionary = props[i]
			if prop["size"] < 0.599 or prop["size"] > 1.0:
				poor.append("%s: %s size %.2f" % [e["name"], prop["sprite"], prop["size"]])
			if not Geometry2D.is_point_in_polygon(StageLayout.point(plan, prop["at"], 0.0), lawn):
				outside.append("%s %s" % [e["name"], prop["sprite"]])
			if i > 0 and prop["at"].y < props[i - 1]["at"].y:
				order.append(e["name"])
	t._expect(poor.is_empty(), "layout %s: the chapter's building and three or more houses or trees %s" % [screen, poor.slice(0, 5)])
	t._expect(outside.is_empty(), "layout %s: everything stands on the lawn %s" % [screen, outside.slice(0, 5)])
	t._expect(order.is_empty(), "layout %s: props go from back to front %s" % [screen, order.slice(0, 5)])


## The villager and the chapter's building stay in full view: nothing in front covers them.
func test_things_do_not_mix(t: SceneTree, plans: Array[Dictionary], screen: String) -> void:
	var hidden: Array = []
	for e in plans:
		var plan: Dictionary = e["plan"]
		var villager := _villager(e)
		var building := Rect2()
		var building_y := 0.0
		for prop: Dictionary in plan["props"]:
			if prop["sprite"].begins_with("ch"):
				building = _picture(plan, prop["sprite"], prop["at"], prop["size"])
				building_y = prop["at"].y
		if building.intersects(villager):
			hidden.append("%s: the villager and the building" % e["name"])
		for prop: Dictionary in plan["props"]:
			var picture := _picture(plan, prop["sprite"], prop["at"], prop["size"])
			if prop["at"].y >= plan["villager"].y and picture.intersects(villager):
				hidden.append("%s: %s over the villager" % [e["name"], prop["sprite"]])
			if prop["at"].y > building_y and picture.intersects(building):
				hidden.append("%s: %s over the building" % [e["name"], prop["sprite"]])
	t._expect(hidden.is_empty(), "layout %s: the villager and the building are in full view %s" % [screen, hidden.slice(0, 5)])


func test_roads_and_pond(t: SceneTree, plans: Array[Dictionary], screen: String) -> void:
	var wrong: Array = []
	var roads := 0
	var ponds := 0
	for e in plans:
		var plan: Dictionary = e["plan"]
		for road: PackedVector2Array in plan["roads"]:
			roads += 1
			if road.size() < 4:
				wrong.append("%s: a road of %d points" % [e["name"], road.size()])
			for cell: Vector2i in plan["path"]:
				# The end of a road slips under the edge of the boards.
				if _top_face(plan, cell).grow(-0.12 * plan["cell"]).has_point(road[road.size() - 1]):
					wrong.append("%s: a road runs over %s" % [e["name"], cell])
		var pond: Rect2 = plan["pond"]
		if not pond.has_area():
			continue
		ponds += 1
		if plan["path"].any(func(cell: Vector2i) -> bool: return _top_face(plan, cell).intersects(pond)):
			wrong.append("%s: the pond is under the path" % e["name"])
		for prop: Dictionary in plan["props"]:
			if prop["sprite"] != "duck" and _picture(plan, prop["sprite"], prop["at"], prop["size"]).intersects(pond):
				wrong.append("%s: %s in the pond" % [e["name"], prop["sprite"]])
	t._expect(wrong.is_empty(), "layout %s: roads end at the path, ponds are free %s" % [screen, wrong.slice(0, 5)])
	t._expect(roads >= 125 and ponds >= 60, "layout %s: most villages have roads and a pond -> %d, %d" % [screen, roads, ponds])


## The villager is close by, and the chapter's building has a road from its door to the path.
func test_near_the_path(t: SceneTree, plans: Array[Dictionary], screen: String) -> void:
	var far: Array = []
	var no_road: Array = []
	var doors := 0
	for e in plans:
		var plan: Dictionary = e["plan"]
		if not plan["path"].any(func(cell: Vector2i) -> bool: return Vector2(cell).distance_to(plan["villager"]) <= 2.5):
			far.append(e["name"])
		for prop: Dictionary in plan["props"]:
			if not (prop["sprite"].begins_with("ch") and StageLayout.DOORS.has(prop["sprite"])):
				continue
			doors += 1
			var door: Vector2 = StageLayout.point(plan, prop["at"], 0.0) + StageLayout.DOORS[prop["sprite"]] * plan["cell"] * prop["size"]
			var arrives := func(road: PackedVector2Array) -> bool:
				return road[0].distance_to(door) < 1.0 and plan["path"].any(func(cell: Vector2i) -> bool:
						return _top_face(plan, cell).grow(0.05 * plan["cell"]).has_point(road[road.size() - 1]))
			if not plan["roads"].any(arrives):
				no_road.append(e["name"])
	var before: Array = []
	var hidden: Array = []
	for e in plans:
		var plan: Dictionary = e["plan"]
		var villager := _villager(e)
		var cells: Array = plan["path"].filter(func(cell: Vector2i) -> bool: return e["rows"][cell.y][cell.x] == "G")
		for cell: Vector2i in cells:
			for way: Vector2 in [Vector2.ZERO, StageLayout.FLAG_ASIDE]:
				var flag := _picture(plan, "flag", Vector2(cell) + way, 1.0)
				flag.position.y -= StageLayout.TILE_TOP * StageLayout.LIFT * plan["cell"]
				for prop: Dictionary in plan["props"]:
					var in_front: bool = prop["at"].y > StageLayout.flag_line(Vector2(cell) + way)
					if in_front and flag.intersects(_picture(plan, prop["sprite"], prop["at"], prop["size"])):
						hidden.append("%s %s" % [e["name"], prop["sprite"]])
				if flag.intersects(villager) and e["name"] not in before:
					before.append(e["name"])
	t._expect(hidden.is_empty(), "layout %s: nothing stands before a flag, also put aside %s" % [screen, hidden])
	t._expect(before == FLAG_BEFORE[screen], "layout %s: the flag, also put aside, and the villager are clear of each other but for %s -> %s" % [screen, FLAG_BEFORE[screen], before])
	t._expect(far.is_empty(), "layout %s: the villager is 2.5 cells from the path or less %s" % [screen, far])
	t._expect(doors >= 9 and no_road == NO_ROAD[screen], "layout %s: a road from the door of the building to the path, but for %s -> %s" % [screen, NO_ROAD[screen], no_road])


## Beside the flag of level 1 there is room for a few words, and the baskets stand free.
func test_note(t: SceneTree) -> void:
	for area: Rect2 in [AREA, TALL_AREA, SHORT_AREA]:
		var noted: Array = []
		for e in (_plans if area == AREA else _all_plans(area)):
			if e["plan"]["note"].has_area():
				noted.append(e["name"])
		t._expect(noted == ["1.1"], "layout: room for the note on level 1 only %s" % [noted])
		for number: int in StageLayout.BASKETS:
			var plan := _plan(number, 0, area)
			var goal := Vector2(5, 1)
			var free: Array[Rect2] = [_picture(plan, "basket", goal + StageLayout.BASKET, 1.0)]
			if number == StageLayout.NOTED:
				free.append(plan["note"])
				t._expect(area.encloses(plan["note"]) and not plan["path"].any(func(cell: Vector2i) -> bool: return _top_face(plan, cell).intersects(plan["note"])),
						"layout: the note is on the lawn, off the path -> %s" % plan["note"])
			var things: Array[Rect2] = [_villager({"plan": plan, "level": _index(number)})]
			for prop: Dictionary in plan["props"]:
				things.append(_picture(plan, prop["sprite"], prop["at"], prop["size"]))
			t._expect(not free.any(func(place: Rect2) -> bool: return things.any(place.intersects)),
					"layout: nothing stands beside the goal of level %d" % number)
	var tiny := StageLayout.plan(Levels.ALL[0]["map"], 0, 0, 0, Rect2(672, 206, 200, 200))
	t._expect(not tiny["note"].has_area(), "layout: no note where there is no room")


func test_coast(t: SceneTree) -> void:
	var wrong: Array = []
	for e in _plans:
		var coast: PackedVector2Array = e["plan"]["coast"]
		var lawn := AREA
		if e["plan"]["follow"]:
			lawn.size.x = maxf(lawn.size.x, (e["plan"]["box"].size.x + 0.9) * e["plan"]["cell"])
		for i in coast.size():
			var step := coast[i].distance_to(coast[(i + 1) % coast.size()])
			if step > 130.0 or not lawn.grow(10.1).has_point(coast[i]) or lawn.grow(-60.0).has_point(coast[i]):
				wrong.append("%s %s" % [e["name"], coast[i]])
	t._expect(wrong.is_empty(), "layout: the coast follows the area %s" % [wrong.slice(0, 5)])


func test_same_and_different(t: SceneTree) -> void:
	var changed: Array = []
	for e in _plans:
		var again := StageLayout.plan(e["rows"], Levels.chapter_of(e["level"]), e["level"], e["map"], AREA)
		if again != e["plan"]:
			changed.append(e["name"])
	t._expect(changed.is_empty(), "layout: the same map always looks the same %s" % [changed])
	t._expect(_plan(6, 0)["props"] != _plan(24, 0)["props"], "layout: levels 6 and 24 look different")
	var plan := _plan(25, 0)
	t._expect(plan["props"] != _plan(25, 1)["props"], "layout: two maps with the same path look different")


func test_numbers_and_fog(t: SceneTree) -> void:
	var numbered: Array[int] = []
	var foggy: Array[int] = []
	var stray: Array = []
	for e in _plans:
		var number := Levels.number(e["level"])
		if e["plan"]["numbers"] and number not in numbered:
			numbered.append(number)
		if not e["plan"]["fog"].is_empty() and number not in foggy:
			foggy.append(number)
		for cell: Vector2i in e["plan"]["fog"]:
			if cell not in e["plan"]["path"]:
				stray.append(e["name"])
	t._expect(numbered == NUMBERED, "layout: numbers beside the path %s" % [numbered])
	t._expect(foggy == FOGGY, "layout: fog %s" % [foggy])
	t._expect(stray.is_empty(), "layout: fog lies on the path %s" % [stray])
	var goal: Array[Vector2i] = [Vector2i(3, 1)]
	t._expect(_plan(9, 0)["fog"] == goal, "layout: level 9 hides the goal")


func test_sizes(t: SceneTree) -> void:
	t._expect(StageLayout.size_of("ch10") == {"foot": Sprites.info("ch10")["foot"], "box": Sprites.info("ch10")["box"]},
			"layout: a picture that is there gives its own size")
	var unknown: Array = []
	for i in Levels.CHAPTERS.size():
		if StageLayout.size_of("ch%02d" % (i + 1)).is_empty():
			unknown.append(i + 1)
	for level in Levels.ALL.size():
		if StageLayout.size_of(StageLayout.villager_name(level)).is_empty():
			unknown.append(StageLayout.villager_name(level))
	t._expect(unknown.is_empty(), "layout: every building and villager has a size %s" % [unknown])
	var made := StageLayout.PLANNED.keys().filter(func(name: String) -> bool: return not Sprites.info(name).is_empty())
	t._expect(made.is_empty(), "layout: only pictures that are not there are planned %s" % [made])
	t._expect(StageLayout.size_of("no_such_picture") == {}, "layout: no picture, no size")
	t._expect(StageLayout.villager_name(_index(24)) == "olga", "layout: level 24 is Olga's")
