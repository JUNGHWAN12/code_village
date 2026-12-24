extends RefCounted
## The pictures made by art/make.py and the index that says where their feet are.

const FOLDER: String = "res://assets/sprites/"
const INDEX: String = "res://assets/sprites.json"
const MOODS: Array[String] = ["idle", "talk", "happy", "worry"]
const VILLAGERS: Array[String] = ["granny", "ivan", "olga"]
## Not drawn at the scale of the village.
const OTHER_SCALE: Array[String] = ["icon_", "box_", "brush_", "button_"]


func run(t: SceneTree) -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	test_pictures(t, index)
	test_masks(t, index)
	test_directions(t)
	test_flag(t, index)
	test_basket(t, index)
	test_no_private_paths(t)
	test_sprites(t, index)
	t.done()


func _names() -> Array[String]:
	var names: Array[String] = ["robot_head", "robot_head_m", "robot_screen", "apple", "carrot", "corn", "flag",
			"basket", "ch01", "ch02", "ch03", "ch10", "lamp", "bench", "fence", "duck", "button_run",
			"brush_big", "brush_mid", "brush_small", "brush_sand", "brush_wet"]
	for degrees in range(0, 360, 15):
		names.append_array(["robot_%03d" % degrees, "robot_%03d_m" % degrees, "arrow_%03d" % degrees])
	for item in ["apple", "carrot", "corn"]:
		names.append_array(["icon_" + item, "box_" + item])
	for who in VILLAGERS:
		names.append(who)
		for mood in MOODS:
			names.append("%s_%s" % [who, mood])
	for series in [["tile_", 4], ["house_", 4], ["tree_", 5], ["tuft_", 4]]:
		for i in series[1]:
			names.append(series[0] + str(i))
	return names


func _image(name: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(FOLDER + name + ".png"))


func _village_scale(name: String) -> bool:
	return not OTHER_SCALE.any(func(start: String) -> bool: return name.begins_with(start)) \
			and not MOODS.any(func(mood: String) -> bool: return name.ends_with("_" + mood))


func test_pictures(t: SceneTree, index: Dictionary) -> void:
	var missing: Array = []
	var wrong: Array = []
	for name in _names():
		if not index.has(name) or not FileAccess.file_exists(FOLDER + name + ".png"):
			missing.append(name)
			continue
		var info: Dictionary = index[name]
		var image := _image(name)
		var frame := Rect2(0, 0, info["w"], info["h"])
		var box := _box(index, name)
		if Vector2(image.get_size()) != frame.size:
			wrong.append(name + ": size")
		# The right and bottom edge count too: a bust stands on the edge of its picture.
		if not frame.grow(0.5).has_point(Vector2(info["foot"][0], info["foot"][1])):
			wrong.append(name + ": foot")
		if not box.has_area() or not frame.encloses(box):
			wrong.append(name + ": box")
		if _village_scale(name) and info["cell"] != 192:
			wrong.append(name + ": cell")
		var right := image.get_width() - 1
		var bottom := image.get_height() - 1
		for corner in [Vector2i.ZERO, Vector2i(right, 0), Vector2i(0, bottom), Vector2i(right, bottom)]:
			if image.get_pixelv(corner).a > 0.0:
				wrong.append("%s: corner %s" % [name, corner])
	t._expect(missing.is_empty(), "assets: every picture is there %s" % [missing])
	t._expect(wrong.is_empty(), "assets: sizes, feet, boxes, cells and corners %s" % [wrong])
	var known := _names()
	var extra := index.keys().filter(func(name: String) -> bool: return name not in known)
	t._expect(extra.is_empty(), "assets: the index lists nothing else %s" % [extra])


## Share of white pixels and the middle of them.
func _white(image: Image) -> Dictionary:
	var count := 0
	var sum := Vector2.ZERO
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.5 and minf(c.r, minf(c.g, c.b)) > 0.5:
				count += 1
				sum += Vector2(x, y)
	return {"share": float(count) / (image.get_width() * image.get_height()), "middle": sum / maxi(count, 1)}


func _box(index: Dictionary, name: String) -> Rect2:
	var box: Array = index[name]["box"]
	return Rect2(box[0], box[1], box[2], box[3])


## The part of a picture that can be seen, as make.py counts it: alpha over 5%.
func _seen(image: Image) -> Rect2:
	var low := Vector2(image.get_size())
	var high := Vector2.ZERO
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.05:
				low = low.min(Vector2(x, y))
				high = high.max(Vector2(x + 1, y + 1))
	return Rect2(low, high - low)


func test_masks(t: SceneTree, index: Dictionary) -> void:
	var wrong: Array = []
	var masks := _names().filter(func(name: String) -> bool: return name.ends_with("_m"))
	for name: String in masks:
		var pair: Dictionary = index[name.trim_suffix("_m")]
		var share: float = _white(_image(name))["share"]
		# The head shares the frame of the whole robot, and its paint is only a band around the screen (4.2%).
		var least := 0.04 if name == "robot_head_m" else 0.05
		if index[name]["w"] != pair["w"] or index[name]["h"] != pair["h"] or index[name]["foot"] != pair["foot"] or share <= least:
			wrong.append("%s %.3f" % [name, share])
	t._expect(masks.size() == 25, "assets: a mask for 24 bodies and the head -> %d" % masks.size())
	t._expect(wrong.is_empty(), "assets: masks fit their pictures and are more than 5%% white (head 4%%) %s" % [wrong])
	var off: Array = []
	for name: String in masks + ["robot_screen"]:
		var box := _box(index, name)
		var seen := _seen(_image(name))
		if absf(box.position.x - seen.position.x) > 1.0 or absf(box.position.y - seen.position.y) > 1.0 \
				or absf(box.end.x - seen.end.x) > 1.0 or absf(box.end.y - seen.end.y) > 1.0:
			off.append("%s %s, seen %s" % [name, box, seen])
	t._expect(off.is_empty(), "assets: the box of a mask is its own %s" % [off.slice(0, 3)])
	var head := _box(index, "robot_head")
	var face := _box(index, "robot_screen")
	t._expect(head.encloses(face) and face.size.x < head.size.x and face.size.y < head.size.y,
			"assets: the screen is smaller than the head %s in %s" % [face, head])
	var screen: Vector2 = _white(_image("robot_screen"))["middle"]
	t._expect(absf(screen.x - index["robot_screen"]["foot"][0]) < 3.0 and screen.y < index["robot_screen"]["foot"][1],
			"assets: the face screen is above the middle of the wheels %s" % screen)


func test_directions(t: SceneTree) -> void:
	# The white nose sticks out on the side the robot drives to.
	var east: Vector2 = _white(_image("robot_090"))["middle"]
	var west: Vector2 = _white(_image("robot_270"))["middle"]
	t._expect(east.x > west.x, "assets: robot_090 faces right, robot_270 left (%.1f > %.1f)" % [east.x, west.x])


func _text_files(folder: String) -> Array[String]:
	var files: Array[String] = []
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["py", "md", "txt", "json"]:
			files.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if name != "__pycache__":
			files.append_array(_text_files(folder.path_join(name)))
	return files


## The goal ring lies around the foot of the flag, so the white base must be in its middle, as one sees it.
func test_flag(t: SceneTree, index: Dictionary) -> void:
	var image := _image("flag")
	var foot := Vector2(index["flag"]["foot"][0], index["flag"]["foot"][1])
	var base := Rect2()  # the widest rows of the lower quarter
	for y in range(image.get_height() * 3 / 4, image.get_height()):
		var row := Rect2()
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.9:  # no shadow is that dark
				row = Rect2(x, y, 1, 1) if not row.has_area() else row.expand(Vector2(x + 1, y + 1))
		if row.size.x > base.size.x + 1.0:
			base = row
		elif row.size.x >= base.size.x - 1.0 and row.has_area():
			base = base.merge(row)
	var off: Vector2 = (base.get_center() - foot) * 84.0 / index["flag"]["cell"]
	t._expect(base.size.x > 50.0 and absf(off.x) < 2.0 and absf(off.y) < 2.0,
			"assets: the flag's base is in the middle of its cell -> %s px off, %s" % [off, base])


func test_basket(t: SceneTree, index: Dictionary) -> void:
	var wide: float = _box(index, "basket").size.x / index["basket"]["cell"] if index.has("basket") else 0.0
	t._expect(absf(wide - 0.42) < 0.02, "assets: the basket is 0.42 cells wide -> %.3f" % wide)


func test_no_private_paths(t: SceneTree) -> void:
	var files := _text_files("res://art")
	t._expect(files.size() >= 9, "assets: the text files of art/ are read -> %d" % files.size())
	files.append(INDEX)
	var found: Array = []
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for part in ["Users/", "Users\\", "C:", "D:"]:
			if part in text:
				found.append("%s in %s" % [part, path])
	t._expect(found.is_empty(), "assets: no paths of this computer %s" % [found])


func test_sprites(t: SceneTree, index: Dictionary) -> void:
	var rect := Sprites.rect("robot_090", Vector2(800, 450), 96)
	t._expect(absf(rect.size.x - 182.5) < 0.5, "assets: the robot is 1.9 cells wide -> %.1f" % rect.size.x)
	t._expect(rect.position.is_equal_approx(Vector2(800 - 91.25, 450 - 107.25)), "assets: its foot is on the point -> %s" % rect.position)
	var big := Sprites.rect("robot_090", Vector2(800, 450), 96, 2.0)
	t._expect(big.size.is_equal_approx(rect.size * 2.0) and big.get_center().x == 800.0, "assets: size grows from the foot -> %s" % big)
	var info := Sprites.info("robot_090")
	t._expect(info["foot"] == Vector2(182.5, 214.5) and info["box"] is Rect2 and info["cell"] == 192.0, "assets: info() gives vectors %s" % info)
	t._expect(Sprites.info("no_such_picture") == {}, "assets: no picture, empty info")
	var broken := index.keys().filter(func(name: String) -> bool:
			var texture := Sprites.texture(name)
			return texture == null or texture.get_width() != index[name]["w"])
	t._expect(broken.is_empty(), "assets: every picture loads as a texture %s" % [broken])
	var small := Sprites.texture("robot_090").get_image()
	t._expect(small.has_mipmaps(), "assets: pictures have mipmaps for small cells")
