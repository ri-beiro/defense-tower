shader_type spatial;
// Casca de vidro dos túneis: quase invisível de frente, clara na borda, com frisos de luz passando.
// UV = (0..1 no arco, metros ao longo)
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec3 col : source_color = vec3(0.6, 0.9, 1.0);
uniform vec3 edge_col : source_color = vec3(0.3, 0.9, 1.0);

void fragment() {
	float fr = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float gx = abs(fract(UV.x * 8.0) - 0.5);
	float line = smoothstep(0.485 - fwidth(UV.x * 8.0), 0.49, gx);
	float ph = fract(UV.y / 40.0 - TIME * 1.1);
	float band = smoothstep(0.0, 0.05, ph) * (1.0 - smoothstep(0.05, 0.25, ph));
	float streak = smoothstep(0.10, 0.0, abs(UV.x - 0.30)) * 0.16 + smoothstep(0.03, 0.0, abs(UV.x - 0.38)) * 0.20;
	ALBEDO = mix(col, edge_col, clamp(line + band, 0.0, 1.0)) * (0.9 + band * 1.2);
	ALPHA = clamp(0.05 + fr * 0.26 + line * 0.35 + band * 0.12 + streak, 0.0, 0.85);
}
