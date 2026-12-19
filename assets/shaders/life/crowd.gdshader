shader_type spatial;
// Torcida nas arquibancadas: cada torcedor pula no seu ritmo (vibra mais na largada/chegada).
// INSTANCE_CUSTOM = (fase, empolgação 0..1); cor da instância = roupa.
render_mode diffuse_toon, specular_toon;

uniform float hype = 0.5;

void vertex() {
	float ph = INSTANCE_CUSTOM.r * 6.2832;
	float ex = INSTANCE_CUSTOM.g * (0.4 + hype);
	float j = max(0.0, sin(TIME * (6.0 + INSTANCE_CUSTOM.r * 3.0) + ph));
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX.y += j * j * 0.45 * ex / sc;
	VERTEX.x += sin(TIME * 3.0 + ph) * 0.05 * VERTEX.y;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.7;
	RIM = 0.3;
}
