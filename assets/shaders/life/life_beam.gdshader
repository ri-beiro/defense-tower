shader_type spatial;
// Feixes de luz (farol, prisma, mineração, espelhos solares): degradê da base para a ponta,
// borda suave e pulso. UV.y = 0 na base, 1 na ponta.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.9, 0.6);
uniform float energy = 1.0;
uniform float pulse = 0.0;
uniform float phase = 0.0;

void fragment() {
	// luz volumétrica: some na silhueta do cone, nas duas pontas e perto da câmera
	float across = pow(abs(dot(normalize(NORMAL), VIEW)), 1.8);
	float along = pow(1.0 - UV.y, 1.4) * smoothstep(0.0, 0.10, UV.y);
	across *= smoothstep(22.0, 150.0, length(VERTEX));
	float p = 1.0 + pulse * sin(TIME * 3.0 + phase - UV.y * 6.0);
	ALBEDO = col * across * along * energy * p;
}
