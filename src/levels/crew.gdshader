shader_type spatial;
render_mode specular_schlick_ggx;
// What works in a place: its paint is in its corners, and an alpha of 0 there is a light. In a fight, the amber ones blink.
// Each one is a single mesh; u says which part moves by itself: see tools/blender/hangar_crew.py.

// 0: calm; 1: there is a fight. beat: of the blinking, from 0 to 1.
uniform float alarm = 0.0;
uniform float beat = 0.0;
// Where a robot holds its box.
const vec3 HELD = vec3(0.0, 0.62, 0.92);

void vertex() {
	if (UV.x > 0.75) {
		// The trolley: how far along its bridge, and how much what hangs from it stays behind, in x and in z.
		float below = -VERTEX.y;
		VERTEX.x += INSTANCE_CUSTOM.x + below * INSTANCE_CUSTOM.y;
		VERTEX.z += below * INSTANCE_CUSTOM.z;
	} else if (UV.x > 0.25) {
		// The box, whole or not there.
		VERTEX = mix(HELD, VERTEX, INSTANCE_CUSTOM.x);
	}
}

void fragment() {
	float lamp = 1.0 - step(0.5, COLOR.a);
	float amber = step(COLOR.b, 0.3);
	ALBEDO = COLOR.rgb * (1.0 - lamp);
	ROUGHNESS = 0.55;
	METALLIC = 0.15;
	EMISSION = COLOR.rgb * lamp * mix(1.6, mix(0.5, 5.0 * beat + 0.4, amber), alarm);
}
