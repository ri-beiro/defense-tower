shader_type canvas_item;
// Tutorial: escurece a tela e deixa um recorte de cantos redondos, com um anel de luz que respira.
uniform vec2 px_size = vec2(720.0, 1280.0);
uniform vec4 hole = vec4(0.0);          // x, y, largura, altura (px); largura 0 = sem recorte
uniform float radius = 26.0;
uniform float dim : hint_range(0.0, 1.0) = 0.74;
uniform vec4 ring : source_color = vec4(1.0, 0.82, 0.23, 1.0);

float rr(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec4 c = vec4(0.008, 0.012, 0.05, dim);
	if (hole.z > 1.0) {
		vec2 p = UV * px_size;
		vec2 h = hole.zw * 0.5;
		float d = rr(p - hole.xy - h, h, min(radius, min(h.x, h.y)));
		float puls = 0.5 + 0.5 * sin(TIME * 4.2);
		c.a *= smoothstep(-1.0, 7.0, d);
		float line = smoothstep(3.6, 1.8, abs(d - 3.0));
		float halo = exp(-max(d - 3.0, 0.0) / mix(9.0, 20.0, puls)) * 0.55 * step(0.0, d);
		float a = clamp(line + halo, 0.0, 1.0);
		c = mix(c, vec4(ring.rgb, 1.0), a);
	}
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}
