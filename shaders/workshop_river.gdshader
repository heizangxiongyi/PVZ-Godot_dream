shader_type canvas_item;
render_mode unshaded;

// 用地图坐标连续采样。不同宽度的河面沿用同一比例，水纹不会跟着格子变形。
varying vec2 board;

void vertex() {
	board = VERTEX / 80.0;
}

vec2 pool_uv(vec2 p) {
	vec2 folded = 1.0 - abs(fract(p * 0.5) * 2.0 - 1.0);
	return vec2(0.09, 0.225) + folded * vec2(0.82, 0.55);
}

void fragment() {
	vec2 p = board;
	float drift = TIME * 0.17;
	float a = sin(p.y * 6.4 - drift * 6.0 + sin(p.x * 4.0));
	float b = sin(p.x * 5.0 + p.y * 2.5 + drift * 3.8);
	p += 0.028 * vec2(a,b);
	p.y += 0.15 * sin(p.x * 1.76 - 0.61 * drift);
	vec3 bed = texture(TEXTURE,pool_uv((p - vec2(0.0,drift)) / vec2(5.8,1.8))).rgb;
	vec3 wave = texture(TEXTURE,pool_uv((p.yx + vec2(0.0,drift*0.43)) / vec2(3.7,1.7))).rgb;
	float glow = smoothstep(0.225,0.56,bed.g * 0.75 + wave.g * 0.36);
	vec3 water = mix(vec3(0.017,0.177,0.335),vec3(0.036,0.565,0.682),glow);
	water += vec3(0.04,0.095,0.11) * smoothstep(0.39,0.47,bed.g);
	float glint = smoothstep(1.61,1.98,a+b) * smoothstep(0.33,0.52,wave.g);
	COLOR = vec4(water + vec3(0.36,0.48,0.41)*glint,1.0);
}
