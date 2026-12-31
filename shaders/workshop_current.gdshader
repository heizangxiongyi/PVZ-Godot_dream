shader_type canvas_item;
render_mode unshaded;

uniform int focus_id = 0;
varying vec2 flags;

void vertex() {
	flags = COLOR.rg;
}

void fragment() {
	int net = int(floor((UV.y + 2.0) / 16.0));
	float band = UV.y - float(net) * 16.0;
	bool socket_piece = band > 2.0 && band < 6.0;
	bool sleeve = band >= 6.0;
	bool highlight = focus_id != 0 && net == focus_id;
	bool live = flags.y > 0.5;
	bool blue = flags.x > 0.5;
	vec3 body = blue ? vec3(0.05,0.62,0.92) : vec3(0.96,0.54,0.055);
	vec3 lit = blue ? vec3(0.22,0.93,1.0) : vec3(1.0,0.85,0.18);
	vec3 shine = blue ? vec3(0.79,1.0,1.0) : vec3(1.0,0.98,0.66);
	vec3 coal = vec3(0.094,0.081,0.12);
	float d = abs(band);
	if (socket_piece) {
		d = length(vec2(UV.x,band-4.0));
	} else if (sleeve) {
		d = abs(band-8.0);
	}
	float aa = clamp(fwidth(d)*0.55,0.012,0.14);
	vec3 tip = live || highlight ? lit : body;
	float opacity;
	vec3 surface;
	if (socket_piece) {
		// 铆接铜环、内侧绝缘圈、玻璃小灯。
		opacity = 1.0-smoothstep(0.94-aa,0.94+aa,d);
		surface = mix(coal,vec3(0.97,0.80,0.56),1.0-smoothstep(0.73-aa,0.73+aa,d));
		surface = mix(surface,coal,1.0-smoothstep(0.56-aa,0.56+aa,d));
		surface = mix(surface,tip,1.0-smoothstep(0.42-aa,0.42+aa,d));
		float glint = length(vec2(UV.x+0.14,band-3.85));
		surface = mix(surface,shine,1.0-smoothstep(0.06,0.20,glint));
	} else if (sleeve) {
		opacity = 1.0-smoothstep(0.76-aa,0.76+aa,d);
		surface = mix(coal,vec3(0.48,0.57,0.63),1.0-smoothstep(0.59-aa,0.59+aa,d));
		surface += vec3(0.40)*(1.0-smoothstep(0.0,0.23,abs(band-7.72)));
	} else {
		float rim = highlight ? 0.62 : 0.53;
		opacity = 1.0-smoothstep(rim-aa,rim+aa,d);
		float core = 1.0-smoothstep(rim-0.18-aa,rim-0.18+aa,d);
		surface = mix(coal,tip*(1.0-0.18*band),core);
		float line = 1.0-smoothstep(0.02,0.15+aa,abs(band+0.12));
		surface = mix(surface,shine,line*0.78);
		if (live) {
			// UV.x 为距最近电源的格数，弯道、分岔和跨格处共享相位。
			float phase = abs(fract((UV.x-TIME*2.2)/2.6+0.5)-0.5);
			float pulse = 1.0-smoothstep(0.01,0.12,phase);
			float tail = 1.0-smoothstep(0.11,0.33,phase);
			surface = mix(surface,shine,core*(0.1+tail*0.45));
			surface = mix(surface,vec3(1.0),pulse*core);
			float glow = (1.0-smoothstep(0.38,1.0,d))*(0.36+0.54*pulse);
			surface = mix(lit,surface,opacity);
			opacity = max(opacity,glow);
		}
		if (highlight) {
			float halo = 1.0-smoothstep(0.58,0.98,d);
			surface = mix(shine,surface,opacity);
			opacity = max(opacity,halo*0.84);
		}
	}
	if (focus_id != 0 && !highlight) {
		surface = mix(coal,surface,0.56);
		opacity *= 0.6;
	}
	COLOR = vec4(surface,opacity);
}

