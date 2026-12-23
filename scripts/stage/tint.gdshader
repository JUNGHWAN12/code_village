shader_type canvas_item;
// Colors the paint of a toy, and parts the toy from the shadow in the same picture: the toy can hop
// and lean while its shadow stays on the ground. Lay the TOY over the SHADOW and the picture is whole again.

// As Sprites.Part.
const int WHOLE = 0;
const int TOY = 1;
const int SHADOW = 2;

const vec3 SHADOW_COLOR = vec3(34.0, 38.0, 38.0) / 255.0;  // as in art/ink.py
const float DEEPEST = 0.42;  // right under a toy
// In pixels of the picture:
const float AROUND = 7.0;  // more than the width of the pencil line
const float BESIDE = 16.0;  // what a leaning toy may uncover

uniform sampler2D mask : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform int part = 0;  // WHOLE, TOY or SHADOW
uniform float strength = 1.0;  // of the shadow
uniform float ground = 0.7;  // where the toy stands in the picture, 0 to 1 from the top

// 1 where the picture holds nothing but shadow: no toy and no pencil line.
float only_shadow(vec4 pixel) {
	vec3 off = abs(pixel.rgb - SHADOW_COLOR);
	return max(1.0 - smoothstep(0.012, 0.03, max(off.r, max(off.g, off.b))), 1.0 - step(0.01, pixel.a));
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	// Where the mask is transparent its color means nothing, so only its alpha counts.
	vec3 color = mix(base.rgb, base.rgb * tint.rgb, texture(mask, UV).a);
	if (part == WHOLE) {
		COLOR = vec4(color, base.a);
	} else {
		// The shadow behind the toy and its pencil line is not in the picture. Around the edge it goes on
		// from what lies just outside. Farther in it is full where the toy stands, and higher up it goes on
		// a little from the right: the light comes from the left.
		// Small on the screen, a pixel covers several of the picture.
		vec2 reach = max(TEXTURE_PIXEL_SIZE * AROUND, fwidth(UV) * 1.5);
		float outside = 0.0;
		float found = 0.0;
		for (int i = 0; i < 16; i++) {
			float angle = float(i) * TAU / 16.0;
			vec4 near = texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * reach);
			float is_shadow = only_shadow(near);
			outside += near.a * is_shadow;
			found += is_shadow;
		}
		outside /= max(found, 0.001);
		vec4 right = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x * BESIDE, 0.0));
		float above = mix(right.a * only_shadow(right), outside, smoothstep(1.0, 6.0, found));
		float below = mix(DEEPEST, outside, smoothstep(4.0, 14.0, found));
		float hidden = mix(above, below, smoothstep(ground - 0.05, ground + 0.02, UV.y));
		// At a see-through edge, no more than leaves the toy a color between black and white.
		vec3 least = max((base.rgb - SHADOW_COLOR) / (1.0 - SHADOW_COLOR), 1.0 - base.rgb / SHADOW_COLOR);
		float toy_least = base.a * clamp(max(least.r, max(least.g, least.b)), 0.0, 1.0);
		float most = (base.a - toy_least) / max(1.0 - toy_least, 0.001);
		hidden = min(hidden, mix(most, 1.0, smoothstep(0.85, 0.97, base.a)));
		float shadow = min(mix(hidden, base.a, only_shadow(base)), 0.9);
		if (part == SHADOW) {
			COLOR = vec4(SHADOW_COLOR, shadow * strength);
		} else {
			float alpha = (base.a - shadow) / (1.0 - shadow);
			vec3 toy = (color * base.a - SHADOW_COLOR * shadow * (1.0 - alpha)) / max(alpha, 0.001);
			COLOR = vec4(clamp(toy, 0.0, 1.0), alpha);
		}
	}
}
