shader_type spatial;
render_mode specular_schlick_ggx;
/// The lamps that people left on the rock of the station, and the pods around it: see tools/blender/beach_life.py. Its paint is in its
/// corners, and an alpha of 0 there is a light. u says which part it is, and v, of a string, how far along it a point is. Its own data: x, what
/// makes each one different; y, how long its string is, 1 as it was made and 0 for none; z, 1 if it does not work any more.
/// There is no air there, so nothing sways: only what hits the ground shakes them.

/// How many of the lamps are off: 0, none.
uniform float dark = 0.0;
/// Something heavy that has hit the ground: where, and how much of it is left.
uniform vec3 blow = vec3(0.0);
uniform float shock = 0.0;
uniform float glow = 2.0;
/// How strong the lights of the pods are.
uniform float pulse = 1.0;

varying float shine;

void vertex() {
	if (UV.x > 0.4) {
		shine = glow * pulse;
	} else {
		float is_string = step(0.1, UV.x);
		VERTEX = mix(VERTEX, INSTANCE_CUSTOM.y > 0.01 ? VERTEX * vec3(INSTANCE_CUSTOM.y, 1.0, 1.0) : vec3(0.0), is_string);
		vec2 from_blow = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - blow.xz;
		// It goes to and fro as it dies out. What hangs goes further than the stakes that hold it.
		vec2 lean = normalize(from_blow + vec2(0.001)) * shock * cos(shock * 17.0) * smoothstep(14.0, 2.0, length(from_blow));
		lean *= 0.11 * VERTEX.y * VERTEX.y * (1.0 + 1.6 * is_string * sin(UV.y * 3.14159));
		VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(lean.x, 0.0, lean.y);
		// One after another.
		float own = INSTANCE_CUSTOM.x * 0.6;
		shine = glow * smoothstep(own, own + 0.4, 1.0 - dark) * (1.0 - INSTANCE_CUSTOM.z);
	}
}

void fragment() {
	float lamp = 1.0 - step(0.5, COLOR.a);
	// The glass of what is off can still be seen.
	ALBEDO = COLOR.rgb * mix(1.0, 0.35, lamp);
	ROUGHNESS = 0.55;
	EMISSION = COLOR.rgb * mix(0.10, shine, lamp);
}
