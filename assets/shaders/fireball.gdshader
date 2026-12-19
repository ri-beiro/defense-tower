shader_type spatial;
// Bola de fogo procedural (explosão do míssil): núcleo branco → amarelo → laranja → fumaça escura,
// bordas recortadas por ruído que se desfazem com o tempo. Billboard; `t` vai de 0 a 1.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float t = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float n = fbm(vec2(ang * 1.6 + seed * 7.0, r * 3.0 - t * 2.5) + seed * 3.1);
	float n2 = fbm(p * 3.0 + vec2(seed * 5.0, -t * 1.5));
	// raio da bola cresce rápido e a borda fica cada vez mais irregular
	float rad = mix(0.35, 0.92, sqrt(t)) * (0.78 + 0.32 * n);
	float body = 1.0 - smoothstep(rad - 0.08, rad, r);
	// dissolve de dentro para fora no fim
	float diss = smoothstep(t * 1.15 - 0.25, t * 1.15 - 0.05, n2 * 0.9 + r * 0.25);
	float heat = clamp((1.0 - r / max(rad, 0.01)) * 1.4 - t * 1.1 + n2 * 0.35, 0.0, 1.0);
	vec3 smoke = vec3(0.16, 0.12, 0.16);
	vec3 col = mix(smoke, vec3(1.0, 0.42, 0.08), smoothstep(0.0, 0.3, heat));
	col = mix(col, vec3(1.0, 0.85, 0.3), smoothstep(0.3, 0.6, heat));
	col = mix(col, vec3(1.0, 1.0, 0.92), smoothstep(0.65, 0.9, heat));
	ALBEDO = col * (1.0 + heat * 1.5);
	ALPHA = body * diss * (1.0 - smoothstep(0.75, 1.0, t));
}
