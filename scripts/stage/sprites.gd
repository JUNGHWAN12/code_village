class_name Sprites
extends RefCounted
## The pictures of the village (made by art/make.py) and how to place them.
##
## A picture is placed by its foot: the point where the toy stands on the ground.

const FOLDER: String = "res://assets/sprites/"
const INDEX: String = "res://assets/sprites.json"

static var _index: Dictionary = {}


static func texture(name: String) -> Texture2D:
	return load(FOLDER + name + ".png")


## w, h, foot (Vector2), box (Rect2, the toy without its shadow), cell (pixels per cell); brushes also have rows.
## Empty for a name that has no picture (yet).
static func info(name: String) -> Dictionary:
	return _all().get(name, {})


## Where to draw the picture so that its foot is on `foot`, on a board with cells of `cell` pixels.
static func rect(name: String, foot: Vector2, cell: float, size: float = 1.0) -> Rect2:
	var picture := info(name)
	var scale: float = cell * size / picture["cell"]
	return Rect2(foot - picture["foot"] * scale, Vector2(picture["w"], picture["h"]) * scale)


static func _all() -> Dictionary:
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		for picture: Dictionary in _index.values():
			var box: Array = picture["box"]
			picture["foot"] = Vector2(picture["foot"][0], picture["foot"][1])
			picture["box"] = Rect2(box[0], box[1], box[2], box[3])
	return _index
