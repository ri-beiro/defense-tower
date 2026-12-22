shader_type spatial;
// Barreiras e casco da pista. UV = (metros no perfil, metros ao longo). UV2.x = tipo da faixa:
// 0 liso · 1 parede interna (painéis com friso e cor alternada) · 2 LED · 3 casco externo (nervuras).
// COLOR = cor base; COLOR.a = força da curva (0..1)
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 edge_col : source_color = vec3(0.3, 0.9, 1.0);
uniform vec3 hot_col : source_color = vec3(1.0, 0.3, 0.3);
uniform vec3 rail_col : source_color = vec3(1.0);
uniform float panel = 6.0;

void fragment() {
	float z = UV.y;
	float kind = UV2.x;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(20.0, 120.0, dist);
	vec4 n = texture(noise_tex, vec2(z * 0.05, UV.x * 0.12));
	vec3 c = COLOR.rgb;
	vec3 e = vec3(0.0);
	float rough = 0.42;
	float fw = fwidth(z);
	float curve = COLOR.a;
	if (kind > 0.5 && kind < 1.5) {
		float t = fract(z / panel);
		float id = floor(z / panel);
		float hot = step(0.5, fract(id * 0.5));
		float k = smoothstep(0.1, 0.35, curve);
		// nas curvas, painéis cor de destaque alternados; nas retas, um a cada seis
		float sel = mix(step(4.5, mod(id, 6.0)), hot, k);
		c = mix(c, hot_col, sel * 0.92);
		// número de setor em baixo relevo → duas listras inclinadas
		float s = fract((z + UV.x * 1.4) / panel * 1.0);
		float bar = smoothstep(0.40 - fw * 0.2, 0.40 + fw * 0.2, s) - smoothstep(0.45, 0.45 + fw * 0.2, s);
		bar += smoothstep(0.50 - fw * 0.2, 0.50 + fw * 0.2, s) - smoothstep(0.55, 0.55 + fw * 0.2, s);
		c = mix(c, mix(edge_col * 0.8, vec3(1.0), sel), bar * 0.8 * near);
		float j = min(t, 1.0 - t) * panel;
		c *= 1.0 - (1.0 - smoothstep(0.03, 0.03 + fw + 0.02, j)) * 0.65;
		c *= 0.90 + 0.16 * n.r;
		c *= 0.72 + 0.28 * smoothstep(0.0, 0.5, UV.x);
	} else if (kind > 1.5 && kind < 2.5) {
		float ph = fract((z - TIME * 46.0) / 30.0);
		float pulse = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(0.06, 0.4, ph));
		vec3 lc = mix(edge_col, hot_col, smoothstep(0.3, 0.7, curve));
		c = lc;
		e = lc * (1.15 + pulse * 2.0);
	} else if (kind > 2.5) {
		float t = fract(z / 3.0);
		float f2 = fwidth(z / 3.0);
		float rib = smoothstep(0.0, 0.05 + f2, t) * (1.0 - smoothstep(0.20 - f2, 0.24, t));
		rib *= 1.0 - smoothstep(0.2, 0.6, f2);
		c *= 0.84 + 0.42 * rib;
		c *= 0.85 + 0.25 * n.r;
		float lamp = step(0.5, fract(z / 24.0)) * step(fract(z / 24.0), 0.53) * step(0.3, UV.x) * step(UV.x, 0.55);
		e = edge_col * lamp * 1.6;
		rough = 0.55;
	} else {
		c *= 0.95 + 0.08 * n.b * near;
		rough = 0.30;
	}
	ALBEDO = c * 0.80;
	EMISSION = e;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	METALLIC = 0.08;
}
