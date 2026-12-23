class_name VillagerView
extends Node2D
## A villager on the lawn: one picture that sways, nods, hops and tilts with the mood. The faces for the
## request ("<who>_<kind>") follow `mood_changed`.

signal mood_changed(kind: String)

const MOODS: Array[String] = ["idle", "talk", "happy", "worry"]
const HOP := 0.13  # of a cell
const HAPPY_SECONDS := 2.0  # two hops and a rest

## Set, then call refresh(). The node itself stands where the feet are.
var cell_size: float = StageLayout.BIGGEST_CELL
var who: String
var kind: String = "idle"

var _talking: bool = false
var _time: float
var _lift: float  # in cells
var _lean: float  # in degrees
var _squash: float = 1.0
var _shadow := Sprite2D.new()
var _toy := Sprite2D.new()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for sprite: Sprite2D in [_shadow, _toy]:
		sprite.centered = false
		sprite.material = ShaderMaterial.new()
		sprite.material.shader = preload("res://scripts/stage/tint.gdshader")
		add_child(sprite)
	_toy.material.set_shader_parameter("part", 1)  # TOY
	_shadow.material.set_shader_parameter("part", 2)  # SHADOW


## Shows the villager with this CAST key (dialogue.gd), calm. Nothing is drawn while there is no picture.
func setup(name_in_cast: String) -> void:
	who = name_in_cast
	var info := Sprites.info(who)
	for sprite: Sprite2D in [_shadow, _toy]:
		sprite.texture = null
		if not info.is_empty():
			sprite.texture = Sprites.texture(who)
			sprite.offset = -info["foot"]
			sprite.material.set_shader_parameter("ground", info["foot"].y / info["h"])
	_talking = false
	mood("idle")
	refresh()


## One of MOODS.
func mood(new_kind: String) -> void:
	if new_kind == kind:
		return
	kind = new_kind
	_time = 0.0
	mood_changed.emit(kind)


## Nods while speaking, in any mood.
func talk(on: bool) -> void:
	_talking = on


## After `cell_size` changed.
func refresh() -> void:
	_shadow.scale = Vector2.ONE * cell_size / StageLayout.PICTURE_CELL
	_pose()


func _process(delta: float) -> void:
	_time += delta
	var lift := 0.0
	var lean := 0.8 * sin(_time * 1.7)
	var squash := 1.0 + 0.006 * sin(_time * 2.6)
	match kind:
		"happy":
			var beat := fmod(_time, HAPPY_SECONDS) / HAPPY_SECONDS * 4.0
			if beat < 2.0:
				lift = HOP * absf(sin(PI * beat))
		"worry":
			lean = 4.0 + 0.8 * sin(_time * 1.7)
	if _talking or kind == "talk":
		squash -= 0.035 * pow(sin(_time * 4.5), 2.0)
	# Never at once, so that a new mood does not jerk.
	var near := 1.0 - exp(-delta * 14.0)
	_lift = lerpf(_lift, lift, near)
	_lean = lerpf(_lean, lean, near)
	_squash = lerpf(_squash, squash, near)
	_pose()


func _pose() -> void:
	_toy.position.y = -_lift * cell_size
	_toy.rotation_degrees = _lean
	_toy.scale = _shadow.scale * Vector2(1.0, _squash)
	_shadow.material.set_shader_parameter("strength", 1.0 - _lift)
