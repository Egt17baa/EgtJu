shader_type spatial;
render_mode specular_schlick_ggx;
// What works in a place: its paint is in its corners, and an alpha of 0 there is a light. In a fight, the amber ones blink.

// 0: calm; 1: there is a fight. beat: of the blinking, from 0 to 1.
uniform float alarm = 0.0;
uniform float beat = 0.0;

void fragment() {
	float lamp = 1.0 - step(0.5, COLOR.a);
	float amber = step(COLOR.b, 0.3);
	ALBEDO = COLOR.rgb * (1.0 - lamp);
	ROUGHNESS = 0.55;
	METALLIC = 0.15;
	EMISSION = COLOR.rgb * lamp * mix(1.6, mix(0.5, 5.0 * beat + 0.4, amber), alarm);
}
