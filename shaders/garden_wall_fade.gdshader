shader_type canvas_item;

// 共享世界坐标，让植物跨过砖缝时两侧的透明范围连成一片。
uniform vec2 focus;
varying vec2 wall_pixel;
varying float opacity;

void vertex() {
	wall_pixel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	opacity = COLOR.a;
	COLOR.a = 1.0;
}

void fragment() {
	vec2 p = (wall_pixel - focus) / vec2(47.0, 68.0);
	COLOR.a *= mix(opacity, 1.0, smoothstep(0.78, 1.58, length(p)));
}

