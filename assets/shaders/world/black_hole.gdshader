shader_type spatial;
// Buraco negro: horizonte escuro, anel de fótons, disco de matéria que gira (com o lado que vem
// na nossa direção mais claro) e a imagem do disco dobrada por cima, como na física.
render_mode unshaded, fog_disabled, blend_premul_alpha, depth_draw_never, cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.75, 0.45);
uniform vec3 cool : source_color = vec3(0.75, 0.3, 1.0);
uniform float tilt = 0.20;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

vec4 disc(vec2 p, float r0, float r1) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = (r - r0) / (r1 - r0);
	if (t < 0.0 || t > 1.0) { return vec4(0.0); }
	float spin = TIME * 0.5 / (0.35 + r * 2.2);
	float n = texture(noise_tex, vec2((a + spin) / 6.2832 * 3.0, r * 1.6)).r;
	float n2 = texture(noise_tex, vec2((a + spin * 1.3) / 6.2832 * 6.0, r * 5.0)).a;
	float dens = smoothstep(0.0, 0.06, t) * pow(1.0 - t, 1.7) * (0.35 + 0.95 * n * (0.5 + n2));
	float dop = 1.0 + 0.65 * cos(a);
	vec3 c = mix(hot * 1.6 + 0.2, cool, smoothstep(0.05, 0.85, t)) * dop;
	return vec4(c * dens * 1.7, clamp(dens * 1.4, 0.0, 1.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * p;
	float r = length(p);
	float rh = 0.20;
	vec4 col = vec4(0.0);
	// brilho em volta
	float g = exp(-max(r - rh, 0.0) * 5.5) * 0.55;
	col = vec4(mix(cool, hot, exp(-max(r - rh, 0.0) * 9.0)) * g, 0.0);
	// arco do disco dobrado por cima e por baixo
	vec2 q = vec2(p.x, p.y * 1.02);
	vec4 bent = disc(q, 0.235, 0.46);
	col = bent * 0.75 + col * (1.0 - bent.a * 0.75);
	// horizonte
	float hole = 1.0 - smoothstep(rh - 0.012, rh + 0.004, r);
	col = mix(col, vec4(0.004, 0.0, 0.012, 1.0), hole);
	// anel de fótons
	float ph = exp(-pow((r - rh - 0.012) / 0.011, 2.0));
	col.rgb += (hot + 0.25) * ph * 1.7;
	// disco principal, na frente
	vec4 front = disc(vec2(p.x, p.y / tilt), 0.27, 0.98);
	float is_front = step(p.y, 0.0) + step(rh, r) * step(0.0, p.y);
	front *= clamp(is_front, 0.0, 1.0);
	col = front + col * (1.0 - front.a);
	float edge = 1.0 - smoothstep(0.8, 1.0, r);
	ALBEDO = col.rgb * edge;
	ALPHA = col.a * edge;
}
