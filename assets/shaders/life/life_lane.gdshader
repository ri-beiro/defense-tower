shader_type spatial;
// Objetos (naves de tráfego, jatos, cargueiros) cruzando o céu em faixas retas, sem script:
// o movimento vem do TIME. INSTANCE_CUSTOM = (fase, velocidade m/s, comprimento da faixa m,
// fração do ciclo em que aparece). Cor do vértice = cor; UV2.x = brilho (motores e luzes).
render_mode diffuse_toon, specular_toon;

uniform float glow_energy = 2.2;
varying float glow;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float duty = max(c.a, 0.05);
	float cyc = c.b / max(c.g, 0.1) / duty;
	float u = fract(TIME / cyc + c.r) / duty;
	float vis = step(u, 1.0) * smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.95, 1.0, u));
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX *= vis;
	VERTEX.z -= (u - 0.5) * c.b / sc;
	glow = UV2.x;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.45;
	RIM = 0.35;
	RIM_TINT = 0.4;
	EMISSION = COLOR.rgb * glow * glow_energy;
}
