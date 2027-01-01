shader_type spatial;
render_mode specular_schlick_ggx;
/// What lives on the rock of the station and around it: see tools/blender/beach_life.py. Its paint is in its corners, and an alpha of 0 there
/// is a light. u says which part it is, and v how far along it a point is. Its own data: x, what makes each one different.

/// What moves them: where it blows to, and how strong, 1 as always.
uniform vec2 wind = vec2(0.8, 0.6);
uniform float gust = 1.0;
/// How closed the flowers are: 0, open.
uniform float closed = 0.0;
/// Something heavy that has hit the ground: where, and how much of it is left.
uniform vec3 blow = vec3(0.0);
uniform float shock = 0.0;
/// Whoever comes near.
uniform vec3 visitor = vec3(0.0, -100.0, 0.0);
uniform float glow = 2.0;
/// How strong the veins of the medusas shine.
uniform float pulse = 1.0;

varying float shine;

void vertex() {
	float own = INSTANCE_CUSTOM.x * 6.28318;
	vec3 root = MODEL_MATRIX[3].xyz;
	shine = glow;
	if (UV.x < 0.4) {
		float from_flower = 0.0;
		if (UV.x > 0.1) {
			// The petals go up around their light.
			vec2 out_way = normalize(VERTEX.xz + vec2(0.0001));
			from_flower = max(VERTEX.y - UV.y, 0.0);
			VERTEX.xz -= out_way * from_flower * 0.55 * closed;
			VERTEX.y += from_flower * 0.25 * closed;
		}
		float high = UV.y * UV.y;
		float air = 0.45 + 0.35 * sin(TIME * 1.1 + root.x * 0.5 + root.z * 0.35 + own * 0.15) + 0.14 * sin(TIME * 2.7 + own);
		vec2 lean = wind * air * 0.20 * gust;
		vec2 from_blow = root.xz - blow.xz;
		lean += normalize(from_blow + vec2(0.001)) * shock * 0.7 * smoothstep(13.0, 2.0, length(from_blow));
		vec2 from_visitor = root.xz - visitor.xz;
		lean += normalize(from_visitor + vec2(0.001)) * 0.35 * smoothstep(3.2, 0.8, length(from_visitor));
		vec3 pushed = transpose(mat3(MODEL_MATRIX)) * vec3(lean.x, 0.0, lean.y);
		float scale = dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
		VERTEX += pushed / scale * high;
		VERTEX.y -= dot(lean, lean) * high * 0.45;
		shine = glow * mix(1.0, 0.30, closed);
	} else {
		// A medusa: its hem opens and closes, and its ribbons go after it.
		float beat = sin(TIME * 0.9 + own);
		if (UV.x < 0.6) {
			VERTEX.xz *= 1.0 + 0.13 * beat * UV.y * UV.y;
			VERTEX.y += 0.10 * beat * UV.y * UV.y;
		} else {
			float along = UV.y;
			VERTEX.x += sin(TIME * 0.8 - along * 3.2 + own) * 0.30 * along;
			VERTEX.z += cos(TIME * 0.65 - along * 2.7 + own * 1.7) * 0.24 * along - 0.7 * along * along;
			VERTEX.y += 0.10 * sin(TIME * 0.9 + own - along * 1.5);
		}
		shine = glow * pulse * (0.75 + 0.25 * beat);
	}
}

void fragment() {
	float lamp = 1.0 - step(0.5, COLOR.a);
	float medusa = step(0.4, UV.x);
	ALBEDO = COLOR.rgb * (1.0 - lamp) * mix(1.0, 0.45, medusa);
	ROUGHNESS = 0.55;
	// Their edges let some light through.
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = COLOR.rgb * mix(mix(0.10, 0.16 + 0.95 * rim * rim, medusa), shine, lamp);
}
