shader_type spatial;
// Chão dos mundos (relevo e mar de nuvens). Cor por altura e inclinação, quebrada por ruído em duas
// escalas; recursos ligados por mundo: estratos (cânion), neve, dunas onduladas, rachaduras
// luminosas (lava, cristal), malha de luzes (cidade, neon), crateras e espuma na beira d'água.
render_mode diffuse_lambert_wrap, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 col_low : source_color;
uniform vec3 col_mid : source_color;
uniform vec3 col_high : source_color;
uniform vec3 col_cliff : source_color;
uniform float y_low = -20.0;
uniform float y_high = 80.0;
uniform float strata = 0.0;
uniform float snow = 0.0;
uniform float ripple = 0.0;
uniform vec3 crack_col : source_color = vec3(1.0, 0.4, 0.1);
uniform float cracks = 0.0;
uniform vec3 grid_col : source_color = vec3(1.0, 0.6, 0.2);
uniform float grid = 0.0;
uniform float grid_size = 24.0;
uniform float sea_y = -9999.0;
uniform float clouds = 0.0;            // 1 = mar de nuvens
uniform vec3 rim_col : source_color = vec3(1.0);

varying vec3 wp;
varying vec3 wn;

void vertex() {
	if (clouds > 0.5) {
		float n = textureLod(noise_tex, VERTEX.xz * 0.0011 + TIME * 0.0016, 0.0).r;
		VERTEX.y += (n - 0.5) * 9.0;
	}
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec3 n = normalize(wn);
	vec4 big = texture(noise_tex, wp.xz * 0.0031);
	vec4 mid = texture(noise_tex, wp.xz * 0.017 + 0.37);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(60.0, 340.0, dist);
	float h = clamp((wp.y - y_low) / (y_high - y_low), 0.0, 1.0);
	float slope = 1.0 - n.y;
	vec3 c;
	vec3 e = vec3(0.0);
	if (clouds > 0.5) {
		float puff = texture(noise_tex, wp.xz * 0.0052 + vec2(TIME * 0.004, 0.0)).r * 0.75 + mid.r * 0.22;
		float t = clamp(h * 0.95 + (puff - 0.45) * 0.8 + (1.0 - slope * 1.6 - 0.8) * 0.25, 0.0, 1.0);
		c = mix(col_low, col_mid, smoothstep(0.05, 0.5, t));
		c = mix(c, col_high, smoothstep(0.42, 0.85, t));
		c *= 0.90;
		e = c * 0.06;
		RIM = 0.5;
		RIM_TINT = 0.6;
	} else {
		float hv = clamp(h + (big.r - 0.5) * 0.28, 0.0, 1.0);
		c = mix(col_low, col_mid, smoothstep(0.02, 0.38, hv));
		c = mix(c, col_high, smoothstep(0.45, 0.95, hv));
		float cliff = smoothstep(0.20, 0.42, slope + (mid.r - 0.5) * 0.14);
		vec3 cc = col_cliff * (0.8 + 0.5 * mid.b);
		if (strata > 0.0) {
			// camadas de rocha: faixas horizontais de espessuras diferentes, levemente onduladas
			float sy = wp.y * 0.085 + (big.r - 0.5) * 1.1;
			float b = sin(sy * 6.2831) * 0.5 + 0.5;
			float b2 = sin(sy * 17.0 + 1.3) * 0.5 + 0.5;
			vec3 band = mix(col_cliff, mix(col_mid, col_high, 0.35), smoothstep(0.25, 0.75, b * 0.7 + b2 * 0.3));
			cc = mix(cc, band * (0.86 + 0.28 * mid.b), strata);
		}
		c = mix(c, cc, cliff);
		if (snow > 0.0) {
			float sn = smoothstep(0.50, 0.30, slope + (mid.r - 0.5) * 0.12);
			c = mix(c, mix(col_mid, col_high, 0.4 + 0.6 * mid.r), sn * snow);
		}
		if (ripple > 0.0) {
			float rp = sin(dot(wp.xz, vec2(0.55, 0.32)) + big.r * 26.0 + mid.r * 5.0);
			c *= 1.0 + rp * 0.055 * ripple * near * (1.0 - cliff);
		}
		c *= 0.88 + 0.24 * mid.b;
		c *= 0.80 + 0.38 * big.a;
		if (cracks > 0.0) {
			float ck = texture(noise_tex, wp.xz * 0.0085).g;
			float w = fwidth(ck) + 0.02;
			float line = 1.0 - smoothstep(0.05, 0.05 + w + 0.05, ck);
			float halo = exp(-ck * 6.0);
			float pulse = 0.7 + 0.3 * sin(TIME * 0.9 + big.r * 18.0);
			float zone = smoothstep(0.35, 0.6, big.a) * (1.0 - smoothstep(0.5, 0.9, h));
			c = mix(c, c * 0.45, halo * zone * 0.6);
			e += crack_col * (line * 2.0 + halo * 0.35) * cracks * pulse * zone;
		}
		if (grid > 0.0) {
			vec2 g = abs(fract(wp.xz / grid_size) - 0.5) * grid_size;
			vec2 fw = fwidth(wp.xz) * 0.8 + 0.18;
			vec2 l = smoothstep(grid_size * 0.5 - 0.25 - fw, vec2(grid_size * 0.5) - 0.12, g);
			float fade = clamp(1.6 / (1.0 + max(fw.x, fw.y) * 0.9), 0.0, 1.0);
			float run = 0.55 + 0.75 * smoothstep(0.82, 1.0, fract((wp.x + wp.z) * 0.006 - TIME * 0.22));
			e += grid_col * max(l.x, l.y) * grid * fade * run * (1.0 - 0.6 * cliff);
			c = mix(c, c * 0.7, max(l.x, l.y) * fade);
		}
		if (sea_y > -9000.0) {
			float dy = wp.y - sea_y;
			float wave = sin(TIME * 0.9 + big.r * 20.0) * 0.35;
			float foam = smoothstep(1.7 + wave, 0.5 + wave, dy + (mid.r - 0.5) * 1.6);
			c = mix(c * mix(vec3(1.0), vec3(0.72), smoothstep(4.0, 0.5, dy)), vec3(0.95, 0.99, 1.0), foam * 0.9);
			e += vec3(0.10) * foam;
		}
		RIM = 0.18;
		RIM_TINT = 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = e;
}
