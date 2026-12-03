shader_type canvas_item;
render_mode blend_add, unshaded;

// Progresso da animação (0.0 -> 1.0)
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// 0 = Aço limpo, 1 = Fogo (chamas ascendentes), 2 = Raio (zigue-zague elétrico), 3 = Plasma (vórtice)
uniform int element_mode = 0;
uniform float sweep_dir = 1.0;
uniform float crit_boost = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec4 edge_color : source_color = vec4(0.75, 0.88, 1.0, 1.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV.x = 0..1 ao longo do arco; UV.y = 0 (borda interna) .. 1 (borda externa da lâmina)
	float u = sweep_dir >= 0.0 ? UV.x : (1.0 - UV.x);
	float v = UV.y;

	// Cauda varre do início (u=0) para a ponta (u=1) conforme progress avança
	float head = clamp(progress * 1.45, 0.0, 1.25);
	float tail = clamp((progress - 0.14) * 1.35, 0.0, 1.0);
	float head_mask = 1.0 - smoothstep(head - 0.10, head + 0.02, u);
	float tail_mask = smoothstep(tail - 0.25, tail + 0.10, u);
	float arc_mask = head_mask * tail_mask;

	// Perfil radial: pico afiado perto da borda externa (v ~ 0.78)
	float radial_v = v;
	float elem_detail = 1.0;

	if (element_mode == 1) {
		// Fogo: línguas ascendentes e tremulação orgânica
		float flame_n = noise(vec2(u * 10.0 - progress * 4.0, v * 5.0 - progress * 7.0));
		radial_v += (flame_n - 0.5) * 0.24;
		elem_detail = 0.75 + 0.55 * flame_n;
	} else if (element_mode == 2) {
		// Raio: zigue-zague angular de alta frequência
		float zig = abs(fract(u * 9.0 + floor(progress * 12.0) * 0.37) - 0.5) * 2.0;
		radial_v += (zig - 0.5) * 0.28;
		float bolt = step(0.62, fract(u * 11.0 + v * 3.0 + progress * 9.0));
		elem_detail = 0.8 + 0.65 * bolt;
	} else if (element_mode == 3) {
		// Plasma: vórtice duplo ondulado
		float swirl = sin(u * 18.0 - progress * 14.0 + v * 6.0) * 0.5 + 0.5;
		radial_v += (swirl - 0.5) * 0.22;
		elem_detail = 0.85 + 0.55 * swirl;
	} else if (element_mode == 4) {
		// Gelo / Gelo-Trovão: facetas cristalinas angulares
		float shard = abs(fract(u * 7.0 - v * 2.0 + progress * 2.0) - 0.5) * 2.0;
		radial_v += (shard - 0.5) * 0.18;
		elem_detail = 0.85 + 0.5 * step(0.45, shard);
	} else if (element_mode == 5) {
		// Veneno / Veneno Ácido: gotículas e bolhas orgânicas
		float drip = noise(vec2(u * 14.0 + progress * 3.0, v * 7.0 + progress * 6.0));
		radial_v += (drip - 0.5) * 0.26;
		elem_detail = 0.78 + 0.6 * smoothstep(0.35, 0.85, drip);
	}

	float blade_band = smoothstep(0.18, 0.78, radial_v) * (1.0 - smoothstep(0.90, 1.0, radial_v));
	float core_band = smoothstep(0.60, 0.84, radial_v) * (1.0 - smoothstep(0.88, 0.98, radial_v));

	// Afina nas extremidades do arco
	float tip_taper = smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u));
	float fade_out = 1.0 - smoothstep(0.55, 1.0, progress);

	float intensity = arc_mask * blade_band * tip_taper * fade_out * elem_detail;
	float hdr = (1.15 + 0.55 * crit_boost);

	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(core_band * 1.15, 0.0, 1.0));
	float alpha = clamp(intensity * (0.9 + 0.25 * crit_boost), 0.0, 1.0);

	COLOR = vec4(col * hdr, alpha) * COLOR;
}
