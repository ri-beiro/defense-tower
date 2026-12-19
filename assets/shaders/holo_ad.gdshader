shader_type spatial;
// Painéis de patrocinadores (marcas fictícias): arte do atlas com cantos arredondados, moldura
// luminosa, brilho que varre o painel de tempos em tempos e linhas de varredura bem sutis.
// UV = recorte no atlas; UV2 = coordenada local 0..1 do painel; COLOR.r = fase do painel.
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 frame_col : source_color = vec3(0.4, 0.9, 1.0);
uniform vec2 size = vec2(9.0, 2.25);

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV2 - 0.5) * size;
	float fw = fwidth(p.x) * 1.2;
	float box = sd_round_box(p, size * 0.5, 0.45);
	if (box > 0.0) {
		discard;
	}
	vec4 tx = texture(atlas, UV);
	// fundo de vidro escuro com leve gradiente; arte por cima conforme o alfa do atlas
	vec3 glass = mix(vec3(0.02, 0.03, 0.08), frame_col * 0.18, UV2.y);
	vec3 art = mix(glass, tx.rgb, tx.a);
	// varredura de brilho diagonal (a cada ~5 s; COLOR.r desloca cada painel)
	float seed = COLOR.r;
	float sweep_x = fract(TIME * 0.2 + UV2.y * 0.15 + seed) * 3.0 - 1.0;
	float sweep = exp(-pow((UV2.x - sweep_x) * 9.0, 2.0)) * 0.45;
	float scan = 0.96 + 0.04 * sin(UV2.y * 160.0 - TIME * 6.0);
	vec3 col = art * scan + vec3(1.0) * sweep;
	// moldura: faixa luminosa de 0,12 m + filete interno escuro (profundidade)
	float rim = 1.0 - smoothstep(0.12 - fw, 0.12 + fw, -box);
	float inner = 1.0 - smoothstep(0.03 - fw, 0.03 + fw, abs(box + 0.17));
	col = mix(col, col * 0.35, inner);
	col = mix(col, frame_col * 1.4, rim);
	ALBEDO = col;
}
