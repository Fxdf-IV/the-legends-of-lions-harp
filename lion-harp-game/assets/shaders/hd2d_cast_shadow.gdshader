shader_type canvas_item;

uniform vec2 frame_uv_bounds = vec2(0.0, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.03, 0.02, 0.06, 0.42);
uniform float blur_px : hint_range(0.0, 6.0) = 2.2;

void fragment() {
	vec2 b = frame_uv_bounds;
	float base_t = clamp(UV.y, 0.0, 1.0);
	// Contato nítido nos pés (UV.y = 1.0), penumbra mais suave em direção ao topo (UV.y = 0.0)
	float r = blur_px * mix(1.25, 0.20, base_t);
	vec2 tpx = TEXTURE_PIXEL_SIZE;
	vec2 d = r * tpx;
	vec2 dd = d * 0.70710678;

	vec2 offs[9] = vec2[](
		vec2(0.0, 0.0),
		vec2(d.x, 0.0),
		vec2(-d.x, 0.0),
		vec2(0.0, d.y),
		vec2(0.0, -d.y),
		vec2(dd.x, dd.y),
		vec2(-dd.x, dd.y),
		vec2(dd.x, -dd.y),
		vec2(-dd.x, -dd.y)
	);
	float w[9] = float[](0.20, 0.12, 0.12, 0.12, 0.12, 0.08, 0.08, 0.08, 0.08);

	float alpha_acc = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 suv = UV + offs[i];
		if (suv.x >= b.x && suv.x <= b.y && suv.y >= 0.0 && suv.y <= 1.0) {
			alpha_acc += texture(TEXTURE, suv).a * w[i];
		}
	}

	alpha_acc *= mix(0.55, 1.0, base_t);
	COLOR = vec4(shadow_color.rgb, clamp(alpha_acc * shadow_color.a, 0.0, 1.0));
}
