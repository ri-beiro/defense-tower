shader_type spatial;
// Chama cartoon dos propulsores: núcleo claro, borda colorida, aditiva e tremulante.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.97, 0.8, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform float power = 1.0;

void fragment() {
	float v = UV.y; // 0 no bocal, 1 na ponta
	float fres = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float flick = 0.85 + 0.15 * sin(TIME * 38.0 + v * 12.0);
	float a = pow(1.0 - v, 1.2) * mix(0.55, 1.0, fres) * flick * power;
	vec3 col = mix(core.rgb, edge.rgb, smoothstep(0.05, 0.6, v + (1.0 - fres) * 0.5));
	ALBEDO = col * a * 1.4;
	ALPHA = clamp(a, 0.0, 1.0);
}
