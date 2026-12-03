shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_strength : hint_range(0.0, 2.0) = 0.75;

void fragment() {
	vec2 uv = SCREEN_UV;
	float dist = 0.0;
	if (uv.y < 0.18) {
		dist = (0.18 - uv.y) / 0.18;
	} else if (uv.y > 0.82) {
		dist = (uv.y - 0.82) / 0.18;
	}
	dist = clamp(dist, 0.0, 1.0);
	if (dist <= 0.0) {
		COLOR = texture(screen_texture, uv);
	} else {
		float blur_off = dist * blur_strength * 0.01;
		vec4 sum = texture(screen_texture, uv) * 0.4;
		sum += texture(screen_texture, uv + vec2(0.0, blur_off)) * 0.15;
		sum += texture(screen_texture, uv - vec2(0.0, blur_off)) * 0.15;
		sum += texture(screen_texture, uv + vec2(0.0, blur_off * 2.0)) * 0.15;
		sum += texture(screen_texture, uv - vec2(0.0, blur_off * 2.0)) * 0.15;
		COLOR = sum;
	}
}
