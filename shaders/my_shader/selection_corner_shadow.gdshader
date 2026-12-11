shader_type canvas_item;
render_mode unshaded;

uniform vec2 tile_size;
uniform vec2 corner_size;
uniform float corner_thickness;
uniform float corner_inset;

varying vec2 frame_position;

void vertex() {
	frame_position = VERTEX;
}

float softened_rect(vec2 point, vec2 size) {
	vec2 radius = vec2(3.0);
	vec2 coverage = smoothstep(-radius, radius, point)
		- smoothstep(size - radius, size + radius, point);
	return coverage.x * coverage.y;
}

void fragment() {
	vec2 point = frame_position - vec2(2.0, 3.0);
	// Mirror the mask into each corner of the selection frame.
	point = min(point, tile_size - point) - vec2(corner_inset);
	float horizontal = softened_rect(point, vec2(corner_size.x, corner_thickness));
	float vertical = softened_rect(point, vec2(corner_thickness, corner_size.y));
	float overlap = softened_rect(point, vec2(corner_thickness));
	float coverage = clamp(horizontal + vertical - overlap, 0.0, 1.0);
	COLOR = vec4(0.01, 0.04, 0.08, 0.48 * coverage);
}
