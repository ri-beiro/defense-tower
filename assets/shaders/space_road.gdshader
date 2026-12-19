shader_type spatial;
// Deque da pista espacial (cartoon): painéis alternados, juntas, setas de velocidade,
// divisórias tracejadas e bordas luminosas.
render_mode diffuse_toon, specular_toon;

uniform vec3 road_a : source_color = vec3(0.23, 0.3, 0.58);
uniform vec3 road_b : source_color = vec3(0.2, 0.26, 0.5);
uniform vec3 line_col : source_color = vec3(0.85, 0.96, 1.0);
uniform vec3 edge_col : source_color = vec3(0.3, 0.9, 1.0);
uniform float road_width = 11.7;
uniform float lane_w = 3.4;
uniform float lanes = 5.0;
uniform float glow = 1.0;

void fragment() {
	float lat = (UV.x - 0.5) * road_width;
	float along = UV.y;
	float alat = abs(lat);
	float half_road = lane_w * lanes * 0.5;
	// painéis em xadrez suave (6 m x 1 faixa) com juntas escuras
	float px = floor((lat + half_road) / lane_w);
	float pz = floor(along / 6.0);
	vec3 col = mix(road_a, road_b, mod(px + pz, 2.0));
	float sz = abs(fract(along / 6.0) - 0.5) * 6.0;
	col *= 1.0 - smoothstep(2.88, 2.96, sz) * 0.3;
	// setas de velocidade em cada faixa (a cada 48 m, duas setas)
	float lane_c = lat - lane_w * round(lat / lane_w);
	float y = mod(along, 48.0) - 24.0;
	float inl = step(abs(lane_c), 1.15) * (1.0 - step(half_road, alat));
	float ch = 0.0;
	for (int i = 0; i < 2; i++) {
		float yy = y + float(i) * 1.6;
		ch = max(ch, (1.0 - smoothstep(0.28, 0.42, abs(yy + abs(lane_c) * 0.85))) * step(abs(yy), 2.2));
	}
	col = mix(col, line_col, ch * inl * 0.28);
	// divisórias tracejadas entre as faixas (só dentro do asfalto) e bordas contínuas
	float div_d = abs(fract(lat / lane_w + 0.5 * (1.0 - mod(lanes, 2.0))) - 0.5) * lane_w;
	float dash = (1.0 - smoothstep(0.08, 0.14, div_d)) * step(fract(along / 8.0), 0.5) * step(alat, half_road - 1.0);
	float edge = smoothstep(half_road - 0.2, half_road - 0.1, alat);
	float edge_line = (1.0 - smoothstep(0.06, 0.12, abs(alat - (half_road - 0.4))));
	col = mix(col, line_col, max(dash, edge_line * 0.9));
	col = mix(col, edge_col, edge);
	ALBEDO = col;
	ROUGHNESS = 0.4;
	SPECULAR = 0.4;
	EMISSION = (line_col * max(dash, edge_line) * 0.3 + edge_col * edge * 0.55) * glow;
}
