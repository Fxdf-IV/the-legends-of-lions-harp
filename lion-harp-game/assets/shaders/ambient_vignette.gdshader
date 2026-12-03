shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.36;
uniform vec4 tint : source_color = vec4(0.02, 0.01, 0.04, 1.0);

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float dist = length(uv * vec2(0.88, 1.05));
	float vig = smoothstep(0.55, 1.38, dist);
	COLOR = vec4(tint.rgb, vig * strength);
}
