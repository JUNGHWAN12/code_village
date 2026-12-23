// What the pictures of the village have in common: their shadows have one color, as in art/ink.py.
const vec3 SHADOW_COLOR = vec3(34.0, 38.0, 38.0) / 255.0;

// 1 where the picture holds nothing but shadow: no toy and no pencil line.
float only_shadow(vec4 pixel) {
	vec3 off = abs(pixel.rgb - SHADOW_COLOR);
	return max(1.0 - smoothstep(0.012, 0.03, max(off.r, max(off.g, off.b))), 1.0 - step(0.01, pixel.a));
}
