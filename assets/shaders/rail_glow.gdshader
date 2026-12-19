shader_type spatial;
// Faixa de luz no topo dos trilhos: brilho suave nas bordas da fita (sem aresta dura) e pulsos
// de energia correndo no sentido da corrida. UV.x = largura, UV.y = metros * 0.1.
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec3 glow_col : source_color = vec3(0.4, 0.95, 1.0);
uniform float flow_speed = 38.0;

void fragment() {
	float across = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0);
	float along = UV.y * 10.0;
	float ph = fract((along - TIME * flow_speed) / 22.0);
	float pulse = smoothstep(0.0, 0.08, ph) * (1.0 - smoothstep(0.08, 0.35, ph));
	ALBEDO = glow_col * across * (0.85 + pulse * 1.4);
}
