shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
// Telas holográficas do hangar: 0 gráfico de ondas · 1 barras · 2 radar · 3 silhueta da nave.
uniform int kind = 0;
uniform vec3 col : source_color = vec3(0.3, 0.85, 1.0);
uniform vec3 col2 : source_color = vec3(1.0, 0.65, 0.25);
uniform float ratio = 1.6;

float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float ln(float d, float w) { float a = fwidth(d) + 0.002; return 1.0 - smoothstep(w, w + a * 1.5, abs(d)); }
float fill(float d) { float a = fwidth(d) + 0.002; return 1.0 - smoothstep(-a, a, d); }
float ell(vec2 p, vec2 r) { return (length(p / r) - 1.0) * min(r.x, r.y); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(ratio, 1.0) * 2.0;
	p.y = -p.y;
	float body = rbox(p, vec2(ratio - 0.03, 0.97), 0.16);
	float in_ = fill(body);
	vec3 c = col * 0.16 * in_ + col * ln(body, 0.012) * 0.9;
	vec2 g = abs(fract(p * 4.0) - 0.5);
	c += col * 0.06 * in_ * smoothstep(0.47, 0.5, max(g.x, g.y));
	float t = TIME;
	if (kind == 0) {
		float y = 0.32 * sin(p.x * 3.2 + t * 1.6) * (0.6 + 0.4 * sin(p.x * 1.3 - t * 0.7));
		float y2 = 0.22 * sin(p.x * 4.6 - t * 2.1) - 0.25;
		float m = smoothstep(ratio - 0.12, ratio - 0.3, abs(p.x));
		c += col * ln(p.y - y, 0.02) * 1.2 * m;
		c += col2 * ln(p.y - y2, 0.016) * m;
	} else if (kind == 1) {
		float n = 7.0;
		float x = (p.x / (ratio - 0.18) * 0.5 + 0.5) * n;
		float id = floor(x);
		if (id >= 0.0 && id < n) {
			float h = 0.35 + 0.3 * sin(id * 1.7 + t * (0.6 + 0.13 * id));
			vec2 q = vec2((fract(x) - 0.5) * 2.0 * (ratio - 0.18) / n, p.y + 0.72 - h);
			c += mix(col, col2, step(4.5, id)) * fill(rbox(q, vec2(0.10, h), 0.07)) * 0.75;
		}
	} else if (kind == 2) {
		float r = length(p);
		c += col * (ln(r - 0.78, 0.012) + ln(r - 0.5, 0.008) + ln(r - 0.24, 0.008)) * 0.8;
		float a = fract((atan(p.y, p.x) + t * 1.3) / 6.2831853);
		c += col * pow(a, 6.0) * 0.8 * step(r, 0.78);
		for (int i = 0; i < 3; i++) {
			vec2 b = vec2(cos(float(i) * 2.4 + 0.6), sin(float(i) * 2.4 + 0.6)) * (0.32 + 0.14 * float(i));
			c += col2 * fill(length(p - b) - 0.05) * (0.5 + 0.5 * sin(t * 2.0 + float(i)));
		}
	} else {
		float d = ell(p - vec2(0.0, 0.06), vec2(0.20, 0.72));
		vec2 q = vec2(abs(p.x), p.y);
		float w = max(rbox(q - vec2(0.42, -0.14 - 0.35 * (q.x - 0.2)), vec2(0.36, 0.14), 0.1), 0.0);
		float s = min(d, w);
		c += col * (fill(s) * 0.28 + ln(s, 0.014));
		c += col * ln(ell(p - vec2(0.0, 0.22), vec2(0.10, 0.2)), 0.01);
		float sc = 0.75 * sin(t * 0.9);
		c += col2 * ln(p.y - sc, 0.012) * 0.9 * in_;
	}
	c *= 0.93 + 0.07 * sin(UV.y * 140.0 + t * 5.0);
	ALBEDO = c * 1.25;
}
