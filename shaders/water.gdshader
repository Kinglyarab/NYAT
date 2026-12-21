shader_type canvas_item;
render_mode unshaded;
// Cosmic water: a slow spiral of banded palette colours, twinkling stars and a
// lapping shore line. Drawn over a mask sprite (alpha = water, red = depth 0..1).
// Everything is computed per source pixel so it stays crisp pixel art.

uniform vec2 origin = vec2(0.0);        // pixel of grid (0,0) in the mask texture
uniform vec2 center = vec2(8.0);        // pond centre (grid)
uniform vec2 radii = vec2(5.0, 4.0);    // pond radii (grid)
uniform vec3 pal[7];
uniform vec3 alt[7];
uniform float speed = 0.3;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 s = px + 0.5 - origin;
	vec2 g = vec2(s.x / 64.0 + s.y / 32.0, s.y / 32.0 - s.x / 64.0);
	vec2 d = (g - center) / radii;
	float r = length(d);
	float ang = atan(d.y, d.x);
	float t = TIME * speed;
	float sw = sin(ang * 3.0 + r * 9.0 - t * 2.0);
	float sw2 = sin(ang * 2.0 - r * 5.0 + t * 1.3 + 1.7);
	float lv = 2.2 + sw * 1.25 + sw2 * 0.6;
	lv += smoothstep(0.34, 0.0, r) * 2.8 - smoothstep(0.7, 1.05, r) * 0.9;
	lv += sin(g.x * 5.0 + t * 3.0) * sin(g.y * 4.0 - t * 2.0) * 0.35;
	vec3 col = pal[int(clamp(floor(lv + 0.5), 0.0, 6.0))];
	float arm = sin(ang * 4.0 - r * 6.0 - t * 1.1);
	if (arm > 0.86) {
		col = alt[int(clamp(floor(lv + 1.5), 0.0, 6.0))];
	}
	float h = hash(px);
	if (h > 0.984 && sin(TIME * 2.0 + h * 400.0) > 0.1) {
		col = mix(col, vec3(1.0), 0.9);
	}
	float foam = sin(m.r * 46.0 - TIME * 1.4 + ang * 7.0);
	if (m.r < 0.02 || (m.r < 0.09 && foam > 0.7)) {
		col = pal[6];
	}
	COLOR = vec4(col, m.a);
}
