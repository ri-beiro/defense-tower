shader_type sky;
// Céu de cada mundo: panorama pintado (degradê, nebulosas, nuvens) + estrelas nítidas em qualquer
// resolução, com brilho e cintilação, + disco do sol. As estrelas ficam fora do mapa de reflexos.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float energy = 1.0;
uniform float stars = 1.0;             // 0 = dia claro
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.7);
uniform float sun_size = 0.02;         // rad
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// uma camada: grade sobre a face dominante do cubo (células de tamanho parecido em todo o céu)
float layer(vec2 uv, float scale, float dens, float px) {
	vec2 g = uv * scale;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float r = h1(id);
	if (r > dens) { return 0.0; }
	vec2 off = vec2(h1(id + 3.7), h1(id + 9.1)) - 0.5;
	float mag = pow(h1(id + 5.3), 3.0);
	float rad = mix(0.035, 0.13, mag);
	float d = length(f - off * 0.6);
	float tw = 0.75 + 0.25 * sin(TIME * (1.0 + 3.0 * h1(id + 1.3)) + r * 200.0);
	float s = exp(-d * d / (rad * rad)) * mix(0.35, 1.6, mag) * tw;
	// as maiores ganham quatro pontas finas
	vec2 a = abs(f - off * 0.6);
	s += step(0.72, mag) * (exp(-a.x * 60.0 - a.y * 9.0) + exp(-a.y * 60.0 - a.x * 9.0)) * 0.8 * tw;
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + 0.5, acos(clamp(d.y, -1.0, 1.0)) / 3.14159265);
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	if (!AT_CUBEMAP_PASS) {
		if (stars > 0.01) {
			vec3 a = abs(d);
			vec2 q = a.y > a.x && a.y > a.z ? d.xz / a.y : (a.x > a.z ? d.zy / a.x : d.xy / a.z);
			float lum = dot(c, vec3(0.3, 0.6, 0.1));
			float dim = clamp(1.0 - lum * 1.6, 0.0, 1.0);
			float s = layer(q, 26.0, 0.20 * min(stars, 1.6), 0.0) + layer(q + 7.3, 60.0, 0.22 * min(stars, 1.8), 0.0) * 0.55;
			c += vec3(0.92, 0.96, 1.0) * s * dim * min(stars, 1.3);
		}
		{
			float an = acos(clamp(dot(d, sun_dir), -1.0, 1.0));
			float disc = 1.0 - smoothstep(sun_size * 0.92, sun_size, an);
			c += sun_col * (disc * 2.2 + exp(-an / (sun_size * 2.4)) * 0.45);
		}
	}
	COLOR = c * energy;
}
