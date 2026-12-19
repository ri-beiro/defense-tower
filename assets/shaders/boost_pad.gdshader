shader_type spatial;
// Placa de turbo no chão: base laranja com cantos arredondados e moldura, quatro chevrons
// arredondados (SDF, sem serrilhado) que acendem em sequência no sentido da corrida.
// UV.x = largura (0..1), UV.y = comprimento (0 = trás, 1 = frente).
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;

uniform vec3 base_col : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 chev_col : source_color = vec3(1.0, 0.95, 0.55);
uniform vec2 size = vec2(3.2, 12.8);
uniform float speed = 2.2;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float fw = max(fwidth(p.y), fwidth(p.x)) * 1.2;
	float box = sd_round_box(p, size * 0.5, 1.0);
	float inside = 1.0 - smoothstep(-fw, fw, box);
	float rim = 1.0 - smoothstep(0.1 - fw, 0.1 + fw, abs(box + 0.16));
	float shape = 0.0;
	float halo = 0.0;
	for (int i = 0; i < 4; i++) {
		float cy = -4.35 + float(i) * 2.9;
		vec2 q = p - vec2(0.0, cy);
		float d = min(sd_segment(q, vec2(0.0, 0.75), vec2(-1.0, -0.45)), sd_segment(q, vec2(0.0, 0.75), vec2(1.0, -0.45)));
		float t = fract(TIME * speed - float(i) * 0.22);
		float on = 0.3 + 0.7 * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.3, 0.75, t));
		shape = max(shape, (1.0 - smoothstep(0.22 - fw, 0.22 + fw, d)) * on);
		halo = max(halo, exp(-d * 4.0) * on);
	}
	vec3 col = base_col * (0.75 + 0.25 * UV.y) + chev_col * halo * 0.35;
	col = mix(col, chev_col, shape);
	col = mix(col, chev_col * 0.9, rim);
	ALBEDO = col;
	ALPHA = inside * mix(0.88, 1.0, max(shape, rim));
}
