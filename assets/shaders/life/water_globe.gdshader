shader_type spatial;
// Globos de água flutuando: borda fresnel clara, faixas de luz (cáusticas) se movendo dentro.
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.1, 0.45, 0.85);
uniform vec3 shallow : source_color = vec3(0.45, 0.95, 1.0);

void vertex() {
	VERTEX += NORMAL * sin(VERTEX.y * 3.0 + TIME * 1.5) * 0.04 * length(VERTEX);
}

void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float caust = pow(0.5 + 0.5 * sin(UV.x * 40.0 + sin(UV.y * 20.0 + TIME) * 3.0 + TIME * 0.7), 6.0);
	ALBEDO = mix(deep, shallow, fr + caust * 0.3);
	EMISSION = shallow * (fr * 0.6 + caust * 0.25);
	ROUGHNESS = 0.05;
	METALLIC = 0.1;
	ALPHA = 0.55 + fr * 0.4;
}
