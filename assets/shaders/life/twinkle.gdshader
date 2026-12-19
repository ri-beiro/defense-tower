shader_type spatial;
// Pontos de luz que piscam ao acaso (flashes de câmera na torcida, luzes de estações, lanternas).
// Billboard. INSTANCE_CUSTOM = (fase, taxa de piscadas, base 0..1, -); cor da instância.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

varying vec3 c;
varying vec3 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	c = INSTANCE_CUSTOM.rgb;
	tint = COLOR.rgb;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	float k = TIME * c.y + c.x * 37.0;
	float flash = step(0.9, hash(vec2(floor(k), c.x))) * (1.0 - fract(k));
	float b = c.z * (0.75 + 0.25 * sin(TIME * 2.0 + c.x * 20.0)) + flash * 2.5;
	float d = length(UV - 0.5) * 2.0;
	float g = exp(-d * d * 7.0) + exp(-d * 18.0) * 0.8;
	ALBEDO = tint * g * b;
}
