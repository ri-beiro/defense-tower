shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Campo de força do portão do hangar: brilho nas bordas, ondas descendo e hexágonos sutis.
uniform vec4 col : source_color = vec4(0.25, 0.75, 1.0, 1.0);
uniform float strength = 0.55;

void fragment() {
	vec2 uv = UV;
	float edge = pow(max(abs(uv.x - 0.5), abs(uv.y - 0.5)) * 2.0, 6.0);
	float wave = 0.5 + 0.5 * sin(uv.y * 40.0 + TIME * 3.0);
	vec2 g = uv * vec2(28.0, 14.0);
	g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.5;
	vec2 f = abs(fract(g) - 0.5);
	float hex = smoothstep(0.42, 0.48, max(f.x * 1.15 + f.y * 0.6, f.y * 1.2));
	float a = (0.05 + edge * 0.6 + wave * 0.04 + hex * 0.08) * strength;
	ALBEDO = col.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
