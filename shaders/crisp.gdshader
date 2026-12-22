shader_type canvas_item;
// For double-density art. One art pixel can land on a fractional number of screen pixels
// (1.5 on many tablets and 1080p). Plain nearest sampling makes some pixels fatter than
// others and they shimmer when moving; this keeps pixels flat and blends only the seams.
// The node must use a linear texture filter.
void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = UV * size;
	vec2 w = max(fwidth(p), vec2(0.0001));
	vec2 b = floor(p - 0.5) + 0.5;
	vec2 f = clamp((p - b - 0.5) / w + 0.5, 0.0, 1.0);
	COLOR = texture(TEXTURE, (b + f) * TEXTURE_PIXEL_SIZE);
}
