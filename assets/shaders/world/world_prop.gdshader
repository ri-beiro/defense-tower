shader_type spatial;
// Construções, plantas, rochas e cristais dos mundos. Cor do vértice; UV2.x = brilho próprio;
// UV2.y = tipo: 1 janelas acesas (UV em metros), 2 cristal, 3 folhagem que balança, 4 rocha.
// Luz suave que envolve, base escurecida (contato com o chão) e contorno de luz do céu.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 light_col : source_color = vec3(1.0, 0.82, 0.5);
uniform vec3 rim_col : source_color = vec3(1.0);
uniform float night = 0.5;             // 0 dia … 1 noite (quanto as janelas brilham)
uniform float strata = 0.0;
uniform vec2 win = vec2(2.6, 3.4);     // vão de cada janela (m)

varying vec3 lp;
varying vec3 wp;
varying float seed;
varying vec3 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void vertex() {
	lp = VERTEX;
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(dot(o.xz, vec2(0.137, 0.291)));
	tint = vec3(1.0);
	if (UV2.y > 2.5 && UV2.y < 3.5) {
		float s = sin(TIME * 1.3 + o.x * 0.07 + o.z * 0.05 + VERTEX.y * 0.15) + 0.5 * sin(TIME * 2.9 + VERTEX.x * 0.8 + o.z);
		VERTEX.xz += vec2(0.7, 0.45) * s * 0.016 * max(VERTEX.y, 0.0);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb * (0.93 + 0.14 * seed);
	float kind = UV2.y;
	float rough = 0.62;
	vec3 e = vec3(0.0);
	float spec = 0.35;
	if (kind > 3.5) {
		vec4 n = texture(noise_tex, vec2(wp.x + wp.z * 0.7, wp.y * 1.4) * 0.024);
		vec4 n2 = texture(noise_tex, vec2(wp.x - wp.z, wp.y) * 0.09);
		c *= 0.80 + 0.26 * n.r + 0.16 * n2.b;
		if (strata > 0.0) {
			float b = sin(wp.y * 0.62 + n.r * 5.0) * 0.5 + sin(wp.y * 1.7 + n.a * 4.0) * 0.3;
			c *= 1.0 + b * 0.22 * strata;
		}
		rough = 0.95;
		spec = 0.1;
	} else if (kind > 2.5) {
		c *= 0.86 + 0.28 * smoothstep(0.0, 14.0, lp.y);
		rough = 0.9;
		spec = 0.1;
		e = c * 0.05;
	} else if (kind > 1.5) {
		float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
		float w = pow(0.5 + 0.5 * sin(wp.y * 0.16 + wp.x * 0.03 - TIME * 1.5 + seed * 20.0), 5.0);
		c = pow(c, vec3(1.35));
		e = c * (UV2.x * (0.35 + 1.1 * w) + fr * 0.35);
		c = mix(c, vec3(1.0), fr * 0.10) * 0.85;
		rough = 0.12;
		spec = 0.7;
	} else {
		e = c * UV2.x * 2.1;
		if (kind > 0.5) {
			vec2 g = UV / win;
			vec2 id = floor(g) + floor(seed * 90.0);
			vec2 f = abs(fract(g) - 0.5);
			vec2 fw = fwidth(g);
			float px = max(fw.x, fw.y);
			float m = (1.0 - smoothstep(0.30 - fw.x, 0.30 + fw.x, f.x)) * (1.0 - smoothstep(0.27 - fw.y, 0.27 + fw.y, f.y));
			float on = step(0.42 - 0.12 * night, hash(id));
			on *= 0.75 + 0.25 * sin(TIME * (0.3 + hash(id + 3.0)) + hash(id) * 40.0);
			float far = smoothstep(0.35, 0.9, px);           // longe vira média (sem cintilar)
			float lit = mix(m * on, 0.17, far);
			float glass = mix(m, 0.32, far);
			vec3 wc = mix(light_col, vec3(0.75, 0.92, 1.0), step(0.78, hash(id + 7.0)) * 0.8);
			c = mix(c, mix(rim_col * 0.14 + vec3(0.03, 0.04, 0.07), wc, lit * (0.15 + 0.6 * night)), glass * 0.9);
			e += wc * lit * (0.10 + 1.35 * night);
			rough = mix(rough, 0.18, glass);
			spec = mix(spec, 0.7, glass);
		}
	}
	// base mais escura: assenta no chão
	c *= 0.62 + 0.38 * smoothstep(-1.0, 7.0, lp.y);
	ALBEDO = c * 0.80;
	EMISSION = e;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = 0.14;
	RIM_TINT = 0.55;
}
