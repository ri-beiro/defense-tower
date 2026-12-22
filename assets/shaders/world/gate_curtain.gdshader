shader_type spatial;
// Cortina de energia do portão de poderes: malha hexagonal que ondula do centro para fora.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 col : source_color = vec3(0.3, 0.9, 1.0);
uniform float aspect = 1.6;

float hexd(vec2 p) { p = abs(p); return max(dot(p, vec2(0.5, 0.8660254)), p.x); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 g = p * 11.0;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(g, r) - r * 0.5;
	vec2 b = mod(g - r * 0.5, r) - r * 0.5;
	vec2 q = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = g - q;
	float d = 0.5 - hexd(q);
	float fw = fwidth(d) + 0.01;
	float line = 1.0 - smoothstep(0.02, 0.02 + fw * 1.4, d);
	float rr = length(id) / 11.0;
	float w = pow(0.5 + 0.5 * sin(rr * 22.0 - TIME * 5.0), 4.0);
	float edge = smoothstep(0.15, 0.5, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = col * (line * (0.10 + 0.55 * w) + w * 0.05 + edge * 0.10);
}
