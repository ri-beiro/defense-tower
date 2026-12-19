shader_type spatial;
// Fogos de artifício no céu (shader puro, sem partículas): a cada ciclo um clarão, faíscas que
// abrem em anel, caem com a gravidade e somem. Billboard. INSTANCE_CUSTOM = (fase, matiz, período, -).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

varying vec3 inst;

float hash(float x) { return fract(sin(x * 78.233) * 43758.5453); }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }

void vertex() {
	inst = INSTANCE_CUSTOM.rgb;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	float period = max(inst.z, 1.0);
	float cyc = TIME / period + inst.x;
	float t = fract(cyc);
	float seed = floor(cyc) + inst.x * 13.0;
	float tb = t / 0.6;
	vec3 c1 = hue(fract(inst.y + hash(seed) * 0.25));
	vec3 c2 = hue(fract(inst.y + 0.5 + hash(seed + 1.0) * 0.2));
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	vec3 acc = vec3(0.0);
	if (tb < 1.0) {
		float ease = 1.0 - pow(1.0 - tb, 3.0);
		float fall = tb * tb * 0.3;
		for (int i = 0; i < 18; i++) {
			float fi = float(i);
			float a = fi / 18.0 * 6.2832 + hash(seed + fi) * 0.25;
			float rr = (0.62 + 0.25 * hash(seed * 3.0 + fi)) * ease;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 tip = dir * rr - vec2(0.0, fall);
			vec2 tail = dir * rr * 0.72 - vec2(0.0, fall * 0.8);
			vec2 pa = p - tail, ba = tip - tail;
			float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-4), 0.0, 1.0);
			float d = length(pa - ba * h);
			float spark = exp(-d * 90.0) * (0.35 + 0.65 * h) + exp(-length(p - tip) * 45.0) * 0.8;
			acc += mix(c1, c2, step(0.5, fract(fi * 0.5))) * spark;
		}
		acc *= (1.0 - tb) * (0.6 + 0.4 * sin(TIME * 40.0 + p.x * 20.0) * tb);
		acc += vec3(1.0, 0.95, 0.8) * exp(-length(p) * 7.0) * max(0.0, 1.0 - tb * 5.0) * 2.0;
	}
	ALBEDO = acc * 1.6;
}
