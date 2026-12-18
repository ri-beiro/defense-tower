shader_type canvas_item;
// Fundo animado dos menus: gradiente profundo, nebulosas que derivam devagar,
// duas camadas de estrelas com paralaxe e cintilação, vinheta.
uniform vec4 top_col : source_color = vec4(0.10, 0.12, 0.30, 1.0);
uniform vec4 bot_col : source_color = vec4(0.02, 0.03, 0.09, 1.0);
uniform vec4 neb_a : source_color = vec4(0.55, 0.20, 0.85, 1.0);
uniform vec4 neb_b : source_color = vec4(0.05, 0.55, 0.95, 1.0);
uniform float aspect = 0.5625;
uniform float neb_strength = 0.95;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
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
	float d = length(f - o * 0.7);
	float tw = 0.55 + 0.45 * sin(t * (1.0 + h * 4.0) + h * 60.0);
	float core = smoothstep(0.09, 0.0, d);
	float halo = smoothstep(0.35, 0.0, d) * 0.25;
	return (core + halo) * tw;
}

void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x * aspect, uv.y);
	float t = TIME;
	vec3 col = mix(top_col.rgb, bot_col.rgb, smoothstep(0.0, 1.0, uv.y));
	// nebulosas
	float n1 = fbm(p * 2.2 + vec2(t * 0.012, -t * 0.02));
	float n2 = fbm(p * 3.1 + vec2(-t * 0.016, t * 0.01) + 5.0);
	float m1 = smoothstep(0.45, 0.9, n1) * smoothstep(1.0, 0.15, uv.y);
	float m2 = smoothstep(0.5, 0.95, n2) * smoothstep(0.05, 0.8, uv.y);
	col += neb_a.rgb * m1 * neb_strength * 0.55;
	col += neb_b.rgb * m2 * neb_strength * 0.45;
	// estrelas (paralaxe descendo devagar = sensação de voo)
	float s = stars(p + vec2(0.0, -t * 0.006), 34.0, 0.16, t) * 0.7;
	s += stars(p + vec2(0.0, -t * 0.016) + 3.3, 18.0, 0.12, t * 1.3);
	col += vec3(0.85, 0.92, 1.0) * s;
	// vinheta
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 0.9;
	COLOR = vec4(col, 1.0);
}
