shader_type spatial;
// Cometas, meteoros e rastros de jato: duas fitas cruzadas (cabeça em z=0, cauda em +z) que cruzam
// o céu. INSTANCE_CUSTOM = (fase, velocidade, comprimento da faixa, fração visível do ciclo).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 head_col : source_color = vec3(1.0, 1.0, 0.9);
uniform vec3 tail_col : source_color = vec3(0.4, 0.7, 1.0);
uniform float energy = 1.6;

varying float vis;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float duty = max(c.a, 0.02);
	float cyc = c.b / max(c.g, 0.1) / duty;
	float u = fract(TIME / cyc + c.r) / duty;
	vis = step(u, 1.0) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.8, 1.0, u));
	float sc = max(length(MODEL_MATRIX[2].xyz), 0.001);
	VERTEX.z -= (u - 0.5) * c.b / sc;
}

void fragment() {
	float across = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 1.5);
	float along = pow(1.0 - UV.y, 2.2);
	float head = exp(-UV.y * 18.0);
	vec3 col = mix(tail_col, head_col, head);
	ALBEDO = col * (along * across + head * 2.0 * across) * vis * energy;
}
