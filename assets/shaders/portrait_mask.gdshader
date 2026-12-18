shader_type canvas_item;
// Recorta o retrato num retângulo de cantos arredondados (coordenadas locais do Control).
uniform vec2 rect_pos = vec2(3.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 12.0;
uniform float dim = 0.0;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 h = rect_size * 0.5;
	vec2 q = abs(local_pos - rect_pos - h) - (h - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = 1.0 - smoothstep(-1.0, 0.5, d);
	vec3 c = COLOR.rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(g) * 0.55, dim);
	COLOR = vec4(c, COLOR.a * a);
}
