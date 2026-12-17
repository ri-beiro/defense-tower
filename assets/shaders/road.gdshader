shader_type spatial;
// Asfalto com faixas pintadas: bordas contínuas, divisórias tracejadas e marcas de borracha.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt : source_color, filter_linear_mipmap, repeat_enable;
uniform float road_width = 11.7;
uniform float lane_w = 3.5;
uniform vec3 line_color : source_color = vec3(0.93, 0.93, 0.9);
uniform float wet = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(asphalt, wpos.xz * 0.11).rgb;
	vec3 a2 = texture(asphalt, wpos.xz * 0.013).rgb;
	a = mix(a, a * (0.75 + a2), 0.5);
	float lat = (UV.x - 0.5) * road_width;
	float along = UV.y;
	float alat = abs(lat);
	float half_road = lane_w * 1.5;
	float edge = smoothstep(half_road - 0.05, half_road, alat) * (1.0 - smoothstep(half_road + 0.25, half_road + 0.3, alat));
	float dash = (1.0 - smoothstep(0.07, 0.1, abs(alat - lane_w * 0.5))) * step(fract(along / 9.0), 0.42);
	// borracha escura no centro de cada faixa (trajetória dos carros)
	float lane_c = lat - lane_w * round(lat / lane_w);
	float rubber = exp(-lane_c * lane_c * 1.2) * 0.2 * (1.0 - smoothstep(half_road - 0.6, half_road, alat));
	vec3 col = a * (1.0 - rubber);
	float paint = max(edge, dash);
	col = mix(col, line_color * (0.85 + 0.15 * a.r * 3.0), paint);
	// faixa externa (além da linha) um pouco mais clara/poeirenta
	col = mix(col, col * 1.15 + vec3(0.02), smoothstep(half_road + 0.35, half_road + 0.5, alat));
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.82, 0.55, paint), 0.18, wet);
	METALLIC = 0.0;
	SPECULAR = 0.35 + wet * 0.4;
}
