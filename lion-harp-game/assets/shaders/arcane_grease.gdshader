shader_type canvas_item;

uniform vec4 base_oil : source_color = vec4(0.07, 0.06, 0.10, 0.86);
uniform vec4 shimmer_a : source_color = vec4(0.61, 0.43, 1.0, 0.9);
uniform vec4 shimmer_b : source_color = vec4(0.51, 0.80, 0.83, 0.85);
uniform float ignited : hint_range(0.0, 1.0) = 0.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float wobble = sin(ang * 5.0 + TIME * 1.4) * 0.055 + cos(ang * 3.0 - TIME * 1.1) * 0.04;
	float edge = r + wobble;
	if (edge > 0.96) {
		COLOR = vec4(0.0);
	} else {
		float ripple = sin(r * 16.0 - TIME * 2.8 + sin(ang * 4.0)) * 0.5 + 0.5;
		float slick = smoothstep(0.45, 0.92, sin(p.x * 6.0 + p.y * 5.0 + TIME * 1.7) * 0.5 + 0.5);
		vec3 col = mix(base_oil.rgb, shimmer_a.rgb, slick * 0.48);
		col = mix(col, shimmer_b.rgb, ripple * slick * 0.32);
		if (ignited > 0.01) {
			vec3 fire_col = mix(vec3(0.93, 0.60, 0.33), vec3(1.0, 0.90, 0.55), ripple);
			col = mix(col, fire_col, ignited * (0.55 + 0.35 * ripple));
		}
		float rim = smoothstep(0.76, 0.95, edge);
		col += shimmer_a.rgb * rim * 0.35 * (1.0 - ignited * 0.5);
		float mask = 1.0 - smoothstep(0.88, 0.96, edge);
		COLOR = vec4(col, base_oil.a * mask * fade_alpha);
	}
}
