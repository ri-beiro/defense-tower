shader_type spatial;
// Bolha do Escudo de Plasma: borda fresnel brilhante + faixas hexagonais rolando + pulso de impacto.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col : source_color = vec3(0.25, 0.7, 1.0);
uniform float hit = 0.0;      // 0..1 — flash quando bloqueia algo
uniform float alpha = 1.0;    // fade in/out

void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	vec2 uv = UV * vec2(18.0, 9.0) + vec2(0.0, TIME * 0.6);
	vec2 g = abs(fract(uv + vec2(0.5 * floor(uv.y), 0.0)) - 0.5);
	float hex = smoothstep(0.42, 0.48, max(g.x * 1.15 + g.y * 0.6, g.y * 1.2));
	float band = 0.5 + 0.5 * sin(UV.y * 30.0 - TIME * 5.0);
	float a = fr * (0.75 + 0.25 * band) + hex * 0.12 + 0.05;
	a += hit * (0.55 + fr);
	ALBEDO = mix(col, vec3(1.0), hit * 0.6) * a * alpha;
}
