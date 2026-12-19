shader_type spatial;
// Rochas/destroços orbitando um centro (cinturão de asteroides, espiral do buraco negro), girando
// sobre si mesmos. INSTANCE_CUSTOM = (ângulo inicial, raio, velocidade angular rad/s, espiral 0..1).
// Com espiral > 0 o objeto cai para o centro, esquenta (brilho) e some, recomeçando por fora.
render_mode diffuse_toon, specular_toon;

uniform vec3 tint : source_color = vec3(0.6, 0.55, 0.75);
uniform vec3 hot : source_color = vec3(1.0, 0.55, 0.2);

varying float heat;

mat3 rot_y(float a) { return mat3(vec3(cos(a), 0, -sin(a)), vec3(0, 1, 0), vec3(sin(a), 0, cos(a))); }
mat3 rot_x(float a) { return mat3(vec3(1, 0, 0), vec3(0, cos(a), sin(a)), vec3(0, -sin(a), cos(a))); }

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = fract(TIME * 0.035 * (0.6 + c.a) + c.r * 0.1591);
	float sp = c.a;
	float rad = c.g * (1.0 - sp * t * 0.85);
	float ang = c.r + TIME * c.b * (1.0 + sp * t * 2.5);
	mat3 r = rot_y(TIME * 0.4 + c.r * 3.0) * rot_x(TIME * 0.27 + c.r);
	float fade = sp > 0.0 ? (1.0 - smoothstep(0.85, 1.0, t)) * smoothstep(0.0, 0.05, t) : 1.0;
	float sc = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX = r * VERTEX * fade;
	NORMAL = r * NORMAL;
	VERTEX += vec3(cos(ang) * rad, sin(ang * 2.0 + c.r * 5.0) * c.g * 0.04, sin(ang) * rad) / sc;
	heat = sp * t * t;
}

void fragment() {
	ALBEDO = mix(tint * COLOR.rgb, hot, heat * 0.6);
	ROUGHNESS = 0.7;
	RIM = 0.35;
	EMISSION = hot * heat * 2.5;
}
