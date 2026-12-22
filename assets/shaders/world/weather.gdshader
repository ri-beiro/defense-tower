shader_type spatial;
// Clima em volta da câmera (uma draw call, tudo na GPU): cada quadradinho vive numa caixa que se
// repete e acompanha a câmera. Chuva estica na direção da queda; brasas e esporos brilham e sobem;
// neve, poeira e pétalas balançam. INSTANCE_CUSTOM = posição sorteada (xyz) e fase (w).
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_mix;

uniform vec3 col : source_color = vec3(1.0);
uniform float alpha = 0.8;
uniform vec3 box = vec3(60.0, 34.0, 70.0);
uniform vec3 vel = vec3(0.0, -6.0, 0.0);
uniform float size = 0.12;
uniform float stretch = 0.0;           // s de rastro na direção da velocidade
uniform float sway = 0.0;
uniform float twinkle = 0.0;
uniform float energy = 1.0;
uniform float petal = 0.0;

varying float fade;
varying float ph;

void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	ph = INSTANCE_CUSTOM.w;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 center = cam - INV_VIEW_MATRIX[2].xyz * box.z * 0.42;
	vec3 p = r * box + vel * (0.7 + 0.6 * ph) * TIME;
	p.xz += vec2(sin(TIME * (0.8 + ph) + ph * 40.0), cos(TIME * (0.6 + ph) + ph * 23.0)) * sway;
	p = mod(p - center + box * 0.5, box) - box * 0.5 + center;
	vec3 to = normalize(cam - p);
	vec3 up = stretch > 0.0 ? normalize(vel) : INV_VIEW_MATRIX[1].xyz;
	vec3 side = normalize(cross(up, to));
	float s = size * (0.6 + 0.8 * fract(ph * 7.3));
	float ln = stretch > 0.0 ? length(vel) * stretch : s;
	vec2 q = VERTEX.xy;
	if (petal > 0.5) {
		float a = TIME * (1.0 + ph * 2.0) + ph * 30.0;
		q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
		q.y *= 0.45 + 0.4 * sin(a * 1.7);
	}
	vec3 w = p + side * q.x * s + up * q.y * ln;
	float d = length(p - cam);
	vec3 e = abs(p - center) / (box * 0.5);
	fade = smoothstep(2.0, 7.0, d) * (1.0 - smoothstep(0.75, 1.0, max(e.x, max(e.y, e.z))));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float a = stretch > 0.0 ? (1.0 - abs(u.x)) * (1.0 - u.y * u.y) : exp(-dot(u, u) * (petal > 0.5 ? 1.2 : 2.6)) * (1.0 - smoothstep(0.8, 1.0, length(u)));
	if (petal > 0.5) { a = 1.0 - smoothstep(0.75, 0.9, length(u)); }
	float tw = mix(1.0, 0.35 + 0.65 * pow(0.5 + 0.5 * sin(TIME * (2.0 + ph * 3.0) + ph * 50.0), 2.0), twinkle);
	ALBEDO = col * energy * (petal > 0.5 ? 0.85 + 0.3 * ph : 1.0);
	ALPHA = a * alpha * fade * tw;
}
