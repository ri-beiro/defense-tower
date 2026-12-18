shader_type spatial;
render_mode diffuse_toon, specular_toon;
// Piso do hangar: placas de aço com juntas, desgaste leve, faixa zebrada amarela/preta em volta
// do elevador e linhas de guia pintadas.
uniform vec4 plate : source_color = vec4(0.23, 0.26, 0.36, 1.0);
uniform vec4 plate2 : source_color = vec4(0.27, 0.3, 0.41, 1.0);
uniform vec4 seam : source_color = vec4(0.1, 0.11, 0.17, 1.0);
uniform vec4 hazard_a : source_color = vec4(1.0, 0.78, 0.16, 1.0);
uniform vec4 hazard_b : source_color = vec4(0.08, 0.08, 0.1, 1.0);
uniform vec4 paint : source_color = vec4(0.2, 0.85, 1.0, 1.0);
uniform float ring_in = 4.1;
uniform float ring_out = 4.7;
varying vec3 wpos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = VERTEX;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 cell = floor(p / 3.0);
	vec2 f = fract(p / 3.0);
	float h = hash(cell);
	vec3 col = mix(plate.rgb, plate2.rgb, h * 0.8);
	// rebites nos cantos
	vec2 q = abs(f - 0.5);
	float rivet = smoothstep(0.035, 0.02, length(q - vec2(0.42)));
	col = mix(col, plate2.rgb * 1.25, rivet);
	// juntas
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	col = mix(seam.rgb, col, smoothstep(0.006, 0.02, e));
	// sujeira suave
	col *= 0.9 + 0.1 * hash(floor(p * 2.0));
	float r = length(p);
	// faixa zebrada em volta do elevador
	if (r > ring_in && r < ring_out) {
		float a = atan(p.y, p.x);
		float stripe = step(0.5, fract(a * 9.0 / 3.14159 + r * 0.4));
		col = mix(hazard_b.rgb, hazard_a.rgb, stripe);
	}
	// linhas de guia (cruz) e círculo externo
	float lx = smoothstep(0.09, 0.05, abs(p.x)) * step(ring_out + 0.6, abs(p.y)) * step(abs(p.y), 15.0);
	float lz = smoothstep(0.09, 0.05, abs(p.y)) * step(ring_out + 0.6, abs(p.x)) * step(abs(p.x), 15.0);
	float circ = smoothstep(0.08, 0.03, abs(r - 7.0));
	float dash = step(0.35, fract(atan(p.y, p.x) * 12.0 / 3.14159));
	col = mix(col, paint.rgb * 0.9, max(max(lx, lz) * 0.8, circ * dash * 0.7));
	ALBEDO = col;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
}
