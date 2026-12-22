shader_type spatial;
// Tudo que é sólido no hangar (salão, móveis, equipe). Cor do vértice em sRGB; UV2.x = brilho
// próprio; alfa da cor = material: 1 pintura acetinada · 0,75 metal · 0,5 tecido/borracha ·
// 0,25 parede de painéis (UV em metros). near_fade: some com suavidade quando chega perto demais
// da câmera, para ninguém tampar a nave.
render_mode specular_schlick_ggx, cull_back;

uniform float near_fade = 0.0;
uniform float ground_ao = 1.0;
uniform vec3 rim_col : source_color = vec3(0.55, 0.75, 1.0);
uniform vec3 power_col : source_color = vec3(1.0);
uniform float power = 0.0;             // pulso de energia nas luzes (fusão / equipar)

varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (near_fade > 0.0) {
		float f = smoothstep(near_fade, near_fade * 1.25, -VERTEX.z);
		float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (f < 0.995 && n >= f) discard;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float k = COLOR.a;
	float rough = 0.36;
	float spec = 0.5;
	float metal = 0.0;
	vec3 e = c * UV2.x * 2.0;
	if (k < 0.35) {
		// parede: placas grandes com vinco macio e leve variação de tom
		vec2 g = UV / vec2(2.05, 1.7);
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 f = abs(fract(g) - 0.5);
		vec2 fw = max(fwidth(g), vec2(0.0001));
		float gap = max(smoothstep(0.486 - fw.x, 0.492 + fw.x, f.x), smoothstep(0.482 - fw.y, 0.49 + fw.y, f.y));
		float lip = max(smoothstep(0.44, 0.482, f.x), smoothstep(0.43, 0.478, f.y));
		c *= 0.92 + 0.16 * hash(floor(g));
		c *= 1.0 + 0.22 * lip * (1.0 - gap);
		c *= 1.0 - 0.55 * gap;
		rough = 0.5;
		spec = 0.35;
	} else if (k < 0.62) {
		rough = 0.85;
		spec = 0.2;
	} else if (k < 0.88) {
		metal = 0.7;
		rough = 0.28;
	}
	c *= mix(1.0, 0.5 + 0.5 * smoothstep(0.0, 1.6, wp.y), ground_ao);
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	e += pow(rim_col, vec3(1.0)) * fr * (0.05 + 0.10 * c);
	e = mix(e, power_col * UV2.x * 3.2, power * step(0.01, UV2.x));
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = e;
}
