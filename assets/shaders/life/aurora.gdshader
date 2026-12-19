shader_type spatial;
// Aurora: cortinas de luz ondulando devagar, com raios verticais e degradê verde → magenta.
// UV.x ao longo da cortina, UV.y = 0 embaixo, 1 em cima.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 low_col : source_color = vec3(0.25, 1.0, 0.6);
uniform vec3 high_col : source_color = vec3(0.8, 0.35, 1.0);
uniform float energy = 0.9;

void vertex() {
	VERTEX.x += sin(UV.x * 9.0 + TIME * 0.35) * 18.0 * UV.y;
	VERTEX.z += cos(UV.x * 6.0 - TIME * 0.25) * 22.0;
}

void fragment() {
	float rays = 0.55 + 0.45 * sin(UV.x * 140.0 + sin(UV.x * 11.0 + TIME * 0.8) * 5.0);
	float flow = 0.6 + 0.4 * sin(UV.x * 23.0 - TIME * 1.3);
	float v = smoothstep(0.0, 0.18, UV.y) * pow(1.0 - UV.y, 1.6);
	float ends = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
	vec3 col = mix(low_col, high_col, smoothstep(0.2, 0.9, UV.y));
	ALBEDO = col * rays * flow * v * ends * energy;
}
