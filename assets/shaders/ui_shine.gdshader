shader_type canvas_item;
render_mode blend_add;
// Faixa de luz diagonal que varre o botão de tempos em tempos (máscara de retângulo arredondado).
uniform vec2 rect_size = vec2(300.0, 100.0);
uniform float radius = 18.0;
uniform float period = 3.4;
uniform float offset = 0.0;
uniform float strength = 0.38;

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * rect_size;
	float d = rbox(p - rect_size * 0.5, rect_size * 0.5, radius);
	float mask = clamp(0.5 - d, 0.0, 1.0);
	float t = fract((TIME + offset) / period);
	float prog = t / 0.32;
	float x = p.x + p.y * 0.7;
	float total = rect_size.x + rect_size.y * 0.7;
	float c = mix(-90.0, total + 90.0, prog);
	float band = 1.0 - smoothstep(0.0, 38.0, abs(x - c));
	band += 0.5 * (1.0 - smoothstep(0.0, 10.0, abs(x - c - 52.0)));
	band *= step(t, 0.32);
	COLOR = vec4(1.0, 1.0, 1.0, band * strength * mask);
}
