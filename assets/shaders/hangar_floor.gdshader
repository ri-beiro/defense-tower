shader_type spatial;
// Piso do hangar: placas polidas em anéis, linhas de luz em volta da plataforma, trilho do
// carrinho e o reflexo comprido da janela para o espaço.
render_mode specular_schlick_ggx;
uniform vec3 base : source_color = vec3(0.17, 0.21, 0.37);
uniform vec3 base2 : source_color = vec3(0.22, 0.27, 0.46);
uniform vec3 line_col : source_color = vec3(0.25, 0.85, 1.0);
uniform vec3 warm_col : source_color = vec3(1.0, 0.62, 0.25);
uniform vec3 window_col : source_color = vec3(0.62, 0.45, 1.0);
uniform vec2 window_dir = vec2(-0.56, 0.83);
uniform vec3 power_col : source_color = vec3(1.0);
uniform float power = 0.0;
uniform float room = 13.0;
varying vec3 lp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float line(float d, float w) { float a = fwidth(d) * 1.2; return 1.0 - smoothstep(w - a, w + a, abs(d)); }

void vertex() { lp = VERTEX; }

void fragment() {
	vec2 p = lp.xz;
	float r = length(p);
	float a = atan(p.y, p.x);
	// placas: anéis de 1,9 m, cada anel com seu número de gomos
	float ring = floor(r / 1.9);
	float n = max(6.0, floor(ring * 5.0));
	float sec = a / 6.2831853 * n + ring * 0.5;
	vec3 c = mix(base, base2, hash(vec2(ring, floor(sec))));
	float arc = abs(fract(sec) - 0.5) * 6.2831853 * r / n;
	float half_w = 0.5 * 6.2831853 * r / n;
	float dr = abs(fract(r / 1.9) - 0.5) * 1.9;
	float aa = fwidth(r) + 0.004;
	float gap = max(smoothstep(half_w - 0.02 - aa, half_w - 0.008 + aa, arc), smoothstep(0.95 - 0.02 - aa, 0.95 - 0.008 + aa, dr));
	c *= 1.0 - 0.5 * gap;
	// luzes embutidas
	float l1 = line(r - 4.75, 0.035);
	float l2 = line(r - 10.4, 0.03);
	float seg = smoothstep(0.02, 0.03, abs(fract(a * 24.0 / 6.2831853) - 0.5));
	float track = line(abs(r - 8.6) - 0.62, 0.025) * smoothstep(0.12, 0.16, abs(fract(a * 40.0 / 6.2831853) - 0.5));
	vec3 e = line_col * (l1 * 1.5 * seg + l2 * 0.8) + warm_col * track * 0.7;
	e += line_col * 0.10 * exp(-abs(r - 4.75) * 2.6);
	e = mix(e, power_col * 2.4, power * l1);
	// ondas de luz do pulso correndo para fora
	float wv = (1.0 - power) * 9.0 + 3.2;
	e += power_col * power * 0.7 * exp(-pow((r - wv) * 1.6, 2.0));
	// reflexo da janela no piso polido
	float along = dot(p, normalize(window_dir));
	float side = abs(dot(p, vec2(-normalize(window_dir).y, normalize(window_dir).x)));
	float refl = smoothstep(-2.0, 12.0, along) * (1.0 - smoothstep(1.5, 8.0, side));
	e += window_col * refl * 0.16 * (1.0 - 0.6 * gap);
	c *= 1.0 - 0.55 * smoothstep(room - 3.0, room, r);
	c *= 0.45 + 0.55 * smoothstep(3.9, 5.6, r);
	ALBEDO = c;
	EMISSION = e;
	ROUGHNESS = 0.24 + 0.1 * hash(vec2(ring, floor(sec) + 7.0));
	SPECULAR = 0.55;
	METALLIC = 0.1;
}
