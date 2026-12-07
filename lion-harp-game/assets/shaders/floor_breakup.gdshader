shader_type canvas_item;

// Quebra repetição de tiling do piso usando ruído suave baseado na posição de mundo.
uniform float strength : hint_range(0.0, 0.4) = 0.16;
uniform float moisture_tint : hint_range(0.0, 0.3) = 0.08;
uniform float scale_macro : hint_range(0.001, 0.05) = 0.0045;

varying vec2 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	float n1 = vnoise(v_world_pos * scale_macro);
	float n2 = vnoise(v_world_pos * (scale_macro * 2.7) + vec2(19.3, 7.1));
	float m = n1 * 0.65 + n2 * 0.35;
	float lum = 1.0 + (m - 0.5) * 2.0 * strength;
	vec3 col = base.rgb * lum;
	// Leve nuance fria nas áreas mais escuras/úmidas
	float damp = smoothstep(0.48, 0.15, m) * moisture_tint;
	col = mix(col, col * vec3(0.84, 0.93, 1.08), damp);
	COLOR = vec4(col, base.a);
}
