shader_type spatial;
render_mode specular_schlick_ggx;
/// Who lives in the plaza: see tools/blender/plaza_life.py. Their paint is in their corners, and an alpha of 0 there is a light. u says which
/// part moves by itself, and v how far along it a point is. What each one does now comes in its own data.

/// How strong the air moves the clothes: 1, as always.
uniform float wind = 1.0;
/// Of their lights.
uniform float glow = 2.2;

/// What goes down into the pot of a gardener, and how far.
const float HIDDEN = 0.47;
/// The shoulder of its arms, and of the wings of a dove.
const vec3 SHOULDER = vec3(0.0, 0.65, 0.04);

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	if (UV.x > 0.9) {
		// The arms: y, how far they tip the can; and they hide with the rest.
		float c = cos(own.y);
		float s = sin(own.y);
		vec3 at = VERTEX - SHOULDER;
		VERTEX = SHOULDER + vec3(at.x, at.y * c - at.z * s, at.y * s + at.z * c);
		VERTEX = mix(VERTEX, vec3(VERTEX.x * 0.3, 0.36, VERTEX.z * 0.25), own.x);
	} else if (UV.x > 0.7) {
		// Clothes: the further from their line, the more.
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float gust = sin(TIME * 1.3 + at.x * 0.9 + at.z * 0.7) * 0.6 + sin(TIME * 2.9 + at.x * 2.3 + at.z * 2.1) * 0.25 + 0.35;
		VERTEX.z += gust * wind * UV.y * UV.y * 0.28;
		VERTEX.y += abs(gust) * wind * UV.y * UV.y * 0.05;
		NORMAL = normalize(NORMAL + vec3(0.0, gust * wind * UV.y * 0.5, 0.0) * sign(NORMAL.z));
	} else if (UV.x > 0.4) {
		// Wings: x, where they are in a beat; y, how wide they open; folded, they lie along the body.
		float beat = sin(own.x - UV.y * 0.9) * own.y;
		VERTEX.y += abs(VERTEX.x) * beat * 0.95 * (0.5 + 0.5 * UV.y);
		float side = sign(VERTEX.x);
		vec3 folded = vec3(side * (0.046 + 0.012 * UV.y), 0.035 - 0.012 * UV.y, VERTEX.z * 0.55 - abs(VERTEX.x) * 0.52 + 0.02);
		VERTEX = mix(folded, VERTEX, clamp(own.y * 1.6, 0.0, 1.0));
	} else if (UV.x > 0.2) {
		// The head: x, how hidden it is; z, where it looks.
		float c = cos(own.z);
		float s = sin(own.z);
		VERTEX.xz = vec2(VERTEX.x * c + VERTEX.z * s, VERTEX.z * c - VERTEX.x * s);
		VERTEX.y -= HIDDEN * own.x;
	}
}

void fragment() {
	float lamp = 1.0 - step(0.5, COLOR.a);
	ALBEDO = COLOR.rgb * (1.0 - lamp);
	ROUGHNESS = 0.62;
	// Something of the light that the walls around give back, as the rest of the plaza has.
	EMISSION = COLOR.rgb * mix(0.10, glow, lamp);
}
