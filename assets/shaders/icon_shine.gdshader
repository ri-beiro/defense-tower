shader_type canvas_item;
// Faixa de brilho diagonal que atravessa o ícone de tempos em tempos (só onde há pixel).

uniform float period = 4.5;
uniform float offset = 0.0;
uniform float strength = 0.6;
uniform float width = 0.16;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float t = fract((TIME + offset) / period);
	float pos = t * 4.0 - 1.2;          // passa em ~1/4 do período e descansa o resto
	float d = (UV.x * 0.8 + UV.y * 0.6) - pos;
	float band = smoothstep(width, 0.0, abs(d));
	c.rgb += vec3(1.0, 0.98, 0.9) * band * strength * c.a;
	COLOR = c;
}
