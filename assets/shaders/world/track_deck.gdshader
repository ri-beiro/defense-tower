shader_type spatial;
// Deque premium: material escuro de pista (grão, placas de tons diferentes, juntas chanfradas,
// marcas de propulsor) que reflete o céu do mundo; zebra nas curvas, borda de LED nas retas,
// setas de curva pintadas no deque e um desenho central diferente por tipo de mundo.
// Linhas em SDF com fwidth(): nítidas em qualquer distância.
// COLOR.r = força da curva (0..1) · COLOR.g = lado da curva (0 esquerda, 1 direita)
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 road_a : source_color = vec3(0.23, 0.3, 0.58);
uniform vec3 road_b : source_color = vec3(0.2, 0.26, 0.5);
uniform vec3 line_col : source_color = vec3(1.0);
uniform vec3 edge_col : source_color = vec3(0.3, 0.9, 1.0);
uniform vec3 hot_col : source_color = vec3(1.0, 0.3, 0.3);
uniform float road_width = 18.2;
uniform float lane_w = 3.4;
uniform float lanes = 5.0;
uniform float wet = 0.0;             // 1 = chuva (poças que refletem)
uniform float snow = 0.0;            // neve acumulada nas bordas
uniform int motif = 0;               // desenho central: 0 seta 1 onda 2 hexágono 3 losango 4 friso 5 engrenagem

float aa(float d, float w) {
	float fw = max(fwidth(d), 1e-4) * 1.1;
	return 1.0 - smoothstep(w - fw, w + fw, abs(d));
}

float aaw(float d, float w, float fw) {
	fw = max(fw, 1e-4) * 1.1;
	return (1.0 - smoothstep(w - fw, w + fw, abs(d))) * min(1.0, w * 2.0 / fw);
}

float below(float d) {      // 1 onde d < 0, borda suave
	float fw = max(fwidth(d), 1e-4) * 1.1;
	return 1.0 - smoothstep(-fw, fw, d);
}

float hexd(vec2 p) {
	p = abs(p);
	return max(p.x * 0.866 + p.y * 0.5, p.y);
}

void fragment() {
	float lat = (UV.x - 0.5) * road_width;
	float along = UV.y;
	float alat = abs(lat);
	float half_road = lane_w * lanes * 0.5;
	float corner = COLOR.r;
	float dir = COLOR.g * 2.0 - 1.0;                   // +1 curva à direita
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(14.0, 90.0, dist);
	float inner = below(alat - (half_road - 0.62));    // área de rolagem

	vec4 n1 = texture(noise_tex, vec2(lat, along) * 0.021);
	vec4 n2 = texture(noise_tex, vec2(lat, along) * vec2(0.31, 0.27));
	vec4 st = texture(noise_tex, vec2(lat * 0.16, along * 0.0045));

	// placas de 12 m com junta desencontrada em três colunas
	float colx = floor((lat + half_road) / (road_width / 3.0));
	float zz = along + colx * 4.0;
	float pid = floor(zz / 12.0) + colx * 7.0;
	float tone = fract(sin(pid * 12.9898) * 43758.5);
	vec3 col = mix(road_a, road_b, tone);
	col *= 0.90 + 0.20 * n1.r;
	col *= 1.0 + (n2.b - 0.5) * 0.22 * near;           // grão

	// marcas de propulsor: faixas longas mais escuras no meio das trajetórias
	float wear = smoothstep(0.52, 0.85, st.a) * inner;
	col *= 1.0 - wear * 0.26;

	// juntas: sulco e filete de luz
	float sz = fract(zz / 12.0) * 12.0;
	float jx = (fract((lat + half_road) / (road_width / 3.0)) - 0.5) * (road_width / 3.0);
	float fa = fwidth(along);
	float fl = fwidth(lat);
	float seam = max(aaw(sz - 0.05, 0.045, fa), aaw(abs(jx) - road_width / 6.0, 0.035, fl));
	float bev = aaw(sz - 0.15, 0.03, fa);
	col *= 1.0 - seam * 0.5 * inner;
	col += vec3(0.045) * bev * near * inner;
	// parafusos nos cantos das placas
	vec2 bolt = vec2(abs(jx) - road_width / 6.0 + 0.35, min(sz, 12.0 - sz) - 0.4);
	col *= 1.0 - below(length(bolt) - 0.09) * 0.45 * near * inner;

	vec3 emi = vec3(0.0);

	// desenho central (a cada 60 m)
	float my = mod(along, 60.0) - 30.0;
	float md = 0.0;
	if (motif == 0) {
		for (int i = 0; i < 3; i++) {
			float yy = my + float(i) * 2.6;
			md = max(md, aa(yy + abs(lat) * 0.72, 0.42) * below(abs(lat) - 2.5));
		}
	} else if (motif == 1) {
		md = aa(lat - sin(my * 0.42) * 1.5, 0.22) * below(abs(my) - 12.0);
		md = max(md, aa(lat + sin(my * 0.42) * 1.5, 0.12) * below(abs(my) - 12.0));
	} else if (motif == 2) {
		float h = hexd(vec2(lat, my));
		md = max(aa(h - 3.6, 0.16), max(aa(h - 2.5, 0.34), below(h - 0.9)));
	} else if (motif == 3) {
		float h = abs(lat) * 1.5 + abs(my) * 0.62;
		md = max(aa(h - 4.4, 0.22), max(aa(h - 3.1, 0.10), below(h - 1.3)));
	} else if (motif == 4) {
		float b = below(abs(my) - 5.0);
		md = max(aa(fract(my * 0.4) - 0.5, 0.16) * below(abs(lat) - 2.2), aa(abs(lat) - 2.7, 0.1)) * b;
	} else {
		float r = length(vec2(lat, my));
		float tooth = smoothstep(-0.2, 0.2, cos(atan(lat, my) * 12.0)) * 0.42;
		md = max(aa(r - 2.7 - tooth * 0.5, 0.30 + tooth * 0.4), aa(r - 1.35, 0.13));
	}
	col = mix(col, line_col, md * inner * 0.30 * (1.0 - corner));

	// setas de curva pintadas: chevrons grandes apontando para dentro, acendendo em onda
	float cs = lat * dir;
	float cz = mod(along, 9.0) - 4.5;
	float chev = aa(cs * 0.9 - 1.0 + abs(cz) * 1.05, 0.62) * below(abs(cz) - 2.6);
	float wave = smoothstep(0.55, 1.0, fract(along / 54.0 - TIME * 1.25));
	float cm = chev * smoothstep(0.35, 0.8, corner) * inner;
	col = mix(col, hot_col, cm * (0.30 + 0.45 * wave));
	emi += hot_col * cm * wave * 0.55;

	// divisórias
	float div_x = (fract(lat / lane_w + 0.5 * (1.0 - mod(lanes, 2.0))) - 0.5) * lane_w;
	float dz = mod(along, 9.0) - 2.4;
	float cap = length(vec2(div_x, max(abs(dz) - 2.0, 0.0)));
	float dash = aaw(cap, 0.10, max(fl, 0.3 * fa)) * below(alat - (half_road - 1.2));
	// linha contínua + borda
	float el = aa(alat - (half_road - 0.78), 0.085);
	float ln = max(dash * 0.82, el);
	col = mix(col, line_col, ln * 0.92);
	emi += line_col * ln * 0.12;

	// faixa externa: LED correndo nas retas, zebra nas curvas
	float outer = 1.0 - inner;
	float kz = fract(along / 3.0);
	float kfw = fwidth(along / 3.0);
	float kb = smoothstep(0.5 - kfw, 0.5 + kfw, kz) - smoothstep(1.0 - kfw, 1.0, kz);
	kb = mix(kb, 0.5, smoothstep(0.35, 0.8, kfw));
	vec3 kerb = mix(vec3(0.94), hot_col, kb);
	float ph = fract((along - TIME * 46.0) / 30.0);
	float pulse = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(0.06, 0.4, ph));
	float dots = below(abs(fract(along / 1.5) - 0.5) - 0.34);
	dots = mix(dots, 0.7, smoothstep(0.3, 0.8, fwidth(along / 1.5)));
	float led = aa(alat - (half_road - 0.22), 0.13) * dots;
	vec3 strip = mix(road_b * 0.55, edge_col, led);
	float kk = smoothstep(0.12, 0.3, corner);
	col = mix(col, mix(strip, kerb, kk), outer);
	emi += edge_col * led * outer * (1.0 - kk) * (0.9 + pulse * 1.8);
	emi += kerb * outer * kk * 0.10;

	float rough = 0.46 + 0.20 * n2.b * near - wear * 0.10;
	float spec = 0.42;
	if (wet > 0.0) {
		float pud = smoothstep(0.36, 0.74, n1.a * 0.7 + n1.r * 0.3) * wet;
		col *= 1.0 - 0.38 * wet * (0.35 + 0.65 * pud);
		rough = mix(rough * 0.75, 0.24, pud);
		spec = mix(0.45, 0.62, pud);
		float rr = texture(noise_tex, vec2(lat, along) * 0.10 + vec2(TIME * 0.05, TIME * 0.09)).a;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((rr - 0.5) * 0.05 * near, 0.0, (rr - 0.5) * 0.05 * near, 0.0)).xyz);
	}
	if (snow > 0.0) {
		float sn = smoothstep(half_road - 1.3, half_road + 0.9, alat + (n1.r - 0.5) * 3.4 + (n2.b - 0.5) * 0.7);
		col = mix(col, vec3(0.93, 0.97, 1.0), sn * snow * 0.88);
		emi *= 1.0 - sn * snow * 0.5;
		rough = mix(rough, 0.9, sn * snow);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = spec;
	METALLIC = 0.06;
	EMISSION = emi;
}
