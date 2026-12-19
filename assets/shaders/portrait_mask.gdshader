shader_type canvas_item;
// Recorta o retrato num retângulo de cantos arredondados (coordenadas locais do Control), escurece
// a base com um degradê na cor da raridade (leitura de carta) e, opcionalmente, passa um brilho
// diagonal de tempos em tempos (retratos raros e o retrato em destaque).
uniform vec2 rect_pos = vec2(3.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 12.0;
uniform float dim = 0.0;
uniform vec4 tint : source_color = vec4(0.6, 0.6, 0.7, 1.0);
uniform float base_shade = 0.35;
uniform float shine = 0.0;
uniform float phase = 0.0;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 h = rect_size * 0.5;
	vec2 q = abs(local_pos - rect_pos - h) - (h - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = 1.0 - smoothstep(-1.0, 0.5, d);
	vec2 uv = (local_pos - rect_pos) / rect_size;
	vec3 c = COLOR.rgb;
	// degradê na base: escurece e puxa para a cor da raridade
	float b = smoothstep(0.62, 1.0, uv.y) * base_shade;
	c = mix(c, c * 0.45 + tint.rgb * 0.25, b);
	// brilho diagonal (a cada ~4,5 s)
	float sx = fract(TIME * 0.22 + phase) * 3.0 - 1.0;
	float band = exp(-pow((uv.x + uv.y * 0.45 - sx) * 7.0, 2.0));
	c += vec3(1.0) * band * 0.28 * shine;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(g) * 0.55, dim);
	COLOR = vec4(c, COLOR.a * a);
}
