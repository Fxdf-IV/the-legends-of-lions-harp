shader_type canvas_item;

// Aura de fumaça/calor ascendente da Forma Bestial de Azlan ("Desafiando a Morte"),
// inspirada em docs/referencias/azlan/02_azlan_transformacao_bestial.png.
// Substitui o antigo contorno vermelho rígido por vapor quente rubi-âmbar subindo da juba e ombros.
uniform float intensity : hint_range(0.0, 2.0) = 0.0;
uniform float roar_boost : hint_range(0.0, 2.0) = 0.0;
uniform float front_layer : hint_range(0.0, 1.0) = 0.0;
uniform float speed_scale : hint_range(0.2, 3.0) = 1.15;
uniform vec2 trail_offset = vec2(0.0, 0.0);

uniform vec4 col_burgundy : source_color = vec4(0.451, 0.133, 0.157, 1.0); // #732228
uniform vec4 col_crimson  : source_color = vec4(0.722, 0.078, 0.078, 1.0); // #B81414
uniform vec4 col_ruby     : source_color = vec4(0.910, 0.090, 0.075, 1.0); // #E81713
uniform vec4 col_solar    : source_color = vec4(0.831, 0.576, 0.318, 1.0); // #D49351

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.82, -0.57), vec2(0.57, 0.82));
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.04 + vec2(3.7, 1.9);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}

	vec2 uv = UV;
	// Desvio sutil das pontas superiores na direção oposta ao movimento do herói
	float height_factor = clamp(1.0 - uv.y, 0.0, 1.0);
	uv += trail_offset * pow(height_factor, 1.45) * 0.16;

	float t = TIME * speed_scale * (1.0 + roar_boost * 0.35);

	// Silhueta orgânica focada em juba, ombros e tronco superior (uv.y = 0.18..0.76)
	float half_w = mix(0.24, 0.42, smoothstep(0.05, 0.44, uv.y));
	half_w *= mix(1.0, 0.62, smoothstep(0.62, 0.96, uv.y));
	float dx = (uv.x - 0.5) / max(half_w, 0.08);
	float dy = (uv.y - 0.54) / 0.42;
	float body_dist = length(vec2(dx * 1.05, dy * 0.92));

	// Máscara base da aura envolvendo ombros/juba e afinando no topo em línguas de fumaça
	float envelope = 1.0 - smoothstep(0.42, 1.12, body_dist);
	envelope *= smoothstep(0.02, 0.24, uv.y) * (1.0 - smoothstep(0.84, 0.99, uv.y));

	// Warping turbulento ascendente para parecer fumaça quente saindo da juba e ombreiras
	vec2 q = vec2(uv.x * 4.4, uv.y * 3.6 + t * 0.85);
	float warp_x = fbm(q + vec2(0.0, t * 0.28)) - 0.5;
	float warp_y = fbm(q * 1.35 + vec2(4.1, t * 0.65)) - 0.5;
	vec2 wisp_uv = vec2(uv.x * 5.2 + warp_x * 1.15, uv.y * 4.2 + t * 1.12 + warp_y * 0.75);
	float smoke = fbm(wisp_uv);

	// Filetes verticais ascendentes (plumas de calor)
	float plume = fbm(vec2((uv.x - 0.5) * 8.5 + warp_x * 1.4, uv.y * 2.8 + t * 1.45));
	float density = envelope * (smoke * 0.68 + plume * 0.52);

	// Corte mais estreito e etéreo quando é a camada frontal sobre ombros/juba
	float cut_low = mix(0.24, 0.36, front_layer);
	float cut_high = mix(0.66, 0.74, front_layer);
	float raw_alpha = smoothstep(cut_low - roar_boost * 0.05, cut_high, density);

	// Quantização suave em 4 degraus para integrar ao estilo HD-2D cel-shaded
	float cel_alpha = mix(raw_alpha, floor(raw_alpha * 4.5 + 0.35) / 4.5, 0.55);

	// Gradiente de calor: bordas fumaça escura bordô -> rubi -> miolo quente âmbar-dourado
	float heat = clamp((density - 0.22) * 1.65 + roar_boost * 0.22, 0.0, 1.0);
	vec3 col = mix(col_burgundy.rgb, col_crimson.rgb, smoothstep(0.10, 0.44, heat));
	col = mix(col, col_ruby.rgb, smoothstep(0.38, 0.72, heat));
	col = mix(col, col_solar.rgb, smoothstep(0.74, 0.98, heat) * 0.65);

	float layer_alpha = mix(0.62, 0.30, front_layer);
	float final_a = clamp(cel_alpha * layer_alpha * intensity * (1.0 + roar_boost * 0.28), 0.0, 0.85);
	if (final_a <= 0.01) {
		discard;
	}

	COLOR = vec4(col, final_a);
}
