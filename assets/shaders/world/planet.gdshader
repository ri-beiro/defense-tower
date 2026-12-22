shader_type spatial;
// Planetas: superfície pintada com luz do sol do mundo, borda de atmosfera e véu do céu
// (de dia aparecem claros e azulados como a Lua à tarde; no espaço, com sombra funda).
render_mode unshaded, fog_disabled, cull_back;

uniform sampler2D surface : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 atmo : source_color = vec3(0.6, 0.85, 1.0);
uniform vec3 sky_col : source_color = vec3(0.3, 0.5, 0.9);
uniform vec3 sun_col : source_color = vec3(1.0);
uniform vec3 sun_dir = vec3(0.4, 0.6, 0.4);
uniform float haze = 0.0;
uniform float glow = 0.0;

varying vec3 wn;

void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }

void fragment() {
	vec3 n = normalize(wn);
	float l = dot(n, normalize(sun_dir));
	float lit = 0.16 + 0.84 * smoothstep(-0.45, 0.65, l);
	vec3 t = texture(surface, UV + vec2(TIME * 0.0006, 0.0)).rgb * tint;
	vec3 c = t * mix(vec3(0.05, 0.05, 0.10) + sky_col * 0.10, sun_col * 1.08, lit);
	c += t * glow * (1.0 - lit) * 0.9;
	float fr = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	c = mix(c, atmo * (0.25 + 0.95 * lit), pow(fr, 2.6) * 0.85);
	ALBEDO = mix(c, sky_col, haze * (1.0 - 0.35 * lit));
}
