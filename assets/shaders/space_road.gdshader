shader_type spatial;
// Deque da pista espacial: painéis com emendas chanfradas, ranhuras longitudinais finas (sensação
// de velocidade), setas suaves no centro das faixas, divisórias tracejadas com pontas arredondadas e
// bordas luminosas com pulsos de energia correndo no sentido da corrida. Todas as linhas usam
// fwidth() para borda suave (sem serrilhado/pixel em qualquer distância).
render_mode diffuse_toon, specular_toon;

uniform vec3 road_a : source_color = vec3(0.23, 0.3, 0.58);
uniform vec3 road_b : source_color = vec3(0.2, 0.26, 0.5);
uniform vec3 line_col : source_color = vec3(0.85, 0.96, 1.0);
uniform vec3 edge_col : source_color = vec3(0.3, 0.9, 1.0);
uniform float road_width = 18.2;
uniform float lane_w = 3.4;
uniform float lanes = 5.0;
uniform float glow = 1.0;
uniform float flow_speed = 38.0;   // m/s dos pulsos de energia nas bordas

// linha suave: 1 dentro de |d| < w, borda com largura de 1,2 px
float aa_line(float d, float w) {
	float fw = max(fwidth(d), 1e-4) * 1.2;
	return 1.0 - smoothstep(w - fw, w + fw, abs(d));
}

void fragment() {
	float lat = (UV.x - 0.5) * road_width;
	float along = UV.y;
	float alat = abs(lat);
	float half_road = lane_w * lanes * 0.5;
	float inside = 1.0 - smoothstep(half_road - 0.25, half_road - 0.15, alat);

	// painéis: xadrez bem sutil (6 m x 1 faixa)
	float px = floor((lat + half_road) / lane_w);
	float pz = floor(along / 6.0);
	vec3 col = mix(road_a, road_b, mod(px + pz, 2.0) * 0.7);
	// gradiente lateral leve: centro um pouco mais claro (volume)
	col *= 1.0 + 0.06 * (1.0 - alat / half_road);

	// emendas entre painéis: sulco escuro + filete de luz logo depois (chanfro)
	float sz = fract(along / 6.0) * 6.0;
	float seam = aa_line(sz - 0.06, 0.05) + aa_line(sz - 5.98, 0.03);
	float bevel = aa_line(sz - 0.16, 0.035);
	col *= 1.0 - seam * 0.32 * inside;
	col += line_col * bevel * 0.05 * inside;

	// ranhuras longitudinais finas (textura "riscada" de pista de corrida)
	float gr = (fract(lat / 0.42) - 0.5) * 0.42;
	col *= 1.0 - aa_line(gr, 0.018) * 0.07 * inside;

	// setas suaves no centro de cada faixa (duas, a cada 48 m)
	float lane_c = lat - lane_w * round(lat / lane_w);
	float y = mod(along, 48.0) - 24.0;
	float ch = 0.0;
	for (int i = 0; i < 2; i++) {
		float yy = y + float(i) * 1.7;
		float arm = yy + abs(lane_c) * 0.8;
		ch = max(ch, aa_line(arm, 0.17) * step(abs(lane_c), 1.1) * step(abs(yy), 2.3));
	}
	col = mix(col, line_col, ch * inside * 0.22);

	// divisórias: traços de 3,6 m com pontas arredondadas (cápsulas) a cada 8 m
	float div_x = (fract(lat / lane_w + 0.5 * (1.0 - mod(lanes, 2.0))) - 0.5) * lane_w;
	float dz = mod(along, 8.0) - 2.0;
	float cap = length(vec2(div_x, max(abs(dz) - 1.8, 0.0)));
	float dash = aa_line(cap, 0.11) * step(alat, half_road - 1.0);

	// linha contínua perto da borda + pulsos correndo no sentido da corrida
	float edge_line = aa_line(alat - (half_road - 0.45), 0.08);
	float pulse_ph = fract((along - TIME * flow_speed) / 22.0);
	float pulse = smoothstep(0.0, 0.08, pulse_ph) * (1.0 - smoothstep(0.08, 0.35, pulse_ph));
	float edge = 1.0 - inside;

	col = mix(col, line_col, max(dash * 0.9, edge_line * 0.9));
	col = mix(col, edge_col, edge);
	ALBEDO = col;
	ROUGHNESS = 0.35;
	SPECULAR = 0.45;
	RIM = 0.15;
	RIM_TINT = 0.6;
	EMISSION = (line_col * (dash * 0.3 + edge_line * (0.35 + pulse * 0.9)) + edge_col * edge * (0.5 + pulse * 0.8)) * glow;
}
