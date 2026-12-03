// Névoa rasteira em pixel art: duas camadas de ruído deslizando em sentidos opostos,
// quantizadas em blocos de pixel e em poucos níveis de alfa para combinar com os sprites.
shader_type canvas_item;

uniform sampler2D noise_a : repeat_enable, filter_linear;
uniform sampler2D noise_b : repeat_enable, filter_linear;
uniform vec4 fog_color : source_color = vec4(0.58, 0.66, 0.82, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.2;
uniform vec2 rect_size = vec2(2560.0, 1664.0);
uniform vec2 drift_a = vec2(0.010, 0.003);
uniform vec2 drift_b = vec2(-0.006, 0.005);
uniform float pixel_step = 4.0;
uniform float levels = 5.0;

void fragment() {
	vec2 world = floor(UV * rect_size / pixel_step) * pixel_step;
	float a = texture(noise_a, world / 760.0 + TIME * drift_a).r;
	float b = texture(noise_b, world / 410.0 + TIME * drift_b).r;
	float n = smoothstep(0.42, 0.88, a * 0.62 + b * 0.38);
	n = floor(n * levels) / levels;
	// some nas bordas do retângulo para não marcar a parede
	vec2 e = min(UV, 1.0 - UV) * rect_size;
	float edge = clamp(min(e.x, e.y) / 90.0, 0.0, 1.0);
	COLOR = vec4(fog_color.rgb, n * density * edge);
}
