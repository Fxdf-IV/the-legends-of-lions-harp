shader_type canvas_item;

// Aura de Magia Selvagem do Herói #02 Edwin (docs/personagens/heroi_02_edwin.md §2.2):
// o "Ponto Focal Luminoso" violeta (#9B6DFF, <1% da área) ganha presença em runtime como
// filetes arcanos instáveis subindo das mãos, do grimório e da gola da capa terracota.
// Diferente da aura de calor ascendente de Azlan (beast_rage_aura), esta ORBITA e se
// desestabiliza: quanto maior `chaos` (Surto de Magia Selvagem), mais a cor some para o
// espectro prismático e mais as bordas tremem — leitura imediata de magia instável.

uniform float intensity : hint_range(0.0, 2.0) = 0.0;   // 0 = desligada; sobe com Acúmulos de Mana
uniform float surge_boost : hint_range(0.0, 2.0) = 0.0; // pulso em conjuração / Onda de Choque
uniform float chaos : hint_range(0.0, 1.0) = 0.0;       // 0 = violeta estável; 1 = prismático selvagem
uniform float front_layer : hint_range(0.0, 1.0) = 0.0; // camada frontal mais rala sobre o tronco
uniform float speed_scale : hint_range(0.2, 3.0) = 1.0;
uniform vec2 trail_offset = vec2(0.0, 0.0);

uniform vec4 col_deep  : source_color = vec4(0.431, 0.271, 0.722, 1.0); // #6E45B8
uniform vec4 col_wild  : source_color = vec4(0.608, 0.427, 1.000, 1.0); // #9B6DFF
uniform vec4 col_light : source_color = vec4(0.780, 0.651, 1.000, 1.0); // #C7A6FF
uniform vec4 col_glass : source_color = vec4(0.514, 0.796, 0.831, 1.0); // #83CBD4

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
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.07 + vec2(2.3, 4.7);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}

	vec2 uv = UV;
	// Capa/filetes arrastam na direção oposta ao deslocamento (massa do tecido terracota)
	float height_factor = clamp(1.0 - uv.y, 0.0, 1.0);
	uv += trail_offset * pow(height_factor, 1.3) * 0.14;

	float t = TIME * speed_scale * (1.0 + surge_boost * 0.30);

	// Envelope esguio de viajante (7 cabeças), mais estreito que a silhueta de Azlan
	float half_w = mix(0.20, 0.34, smoothstep(0.06, 0.52, uv.y));
	half_w *= mix(1.0, 0.70, smoothstep(0.66, 0.98, uv.y));
	float dx = (uv.x - 0.5) / max(half_w, 0.07);
	float dy = (uv.y - 0.56) / 0.44;
	float body_dist = length(vec2(dx * 1.02, dy * 0.95));

	float envelope = 1.0 - smoothstep(0.40, 1.10, body_dist);
	envelope *= smoothstep(0.02, 0.22, uv.y) * (1.0 - smoothstep(0.86, 1.0, uv.y));

	// Fluxo ORBITAL (não ascendente): o campo gira em torno do eixo do corpo
	float ang = atan(uv.y - 0.56, (uv.x - 0.5) * 1.6);
	float rad = body_dist;
	vec2 orbit = vec2(ang * 1.35 + t * 0.62, rad * 3.4 - t * 0.48);
	float swirl = fbm(orbit);

	// Instabilidade: warp cresce com chaos, fazendo as bordas gaguejarem
	float jitter = (fbm(vec2(uv.x * 7.0, uv.y * 5.0 + t * 2.4)) - 0.5) * (0.28 + chaos * 0.85);
	vec2 wisp_uv = vec2(uv.x * 5.6 + jitter, uv.y * 4.0 - t * 0.92 + swirl * 0.70);
	float wisp = fbm(wisp_uv);

	// Centelhas pontuais (motes) que piscam ao redor das mãos e do grimório
	float mote_field = hash21(floor(vec2(uv.x * 26.0 + jitter * 2.0, uv.y * 30.0 - t * 3.1)));
	float motes = step(0.965 - chaos * 0.025 - surge_boost * 0.02, mote_field);

	float density = envelope * (swirl * 0.60 + wisp * 0.58) + motes * envelope * 0.55;

	float cut_low = mix(0.26, 0.37, front_layer);
	float cut_high = mix(0.64, 0.73, front_layer);
	float raw_alpha = smoothstep(cut_low - surge_boost * 0.05, cut_high, density);

	// Quantização em degraus (coerência cel-painterly HD-2D com o resto do elenco)
	float cel_alpha = mix(raw_alpha, floor(raw_alpha * 4.5 + 0.35) / 4.5, 0.55);

	// Gradiente: roxo profundo nas bordas -> violeta selvagem -> miolo lilás claro
	float heat = clamp((density - 0.20) * 1.70 + surge_boost * 0.20, 0.0, 1.0);
	vec3 col = mix(col_deep.rgb, col_wild.rgb, smoothstep(0.08, 0.46, heat));
	col = mix(col, col_light.rgb, smoothstep(0.52, 0.92, heat));
	// Faísca ciano de vidraria/poção nos motes mais quentes
	col = mix(col, col_glass.rgb, motes * 0.35);

	// Deriva cromática do Surto: a aura vaza para fora do roxo canônico
	if (chaos > 0.001) {
		float phase = t * 1.25 + swirl * 5.5;
		vec3 wildshift = vec3(
			0.5 + 0.5 * sin(phase),
			0.5 + 0.5 * sin(phase + 2.094),
			0.5 + 0.5 * sin(phase + 4.188)
		);
		col = mix(col, wildshift, chaos * 0.55);
	}

	float layer_alpha = mix(0.58, 0.28, front_layer);
	float final_a = clamp(cel_alpha * layer_alpha * intensity * (1.0 + surge_boost * 0.30), 0.0, 0.82);
	if (final_a <= 0.01) {
		discard;
	}

	COLOR = vec4(col, final_a);
}
