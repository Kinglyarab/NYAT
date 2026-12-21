shader_type canvas_item;
// Soft dusk vignette drawn over the world (under the UI).
uniform vec4 tint : source_color = vec4(0.08, 0.04, 0.16, 1.0);
uniform float strength = 0.6;

void fragment() {
	vec2 q = (UV - 0.5) * vec2(1.0, 0.9);
	float v = smoothstep(0.32, 0.78, length(q));
	COLOR = vec4(tint.rgb, v * strength);
}
