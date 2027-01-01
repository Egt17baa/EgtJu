shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_schlick_ggx;
/// The straps that held the cargo, loose now: they stand where nothing weighs, and lie on the floor as soon as something does.
/// Of a dull grey, so that nobody takes them for a light, a danger or a mark.
/// UV.x: from one edge to the other; UV.y: from its hook in the floor to its buckle. INSTANCE_CUSTOM: how much it is held, from
/// 0 to 1, its own luck and its length. See cargo_works.gd.

/// Seconds.
uniform float clock = 0.0;
uniform vec3 cloth : source_color = vec3(0.20, 0.23, 0.29);
uniform vec3 seam : source_color = vec3(0.38, 0.42, 0.48);
uniform vec3 buckle : source_color = vec3(0.10, 0.14, 0.24);

void vertex() {
	float t = UV.y;
	float held = INSTANCE_CUSTOM.x;
	float turn = INSTANCE_CUSTOM.y * TAU;
	// How far from upright, and more at its end, which is the last to rise.
	float lean = (1.0 - held) * 1.5 + 0.28 * held * sin(clock * 0.8 + turn + t * 2.4) * t;
	float along = t * INSTANCE_CUSTOM.z;
	float side = 0.34 * t * t * sin(clock * 0.55 + turn * 1.7 - t * 3.0) * held;
	VERTEX = vec3(VERTEX.x * (t > 0.95 ? 1.7 : 1.0) + side, 0.03 + along * cos(lean), along * sin(lean));
	NORMAL = normalize(vec3(0.0, sin(lean), cos(lean)) + vec3(0.0, 0.35, 0.0));
}

void fragment() {
	float line = step(0.36, UV.x) - step(0.64, UV.x);
	ALBEDO = mix(mix(cloth, seam, line), buckle, step(0.95, UV.y));
	ROUGHNESS = 0.7;
}
