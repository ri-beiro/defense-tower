shader_type spatial;
// Coroa do sol (billboard): raios que giram e pulsam + labaredas (protuberâncias) que sobem da borda.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.62, 0.22);
uniform float core = 0.32;   // raio do disco do sol no quad (0..1)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = noise(vec2(a * 6.0 + TIME * 0.15, TIME * 0.4)) * 0.6 + noise(vec2(a * 17.0 - TIME * 0.3, 3.0)) * 0.4;
	float corona = exp(-(r - core) * (5.5 - rays * 3.0)) * step(core, r);
	// labaredas: arcos brilhantes que sobem e voltam
	float fl = 0.0;
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float ca = fi * 1.7 + 0.3 + sin(TIME * 0.07 + fi) * 0.4;
		float life = 0.5 + 0.5 * sin(TIME * 0.5 + fi * 2.3);
		vec2 c0 = vec2(cos(ca), sin(ca)) * core;
		float arc_r = 0.07 + 0.06 * life;
		float d = abs(length(p - c0 * (1.0 + arc_r * 0.6)) - arc_r);
		fl += exp(-d * 120.0) * step(core * 0.98, r) * life;
	}
	float disc = 1.0 - smoothstep(core - 0.01, core, r);
	ALBEDO = col * (corona * 1.2 + fl * 1.8) + mix(col, vec3(1.0, 0.95, 0.8), 0.6) * disc * 1.5;
}
