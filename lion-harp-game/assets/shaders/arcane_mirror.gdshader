shader_type canvas_item;

uniform vec4 mirror_tint : source_color = vec4(0.62, 0.44, 1.0, 0.72);
uniform vec4 rim_color : source_color = vec4(0.52, 0.85, 1.0, 0.9);
uniform float shimmer_speed = 4.5;
uniform float alpha_fade : hint_range(0.0, 1.0) = 1.0;
uniform vec2 frame_uv_bounds = vec2(0.0, 1.0);

void fragment() {
	if (UV.x < frame_uv_bounds.x || UV.x > frame_uv_bounds.y || UV.y < 0.0 || UV.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		float wave = sin(UV.y * 42.0 - TIME * shimmer_speed) * 0.5 + 0.5;
		vec2 jitter_uv = UV + vec2((wave - 0.5) * 0.0022, 0.0);
		jitter_uv.x = clamp(jitter_uv.x, frame_uv_bounds.x, frame_uv_bounds.y);
		vec4 tex = texture(TEXTURE, jitter_uv);
		if (tex.a < 0.05) {
			COLOR = vec4(0.0);
		} else {
			vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
			float a_l = (UV.x - px.x >= frame_uv_bounds.x) ? texture(TEXTURE, UV - vec2(px.x, 0.0)).a : 0.0;
			float a_r = (UV.x + px.x <= frame_uv_bounds.y) ? texture(TEXTURE, UV + vec2(px.x, 0.0)).a : 0.0;
			float a_u = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
			float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
			float edge = clamp(1.0 - min(min(a_l, a_r), min(a_u, a_d)), 0.0, 1.0);
			float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
			vec3 holo = mix(tex.rgb, mirror_tint.rgb * (0.65 + 0.75 * lum), 0.68);
			holo = mix(holo, rim_color.rgb, edge * 0.78);
			float scan = 0.84 + 0.16 * wave;
			COLOR = vec4(holo * (1.05 + 0.25 * edge), tex.a * mirror_tint.a * scan * alpha_fade);
		}
	}
}
