shader_type spatial;
// Imagem fantasma da nave (impulso de ultrapassagem): silhueta com borda fresnel colorida.
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec3 col : source_color = vec3(0.7, 0.35, 1.0);
uniform float alpha = 0.5;

void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = col * (0.15 + fr * 1.2) * alpha;
}
