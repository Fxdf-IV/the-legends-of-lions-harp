shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_strength : hint_range(0.0, 2.0) = 0.75;
uniform float warm_grade : hint_range(0.0, 0.25) = 0.06;

vec3 apply_grade(vec3 col) {
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 cool_sh = vec3(0.88, 0.92, 1.06);
	vec3 warm_hi = vec3(1.06, 0.99, 0.86);
	vec3 tint = mix(cool_sh, warm_hi, smoothstep(0.18, 0.82, lum));
	return clamp(mix(col, col * tint, warm_grade * 2.8), 0.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float dist = 0.0;
	if (uv.y < 0.20) {
		dist = (0.20 - uv.y) / 0.20;
	} else if (uv.y > 0.80) {
		dist = (uv.y - 0.80) / 0.20;
	}
	dist = smoothstep(0.0, 1.0, clamp(dist, 0.0, 1.0));

	if (dist <= 0.0) {
		vec4 c = texture(screen_texture, uv);
		COLOR = vec4(apply_grade(c.rgb), c.a);
	} else {
		float aspect_x = SCREEN_PIXEL_SIZE.x / max(SCREEN_PIXEL_SIZE.y, 0.0001);
		float r = dist * blur_strength * 0.0062;
		vec2 rx = vec2(r * aspect_x, 0.0);
		vec2 ry = vec2(0.0, r);
		vec2 rd = vec2(r * aspect_x * 0.70710678, r * 0.70710678);

		// Disco bokeh 2D de 9 amostras (centro + anel circular suave)
		vec4 sum = texture(screen_texture, uv) * 0.12;
		sum += texture(screen_texture, uv + rx) * 0.11;
		sum += texture(screen_texture, uv - rx) * 0.11;
		sum += texture(screen_texture, uv + ry) * 0.11;
		sum += texture(screen_texture, uv - ry) * 0.11;
		sum += texture(screen_texture, uv + rd) * 0.11;
		sum += texture(screen_texture, uv - rd) * 0.11;
		sum += texture(screen_texture, uv + vec2(rd.x, -rd.y)) * 0.11;
		sum += texture(screen_texture, uv + vec2(-rd.x, rd.y)) * 0.11;
		COLOR = vec4(apply_grade(sum.rgb), sum.a);
	}
}
