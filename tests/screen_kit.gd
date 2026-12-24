extends RefCounted
## What the files of the level screen (test_screen.gd, test_editor.gd) share.

var _screen: LevelScreen
var _window: Vector2i  # what _end() puts back
var _world := GridWorld.new()


func _begin(t: SceneTree) -> void:
	RobotView.new().free()
	for name: String in RobotView._pictures:
		RobotView._picture(name)  # they load in the background, which must not end in the middle
	_window = t.root.size
	t.root.size = Vector2i(1600, 900)
	_screen = LevelScreen.new()
	t.root.add_child(_screen)
	await t.process_frame


func _end(t: SceneTree, _count: bool = false) -> void:
	_screen.queue_free()
	t.root.size = _window
	await t.process_frame


func _index(number: int) -> int:
	return Levels.order()[number - 1]


## Opens a level by the number players see, as main.gd will.
func _open(number: int, map: int = 0, mask: int = 0, village: bool = true) -> void:
	var index := _index(number)
	var level: Dictionary = Levels.ALL[index]
	_world.load_level(Levels.for_map(level, map))
	_screen.show_level(index, Levels.star_goals(level, map, 12), mask)
	if village:  # painting it takes longer than all the rest
		_screen.stage.show_map(_world, index, map)
	_screen.code.text = level["solution"]
	_screen.set_counts(5, 0, map, Levels.maps(level).size(), [], _world.apple_total)


func _pressables(node: Node, out: Array = []) -> Array:
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree() and (child is Button or child is Range) and not child is ScrollBar:
			out.append(child)
		if not child is CodeEdit:
			_pressables(child, out)
	return out


func _button(text: String) -> Button:
	for one: Control in _pressables(_screen):
		if one is Button and one.text == text:
			return one
	return null


func _press(t: SceneTree, at: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		_screen.get_viewport().push_input(click, true)


## A key as the editor gets it from the keyboard.
func _key(t: SceneTree, keycode: Key, unicode: int = 0, shift: bool = false, ctrl: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.unicode = unicode
		event.shift_pressed = shift
		event.ctrl_pressed = ctrl
		event.pressed = down
		_screen.get_viewport().push_input(event, true)
