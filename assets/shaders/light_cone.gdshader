shader_type spatial;
// Facho de luz macio (luminária sobre a nave, escâner do robô).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(0.6, 0.85, 1.0);
uniform float strength = 0.3;
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float v = 1.0 - UV.y;
	ALBEDO = col * edge * strength * smoothstep(0.0, 0.75, v) * smoothstep(1.02, 0.8, v);
}
