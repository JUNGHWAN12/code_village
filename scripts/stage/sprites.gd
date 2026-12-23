class_name Sprites
extends RefCounted
## The pictures of the village (made by art/make.py) and how to place them.
##
## A picture is placed by its foot: the point where the toy stands on the ground.

const FOLDER: String = "res://assets/sprites/"
const INDEX: String = "res://assets/sprites.json"

## What tint.gdshader draws of a picture: all of it, or the toy or its shadow alone.
enum Part { WHOLE, TOY, SHADOW }

const SHADOW_COLOR := Color("#222626")  # as in art/ink.py

static var _index: Dictionary = {}
static var _soft_patch: GradientTexture2D
static var _kept: Dictionary = {}


static func texture(name: String) -> Texture2D:
	return load(FOLDER + name + ".png")


## The same for a picture of the screen around the village, which draws it without a node that would hold it.
static func kept(name: String) -> Texture2D:
	if not _kept.has(name):
		_kept[name] = texture(name)
	return _kept[name]


## w, h, foot (Vector2), box (Rect2, the toy without its shadow), cell (pixels per cell); brushes also have rows.
## Empty for a name that has no picture (yet).
static func info(name: String) -> Dictionary:
	return _all().get(name, {})


## Where to draw the picture so that its foot is on `foot`, on a board with cells of `cell` pixels.
static func rect(name: String, foot: Vector2, cell: float, size: float = 1.0) -> Rect2:
	var picture := info(name)
	var scale: float = cell * size / picture["cell"]
	return Rect2(foot - picture["foot"] * scale, Vector2(picture["w"], picture["h"]) * scale)


## Makes `sprite` draw `part` of the picture `name`, or of others in the same frame, with the foot on its position.
static func prepare(sprite: Sprite2D, name: String, part: Part) -> void:
	var picture := info(name)
	sprite.texture = texture(name)
	sprite.centered = false
	sprite.offset = -picture["foot"]
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/stage/tint.gdshader")
	paint.set_shader_parameter("part", part)
	paint.set_shader_parameter("ground", picture["foot"].y / picture["h"])
	sprite.material = paint


static func _all() -> Dictionary:
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		for picture: Dictionary in _index.values():
			var box: Array = picture["box"]
			picture["foot"] = Vector2(picture["foot"][0], picture["foot"][1])
			picture["box"] = Rect2(box[0], box[1], box[2], box[3])
	return _index


## A round patch of shadow that fades out at the edge.
static func soft_patch() -> Texture2D:
	if _soft_patch == null:
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.5, 0.65, 0.8, 0.9, 1.0]
		var colors: PackedColorArray = []
		for alpha: float in [0.38, 0.37, 0.3, 0.17, 0.06, 0.0]:
			colors.append(Color(SHADOW_COLOR, alpha))
		fade.colors = colors
		_soft_patch = GradientTexture2D.new()
		_soft_patch.gradient = fade
		_soft_patch.width = 128
		_soft_patch.height = 128
		_soft_patch.fill = GradientTexture2D.FILL_RADIAL
		_soft_patch.fill_from = Vector2(0.5, 0.5)
		_soft_patch.fill_to = Vector2(1.0, 0.5)
	return _soft_patch


## The shadow of a toy in the air: a soft oval as wide and as dark as the shadow in its picture, which has the
## shape of the toy cut out. Lengths from the foot, in pixels of the pictures.
class AirShadow:
	extends Sprite2D

	const FROM := 0.1  # cells above the ground where it has taken over

	var _middle: Vector2
	var _radius: Vector2

	func _init(middle: Vector2, radius: Vector2, turned: float) -> void:
		_middle = middle
		_radius = radius
		texture = Sprites.soft_patch()
		rotation_degrees = turned
		modulate.a = 0.0

	## `pixels` of the screen for one pixel of the pictures.
	func fit(pixels: float) -> void:
		position = _middle * pixels
		scale = _radius * 2.0 / texture.get_size() * pixels

	## From the shadow in the picture, for a toy this many cells above the ground.
	func take_over(on_ground: Sprite2D, height: float) -> void:
		var in_air := smoothstep(0.0, FROM, height)
		on_ground.material.set_shader_parameter("strength", 1.0 - in_air)
		modulate.a = in_air * (1.0 - height)
