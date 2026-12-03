shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 3.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.65, 0.25, 0.0);
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// Limites horizontais do frame atual no AtlasTexture [u_min, u_max] para evitar bleeding
uniform vec2 frame_uv_bounds = vec2(0.0, 1.0);
// Motion smear direcional (em espaço de UV da textura)
uniform vec2 smear_vec = vec2(0.0, 0.0);
uniform float smear_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec4 smear_color : source_color = vec4(1.0, 0.85, 0.65, 1.0);
// Micro-sway orgânico acima da cintura (pés permanecem fixos no solo)
uniform float sway_amount = 0.0;
uniform float sway_phase = 0.0;

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

bool _in_frame(vec2 uv, vec2 b) {
	return uv.x >= b.x && uv.x <= b.y && uv.y >= 0.0 && uv.y <= 1.0;
}

void fragment() {
	vec2 uv = UV;
	if (abs(sway_amount) > 0.00001) {
		float upper_mask = smoothstep(0.64, 0.15, UV.y);
		uv.x += sin(sway_phase + UV.y * 2.5) * sway_amount * upper_mask;
		uv.y += cos(sway_phase * 2.0) * abs(sway_amount) * 0.35 * upper_mask;
	}

	vec4 tex = _in_frame(uv, frame_uv_bounds) ? texture(TEXTURE, uv) : vec4(0.0);
	vec4 base = vec4(tex.rgb * tint_color.rgb, tex.a * tint_color.a);
	float min_neighbor = 1.0;
	float max_neighbor = 0.0;

	if (outline_width > 0.0 || rim_color.a > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * max(outline_width, 1.0);
		vec2 dpx = px * 0.7071;
		vec2 u1 = uv + vec2(px.x, 0.0);
		vec2 u2 = uv - vec2(px.x, 0.0);
		vec2 u3 = uv + vec2(0.0, px.y);
		vec2 u4 = uv - vec2(0.0, px.y);
		vec2 u5 = uv + vec2(dpx.x, dpx.y);
		vec2 u6 = uv + vec2(-dpx.x, dpx.y);
		vec2 u7 = uv + vec2(dpx.x, -dpx.y);
		vec2 u8 = uv + vec2(-dpx.x, -dpx.y);
		float a1 = _in_frame(u1, frame_uv_bounds) ? texture(TEXTURE, u1).a : 0.0;
		float a2 = _in_frame(u2, frame_uv_bounds) ? texture(TEXTURE, u2).a : 0.0;
		float a3 = _in_frame(u3, frame_uv_bounds) ? texture(TEXTURE, u3).a : 0.0;
		float a4 = _in_frame(u4, frame_uv_bounds) ? texture(TEXTURE, u4).a : 0.0;
		float a5 = _in_frame(u5, frame_uv_bounds) ? texture(TEXTURE, u5).a : 0.0;
		float a6 = _in_frame(u6, frame_uv_bounds) ? texture(TEXTURE, u6).a : 0.0;
		float a7 = _in_frame(u7, frame_uv_bounds) ? texture(TEXTURE, u7).a : 0.0;
		float a8 = _in_frame(u8, frame_uv_bounds) ? texture(TEXTURE, u8).a : 0.0;
		float max_card = max(max(a1, a2), max(a3, a4));
		float max_diag = max(max(a5, a6), max(a7, a8));
		max_neighbor = max(max_card, max_diag);
		float min_card = min(min(a1, a2), min(a3, a4));
		float min_diag = min(min(a5, a6), min(a7, a8));
		min_neighbor = min(min_card, min_diag);
	}

	// Smear direcional atrás do corpo/arma quando em golpe rápido ou dash
	vec4 smear_out = vec4(0.0);
	if (smear_alpha > 0.005 && base.a < 0.85 && dot(smear_vec, smear_vec) > 0.0) {
		vec2 s1 = uv - smear_vec * 0.35;
		vec2 s2 = uv - smear_vec * 0.70;
		vec2 s3 = uv - smear_vec * 1.00;
		vec4 t1 = _in_frame(s1, frame_uv_bounds) ? texture(TEXTURE, s1) : vec4(0.0);
		vec4 t2 = _in_frame(s2, frame_uv_bounds) ? texture(TEXTURE, s2) : vec4(0.0);
		vec4 t3 = _in_frame(s3, frame_uv_bounds) ? texture(TEXTURE, s3) : vec4(0.0);
		float w1 = t1.a * 0.55;
		float w2 = t2.a * 0.32;
		float w3 = t3.a * 0.16;
		float wsum = w1 + w2 + w3;
		if (wsum > 0.02) {
			vec3 avg_rgb = (t1.rgb * w1 + t2.rgb * w2 + t3.rgb * w3) / wsum;
			vec3 tinted = mix(avg_rgb, smear_color.rgb, 0.55);
			float sa = clamp(wsum * smear_alpha, 0.0, 0.85);
			smear_out = vec4(tinted * tint_color.rgb, sa * tint_color.a);
		}
	}

	if (base.a < 0.05) {
		if (outline_width > 0.0 && max_neighbor > 0.15 && dissolve_amount < 0.2) {
			vec4 ol = vec4(outline_color.rgb, outline_color.a * max_neighbor * tint_color.a);
			COLOR = smear_out.a > 0.01 ? mix(smear_out, ol, ol.a) : ol;
		} else {
			COLOR = smear_out;
		}
	} else {
		vec4 out_col = base;
		if (rim_color.a > 0.0 && min_neighbor < 0.15) {
			out_col.rgb = mix(out_col.rgb, rim_color.rgb * 1.45, rim_color.a);
		}
		if (dissolve_amount > 0.0) {
			vec2 cell = floor(uv * vec2(textureSize(TEXTURE, 0)) * 0.5);
			float n = _hash21(cell);
			if (n < dissolve_amount) {
				out_col.a = 0.0;
			} else if (n < dissolve_amount + 0.16) {
				out_col.rgb = dissolve_edge_color.rgb * 2.1;
			}
		}
		if (flash_amount > 0.0 && out_col.a > 0.05) {
			out_col.rgb = mix(out_col.rgb, flash_color.rgb * 1.45, flash_amount);
		}
		if (smear_out.a > 0.01 && out_col.a < 0.99 && dissolve_amount <= 0.0) {
			out_col.rgb = mix(smear_out.rgb, out_col.rgb, out_col.a);
			out_col.a = max(out_col.a, smear_out.a);
		}
		COLOR = out_col;
	}
}
