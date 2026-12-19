shader_type spatial;
// Vórtice neon (disco no céu): braços em espiral girando para o centro, cores neon e núcleo claro.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 col_a : source_color = vec3(1.0, 0.3, 0.85);
uniform vec3 col_b : source_color = vec3(0.25, 0.9, 1.0);
uniform float arms = 4.0;
uniform float twist = 3.5;
uniform float speed = 0.35;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float s = sin(a * arms + log(max(r, 0.001)) * twist * 3.0 + TIME * speed * 6.0);
	float armv = smoothstep(0.35, 0.95, s);
	float edge = 1.0 - smoothstep(0.75, 1.0, r);
	float coreg = exp(-r * 7.0);
	vec3 c = mix(col_b, col_a, smoothstep(0.1, 0.8, r));
	ALBEDO = (c * armv * edge * (0.4 + r) + vec3(1.0, 0.9, 1.0) * coreg * 1.6) * 0.9;
}
