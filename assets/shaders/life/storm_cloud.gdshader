shader_type spatial;
// Nuvem de tempestade (billboard): massa de ruído suave e, de vez em quando, relâmpago — clarão
// duplo e um raio ramificado descendo. INSTANCE_CUSTOM.r = fase (cada nuvem pisca numa hora).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec3 cloud_col : source_color = vec3(0.32, 0.26, 0.55);
uniform vec3 flash_col : source_color = vec3(0.75, 0.85, 1.0);
uniform float opacity = 0.85;
uniform float lightning = 1.0;   // 0 = só nuvem/nebulosa

varying float ph;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.1; a *= 0.5; } return v; }

void vertex() {
	ph = INSTANCE_CUSTOM.r;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = fbm(UV * 3.0 + vec2(TIME * 0.02, ph * 9.0));
	// nuvem arredondada: raio deformado pelo ruído, sempre some antes da borda do quad
	float d = length(p * vec2(0.9, 1.25));
	float shape = smoothstep(0.92, 0.3, d + (n - 0.5) * 0.7) * (1.0 - smoothstep(0.8, 1.0, length(p)));
	// relâmpago: janelas curtas sorteadas por tempo
	float k = TIME * 0.9 + ph * 17.0;
	float on = step(0.78, hash(vec2(floor(k), ph))) * lightning;
	float f = fract(k);
	float flick = on * (smoothstep(0.0, 0.02, f) * (1.0 - smoothstep(0.05, 0.08, f)) + smoothstep(0.11, 0.13, f) * (1.0 - smoothstep(0.13, 0.24, f)));
	// raio: linha que serpenteia de cima para baixo
	float y = UV.y;
	float bx = 0.5 + (fbm(vec2(y * 6.0, floor(k) * 3.1)) - 0.5) * 0.5 + (hash(vec2(floor(k), 2.0)) - 0.5) * 0.3;
	float bolt = exp(-abs(UV.x - bx) * 220.0) * smoothstep(0.3, 0.45, y) * flick;
	vec3 col = cloud_col * (0.55 + 0.6 * n) + flash_col * flick * (0.6 + n) * 1.4;
	ALBEDO = col + flash_col * bolt * 3.0;
	ALPHA = clamp(shape * (opacity + flick * 0.15) + bolt, 0.0, 1.0);
}
