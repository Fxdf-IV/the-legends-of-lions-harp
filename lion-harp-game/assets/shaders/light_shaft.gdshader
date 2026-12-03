// Feixe de luz aditivo: o alfa vem das cores de vértice (forte no alto, zero embaixo);
// o brilho respira devagar e tem faixas que deslizam, como poeira cruzando a luz.
shader_type canvas_item;
render_mode blend_add;

uniform float phase = 0.0;
uniform float intensity = 1.0;

void fragment() {
	float breathe = 0.72 + 0.28 * sin(TIME * 0.55 + phase);
	float bands = 0.82 + 0.18 * sin(UV.x * 18.0 + TIME * 0.9 + phase * 2.0);
	COLOR = vec4(COLOR.rgb, COLOR.a * breathe * bands * intensity);
}
