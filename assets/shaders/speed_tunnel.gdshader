shader_type spatial;
// Túnel de velocidade em volta da nave (impulso): riscos de luz correndo para trás.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col : source_color = vec3(0.75, 0.45, 1.0);
uniform float alpha = 1.0;

varying float up;

float hash(float x) { return fract(sin(x * 91.7) * 4375.85); }

void vertex() {
	// cilindro deitado (rotação −90° em x): o z local aponta para cima no mundo
	up = VERTEX.z / 2.6;
}

void fragment() {
	float lanes = 28.0;
	float id = floor(UV.x * lanes);
	float lx = fract(UV.x * lanes) - 0.5;
	float sp = 2.5 + hash(id) * 2.0;
	float ph = fract(UV.y * 1.2 - TIME * sp + hash(id + 3.0));
	float streak = smoothstep(0.0, 0.1, ph) * (1.0 - smoothstep(0.25, 0.6, ph)) * step(0.45, hash(id + 7.0));
	float width = 1.0 - smoothstep(0.05, 0.18, abs(lx));
	float ends = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	float sides = smoothstep(-0.15, 0.35, up);   // sem riscos na parte de baixo (não vira tapete na pista)
	ALBEDO = col * streak * width * ends * sides * alpha * 1.6;
}
