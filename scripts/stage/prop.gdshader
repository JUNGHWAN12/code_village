shader_type canvas_item;
// A picture standing on the lawn. Where its shadow falls beside the lawn, on the white paper, it is only a hint.

#include "res://scripts/stage/shadow.gdshaderinc"

const float ON_PAPER = 0.27;  // as in the approved picture

uniform sampler2D lawn : hint_default_white, filter_linear, repeat_disable;
uniform vec2 foot;  // from the corner of the lawn, in pixels of the plan
uniform vec2 lawn_size = vec2(1.0);

varying vec2 place;  // on the lawn, 0 to 1

void vertex() {
	place = (foot + VERTEX) / lawn_size;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	COLOR.a *= mix(1.0, mix(ON_PAPER, 1.0, texture(lawn, place).a), only_shadow(pixel));
}
