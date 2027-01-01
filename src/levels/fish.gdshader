shader_type spatial;
render_mode specular_schlick_ggx;
/// A fish of the gravity yard, made of metal and light: its paint is in its corners, and an alpha of 0 there is a light.
/// It swims with its tail: see yard_life.gd and tools/blender/yard_life.py. It looks to its +z.

void vertex() {
	float beat = sin(TIME * (5.0 + 3.0 * INSTANCE_CUSTOM.x) + INSTANCE_CUSTOM.x * 40.0 + VERTEX.z * 2.6);
	float back = clamp(0.35 - VERTEX.z, 0.0, 2.0);
	VERTEX.x += beat * back * back * 0.16;
}

void fragment() {
	float lamp = 1.0 - step(0.5, COLOR.a);
	ALBEDO = COLOR.rgb * (1.0 - lamp);
	ROUGHNESS = 0.35;
	METALLIC = 0.25;
	EMISSION = COLOR.rgb * lamp * 2.2;
}
