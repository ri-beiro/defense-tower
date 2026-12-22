shader_type spatial;
// Material das peças-assinatura: cor do vértice; UV2.x = brilho fixo; UV2.y = janelas acesas
// (grade de luzes que piscam devagar) ou pulso de energia correndo pela peça (UV2.y > 1.5).
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 light_col : source_color = vec3(1.0, 0.85, 0.5);
uniform float glow_energy = 2.0;
uniform vec2 window_grid = vec2(40.0, 6.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float pulse = 0.0;        // 1 = pulso de energia em toda a peça (cristais)

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = 0.45;
	RIM = 0.2;
	RIM_TINT = 0.5;
	vec3 e = ALBEDO * (0.14 + UV2.x * glow_energy);
	if (UV2.y > 0.5 && UV2.y < 1.5) {
		vec2 g = UV * window_grid;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float on = step(0.35, hash(id)) * (0.7 + 0.3 * sin(TIME * (0.5 + hash(id + 3.0)) + hash(id) * 30.0));
		float win = (1.0 - smoothstep(0.18, 0.26, abs(f.x))) * (1.0 - smoothstep(0.2, 0.3, abs(f.y)));
		e += light_col * win * on * 1.6;
		ALBEDO = mix(ALBEDO, light_col, win * on * 0.5);
	} else if (UV2.y > 1.5 || pulse > 0.5) {
		float w = pow(0.5 + 0.5 * sin(dot(wpos, vec3(0.02, 0.05, 0.02)) - TIME * 2.0), 6.0);
		e += ALBEDO * (0.35 + w * 2.2);
	}
	EMISSION = e;
}
