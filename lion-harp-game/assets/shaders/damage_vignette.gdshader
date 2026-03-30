// assets/shaders/damage_vignette.gdshader
// Vignette vermelho que aparece apenas nas bordas da tela quando o herói toma dano.
// O centro da tela permanece totalmente transparente.
shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// UV vai de 0.0 a 1.0; centraliza em -1..1
	vec2 uv = UV * 2.0 - 1.0;
	// Distância do centro — maior nas bordas
	float dist = length(uv);
	// Inicia o gradiente a partir de 55% da tela e atinge máximo nas bordas
	float vignette = smoothstep(0.55, 1.0, dist);
	float alpha = vignette * intensity;
	COLOR = vec4(0.85, 0.04, 0.04, alpha);
}
