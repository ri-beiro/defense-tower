shader_type spatial;
// Água dos mundos: cor funda → rasa conforme a proximidade da pista e o ângulo, ondas em duas
// escalas, reflexo do céu e faíscas de sol. Opaca (sem custo de transparência).
// mirror = 1: piso espelhado quase parado (Prisma Cósmico).
render_mode specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.05, 0.35, 0.6);
uniform vec3 shallow : source_color = vec3(0.3, 0.9, 0.85);
uniform vec3 sky_col : source_color = vec3(0.8, 0.95, 1.0);
uniform vec3 spark_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float mirror = 0.0;

varying vec3 wp;
varying float shore;       // COLOR.r: 1 = raso

void vertex() {
	wp = VERTEX;
	shore = COLOR.r;
}

float wave(vec2 p) {
	return texture(noise_tex, p * 0.0065 + vec2(TIME * 0.006, TIME * 0.004)).a
		+ texture(noise_tex, p * 0.021 - vec2(TIME * 0.011, TIME * 0.003)).r * 0.5;
}

void fragment() {
	float dist = length(VERTEX);
	float amp = mix(1.0, 0.06, mirror) * (1.0 - smoothstep(20.0, 320.0, dist) * 0.93);
	float w0 = wave(wp.xz);
	float dx = (wave(wp.xz + vec2(2.4, 0.0)) - w0) * 0.55;
	float dz = (wave(wp.xz + vec2(0.0, 2.4)) - w0) * 0.55;
	vec3 nw = normalize(vec3(-dx * 3.2 * amp, 1.0, -dz * 3.2 * amp));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float crest = smoothstep(0.95, 1.25, w0) * (1.0 - smoothstep(120.0, 600.0, dist));
	vec3 c = mix(deep, shallow, clamp(shore * 0.95 + (w0 - 0.75) * 0.16, 0.0, 1.0));
	c = mix(c, shallow * 1.15, crest * 0.22 * (1.0 - mirror));
	c = mix(c, sky_col, fr * mix(0.62, 0.35, mirror));
	// espuma que respira perto da areia
	float fo = smoothstep(0.80, 0.98, shore + (w0 - 0.75) * 0.5 + sin(TIME * 0.8 + wp.x * 0.05) * 0.03);
	c = mix(c, vec3(0.95, 1.0, 1.0), fo * 0.28 * (1.0 - mirror));
	ALBEDO = c;
	METALLIC = mix(0.0, 0.75, mirror);
	SPECULAR = 0.6;
	ROUGHNESS = mix(0.16, 0.05, mirror);
	float glit = smoothstep(0.80, 0.86, texture(noise_tex, wp.xz * 0.030 + TIME * 0.012).b * 0.6 + texture(noise_tex, wp.xz * 0.023 - TIME * 0.015).b * 0.4);
	EMISSION = c * 0.10 + spark_col * glit * 0.9 * (1.0 - smoothstep(30.0, 150.0, dist)) * (1.0 - mirror);
}
