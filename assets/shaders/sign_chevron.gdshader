shader_type spatial;
// Face das placas de curva: vidro escuro com cantos arredondados, moldura luminosa e três chevrons
// desenhados por SDF (nítidos em qualquer distância, sem textura). Os chevrons acendem em
// sequência apontando para o lado da curva. INSTANCE_CUSTOM.r = fase (dessincroniza as placas).
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform vec3 chev_col : source_color = vec3(1.0, 0.82, 0.25);
uniform vec3 glass_col : source_color = vec3(0.04, 0.05, 0.12);
uniform vec2 size = vec2(3.8, 1.5);
uniform float speed = 1.7;

varying float phase;

void vertex() {
	phase = INSTANCE_CUSTOM.r;
}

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
	p.y = -p.y;
	float fw = fwidth(p.x) * 1.2;
	float box = sd_round_box(p, size * 0.5 - 0.02, 0.32);
	float inside = 1.0 - smoothstep(-fw, fw, box);
	// moldura: anel fino luminoso a 0,08 m da borda
	float ring = 1.0 - smoothstep(0.035 - fw, 0.035 + fw, abs(box + 0.1));
	// três chevrons "<" (apontam para -x = centro da pista)
	float lit = 0.0;
	float shape = 0.0;
	for (int i = 0; i < 3; i++) {
		float cx = (float(i) - 1.0) * 1.05;
		vec2 q = p - vec2(cx, 0.0);
		float d = min(sd_segment(q, vec2(-0.3, 0.0), vec2(0.3, 0.46)), sd_segment(q, vec2(-0.3, 0.0), vec2(0.3, -0.46)));
		float s = 1.0 - smoothstep(0.13 - fw, 0.13 + fw, d);
		float glow_s = exp(-d * 9.0) * 0.5;
		// onda: acende do chevron de fora (direita) para o de dentro (esquerda)
		float t = fract(TIME * speed + phase + float(i) * 0.24);
		float on = 0.35 + 0.65 * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.35, 0.8, t));
		shape = max(shape, s * on);
		lit = max(lit, glow_s * on);
	}
	vec3 bg = glass_col * (1.0 + 0.9 * (0.5 - UV.y));
	vec3 col = bg + chev_col * lit * 0.6;
	col = mix(col, chev_col * 1.6, shape);
	col = mix(col, chev_col * 1.2, ring * 0.9);
	ALBEDO = col;
	if (inside < 0.5) {
		discard;
	}
}
