class_name PaperButton
extends Button
## A button of the paper screens: a pencil line around it (what has one can be pressed), paper inside, and
## one of the drawn icons.

## Line drawings on a field of 24 x 24.
const ICONS: Dictionary = {
	"map": "<path d='M9 4 3 6.5v13.5l6-2.5 6 2.5 6-2.5V4l-6 2.5z'/><path d='M9 4v13.5M15 6.5V20'/>",
	"bulb": "<path d='M9 18h6M10 21.5h4M12 2.5a6.5 6.5 0 0 0-4 11.6c.7.6 1 1.3 1 2.1h6c0-.8.3-1.5 1-2.1a6.5 6.5 0 0 0-4-11.6z'/>",
	"sound": "<path d='M4 9.5v5h3.5L12 18.5v-13L7.5 9.5z'/><path d='M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11'/>",
	"mute": "<path d='M4 9.5v5h3.5L12 18.5v-13L7.5 9.5z'/><path d='M16 9.5l5 5M21 9.5l-5 5'/>",
	"book": "<path d='M12 6.5C10 5 7 4.5 3.5 4.7v13.6c3.500-.2 6.5.3 8.5 1.8 2-1.5 5-2 8.5-1.8V4.7C17 4.5 14 5 12 6.5zM12 6.5v13.6'/>",
	"down": "<path d='M5 9l7 7 7-7' stroke-width='3'/>",
	"up": "<path d='M5 15l7-7 7 7' stroke-width='3'/>",
	"back": "<path d='M5.5 8.5A8 8 0 1 1 4 13M4.5 3.5v5.5H10' stroke-width='2.6'/>",
	"lock": "<rect x='5' y='11' width='14' height='9.5' rx='1.5'/><path d='M8 11V8a4 4 0 0 1 8 0v3'/>",
	"star": "<path d='M12 2.6l2.9 5.95 6.5.93-4.7 4.6 1.13 6.5L12 17.5l-5.83 3.08 1.13-6.5-4.7-4.6 6.5-.93z' stroke='#7F879A' stroke-width='1.8'/>",
	"star_won": "<path d='M12 2.6l2.9 5.95 6.5.93-4.7 4.6 1.13 6.5L12 17.5l-5.83 3.08 1.13-6.5-4.7-4.6 6.5-.93z' fill='#F6BE3B' stroke='#B97C0C' stroke-width='1.7'/>",
	"play": "<path d='M5 3.6v16.8c0 1.5 1.6 2.4 2.9 1.6l13.6-8.4c1.2-.7 1.2-2.5 0-3.2L7.9 2C6.6 1.2 5 2.1 5 3.6z' fill='#fff' stroke='none'/>",
	"knob": "<circle cx='12' cy='12' r='10.5' fill='#0B7F7B' stroke='none'/>",
}

const SIDE := 5.0  # the least margin beside the words
const LIST_SIDE := 14.0

static var _icons: Dictionary = {}

var fill := Color.TRANSPARENT
var thin: bool = false
var centered: bool = true

var _back := Control.new()
var _margins := StyleBoxEmpty.new()  # keeps icon and words together in the middle


func _init(text_: String = "", icon_: String = "", icon_size: int = 20) -> void:
	text = text_
	if icon_ != "":
		icon = drawing(icon_, icon_size)
	alignment = HORIZONTAL_ALIGNMENT_LEFT  # _center() does the rest
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, _margins)
	resized.connect(_center)
	minimum_size_changed.connect(_center)
	add_theme_constant_override("h_separation", 8)
	for state in ["hover", "pressed", "focus", "disabled"]:
		add_theme_color_override("icon_%s_color" % state, Color.WHITE if state != "disabled" else Color(1, 1, 1, 0.6))
	_back.show_behind_parent = true
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.draw.connect(_draw_back)
	add_child(_back)


## An icon as a texture of `size` pixels, sharp at every scale of the window.
static func drawing(name: String, size: int) -> Texture2D:
	var key := "%s %d" % [name, size]
	if not _icons.has(key):
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#22304A' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'>%s</svg>"
		_icons[key] = DPITexture.create_from_string(svg % ICONS[name], size / 24.0)
	return _icons[key]


func _center() -> void:
	var words := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
	var inside := words
	if icon != null:
		inside += icon.get_width() + (get_theme_constant("h_separation") if text != "" else 0)
	var margin := maxf(SIDE, floorf((size.x - inside) / 2.0)) if centered else LIST_SIDE
	if _margins.content_margin_left != margin:
		_margins.content_margin_left = margin
		_margins.content_margin_right = SIDE
		_margins.changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_back.queue_redraw()  # the button draws itself anew whenever its state changes


func _draw_back() -> void:
	var paper := fill
	if get_draw_mode() in [DRAW_HOVER, DRAW_HOVER_PRESSED] and fill.a > 0.0:
		paper = fill.lightened(0.35)
	elif get_draw_mode() == DRAW_PRESSED:
		paper = fill.darkened(0.06) if fill.a > 0.0 else Color(Paper.PENCIL, 0.1)
	Paper.sketch(_back, Rect2(Vector2.ZERO, size), paper, thin, hash(text) + int(size.x), disabled)
