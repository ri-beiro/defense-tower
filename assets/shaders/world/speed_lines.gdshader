shader_type spatial;
// Riscos de velocidade nas bordas da tela: finos, com cabeça clara e cauda longa, correndo do
// centro para fora. Nada passa na frente da nave.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform float power = 0.0;
uniform vec3 col : source_color = vec3(0.85, 0.95, 1.0);

float hash(float x) { return fract(sin(x * 91.7) * 4375.85); }

float layer(vec2 p, float n, float sp, float so) {
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float r = length(p);
	float id = floor(a * n);
	float h = hash(id + so);
	float lx = abs(fract(a * n) - 0.5 + (hash(id + so + 5.0) - 0.5) * 0.5);
	float wpx = 0.05 + 0.08 * h;
	float w = 1.0 - smoothstep(wpx * 0.3, wpx, lx);
	float ph = fract(log(max(r, 0.02)) * 0.75 - TIME * sp * (0.7 + 0.6 * h) + h * 9.0);
	float st = smoothstep(0.0, 0.05, 1.0 - ph) * smoothstep(0.55, 1.0, ph);
	return w * st * step(0.62, h);
}

void vertex() { }

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.45)) * vec2(1.0, 1.55);
	float r = length(p);
	float mask = smoothstep(0.30, 0.62, r);
	float s = layer(p, 96.0, 2.1, 1.0) + 0.7 * layer(p, 150.0, 2.9, 40.0);
	ALBEDO = col * s * mask * power;
}
