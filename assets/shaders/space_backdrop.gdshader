shader_type canvas_item;
// Fundo animado dos menus: degradê profundo na cor da tela, nebulosa em textura (duas camadas
// que derivam em paralaxe), estrelas cintilando e um planeta com atmosfera nascendo embaixo.
// `accent` muda suavemente a cada tela; `slide` desloca as camadas ao trocar de aba.
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform vec4 accent : source_color = vec4(0.25, 0.55, 1.0, 1.0);
uniform vec4 accent2 : source_color = vec4(0.55, 0.25, 0.95, 1.0);
uniform float aspect = 0.5625;
uniform float slide = 0.0;
uniform float planet_y = 0.985;   // altura do topo do planeta (0..1); > 1.2 = sem planeta

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float stars(vec2 uv, float scale, float density, float t) {
	vec2 g = uv * scale;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id);
	if (h > density) {
		return 0.0;
	}
	vec2 o = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
	vec2 q = f - o * 0.6;
	float d = length(q);
	float tw = 0.6 + 0.4 * sin(t * (1.0 + h * 4.0) + h * 60.0);
	// núcleo + raios finos em cruz; some antes da borda da célula (sem corte)
	float ray = smoothstep(0.03, 0.0, min(abs(q.x), abs(q.y))) * smoothstep(0.16, 0.0, d) * 0.5;
	return (smoothstep(0.055, 0.0, d) + smoothstep(0.17, 0.0, d) * 0.22 + ray) * tw;
}

void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x * aspect, uv.y);
	float t = TIME;
	vec3 deep = vec3(0.022, 0.028, 0.075);
	vec3 top = mix(vec3(0.045, 0.06, 0.17), accent.rgb, 0.20);
	vec3 col = mix(top, deep, smoothstep(0.0, 0.75, uv.y));
	// nebulosa: a segunda camada anda mais rápido (paralaxe)
	float n1 = texture(tex, p * vec2(1.0, 0.62) + vec2(slide * 0.05 + t * 0.0025, t * 0.0016)).r;
	float n2 = texture(tex, p * vec2(1.35, 0.8) + vec2(0.37 + slide * 0.11 - t * 0.0035, 0.2 - t * 0.0022)).g;
	col += accent.rgb * n1 * 0.34 * mix(1.0, 0.55, uv.y);
	col += accent2.rgb * n2 * 0.36;
	col += mix(accent.rgb, vec3(1.0), 0.4) * n1 * n2 * 0.35;
	// estrelas
	float s = stars(p + vec2(slide * 0.03, -t * 0.004), 30.0, 0.17, t) * 0.55;
	s += stars(p + vec2(slide * 0.07 + 3.3, -t * 0.009), 13.0, 0.13, t * 1.3) * 0.95;
	col += vec3(0.88, 0.94, 1.0) * s;
	// planeta: só o topo da esfera aparece
	if (planet_y < 1.2) {
		float R = 0.78;
		vec2 c = vec2(aspect * (0.5 - slide * 0.05), planet_y + R - 0.14);
		vec2 q = (p - c) / R;
		float r = length(q);
		float atm = smoothstep(1.16, 1.0, r) * step(1.0, r);
		col += mix(accent.rgb, vec3(1.0), 0.15) * atm * atm * 0.65;
		if (r < 1.0) {
			float z = sqrt(1.0 - r * r);
			vec2 suv = vec2(atan(q.x, z) * 0.32 + t * 0.004, asin(clamp(q.y, -1.0, 1.0)) * 0.55);
			float b = texture(tex, suv).b;
			b = smoothstep(0.22, 0.78, b);
			vec3 surf = mix(accent2.rgb * 0.22, mix(accent.rgb, vec3(1.0), 0.18), b);
			float light = clamp(dot(vec3(q, z), normalize(vec3(-0.45, -0.8, 0.25))), 0.0, 1.0);
			float edge = pow(1.0 - z, 3.0);
			vec3 pc = surf * (0.10 + light * 0.72) + accent.rgb * edge * 0.55;
			col = mix(col, pc, smoothstep(1.0, 0.994, r));
		}
	}
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.75;
	COLOR = vec4(col, 1.0);
}
