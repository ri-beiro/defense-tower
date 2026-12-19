shader_type spatial;
// Anéis da carta de curva: arcos tracejados girando, com bordas suaves e brilho no meio.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 col : source_color = vec3(0.2, 1.0, 0.5);
uniform float alpha = 0.8;
uniform float dashes = 5.0;
uniform float speed = 1.2;

void fragment() {
	float f = fract(UV.x * dashes + TIME * speed);
	float dash = smoothstep(0.0, 0.08, f) * (1.0 - smoothstep(0.55, 0.7, f));
	float head = exp(-(0.55 - min(f, 0.55)) * 9.0);   // ponta do arco mais clara
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = mix(col, vec3(1.0), head * 0.5) * dash * alpha * (0.6 + 0.8 * fr + head * 0.6);
}
