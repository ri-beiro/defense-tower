shader_type spatial;
// Água-vivas espaciais (criaturas originais): sino pulsando e tentáculos ondulando, flutuando
// devagar. UV2.x = 0 no sino, 1 nos tentáculos. INSTANCE_CUSTOM.r = fase; cor da instância = cor.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

varying float part;
varying float depth;
varying vec3 tint;

void vertex() {
	float ph = INSTANCE_CUSTOM.r * 6.2832;
	float pulse = sin(TIME * 1.7 + ph);
	part = UV2.x;
	tint = COLOR.rgb;
	if (part < 0.5) {
		VERTEX.xz *= 1.0 + 0.13 * pulse;
		VERTEX.y *= 1.0 - 0.1 * pulse;
		depth = 0.0;
	} else {
		depth = clamp(-VERTEX.y / 6.0, 0.0, 1.0);
		VERTEX.x += sin(-VERTEX.y * 1.3 - TIME * 2.2 + ph) * 0.45 * depth;
		VERTEX.z += cos(-VERTEX.y * 1.1 - TIME * 1.8 + ph) * 0.35 * depth;
	}
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX.y += sin(TIME * 0.45 + ph) * 2.5 / sc;
}

void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);
	vec3 c = part < 0.5 ? tint * (0.25 + fr * 1.3) : tint * (1.0 - depth) * 0.7;
	ALBEDO = c;
}
