shader_type spatial;
// Pilares de luz nas laterais das retas (ritmo de velocidade): corpo escuro arredondado com núcleo
// luminoso; uma onda de luz percorre os pilares no sentido da corrida.
// INSTANCE_CUSTOM.r = distância na pista (m).
render_mode diffuse_toon, specular_toon;

uniform vec3 body_col : source_color = vec3(0.1, 0.12, 0.25);
uniform vec3 glow_col : source_color = vec3(0.4, 0.95, 1.0);
uniform float wave_len = 120.0;
uniform float wave_speed = 0.9;

varying float dist;
varying float band;

void vertex() {
	dist = INSTANCE_CUSTOM.r;
	// faixa luminosa no terço central (cápsula: VERTEX.y -1.2..1.2)
	band = smoothstep(-0.75, -0.6, VERTEX.y) * (1.0 - smoothstep(0.75, 0.9, VERTEX.y));
}

void fragment() {
	float ph = fract(dist / wave_len - TIME * wave_speed);
	float wave = exp(-(1.0 - ph) * 7.0);   // cabeça na frente, rastro para trás
	ALBEDO = mix(body_col, glow_col, band * 0.7);
	ROUGHNESS = 0.3;
	RIM = 0.4;
	RIM_TINT = 0.5;
	EMISSION = glow_col * band * (0.5 + wave * 2.4);
}
