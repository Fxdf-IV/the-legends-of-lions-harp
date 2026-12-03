shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.15, 0.0);
uniform float crit_pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 out_col = tex * COLOR;
	if (tex.a > 0.05) {
		float wave = 0.5 + 0.5 * sin(UV.x * 16.0 - TIME * 10.0);
		float edge_mask = smoothstep(0.15, 0.9, UV.x);
		float inf_strength = glow_color.a * (0.35 + 0.55 * wave * edge_mask);
		out_col.rgb += glow_color.rgb * 1.65 * inf_strength;
		if (crit_pulse > 0.0) {
			float cp = crit_pulse * (0.55 + 0.45 * sin(TIME * 12.0));
			out_col.rgb += vec3(1.2, 0.95, 0.35) * cp * 0.65;
		}
	}
	COLOR = out_col;
}
