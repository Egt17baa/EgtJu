shader_type spatial;
render_mode shadows_disabled;
// Pieces of a drone that fly off, turn and shrink away. CUSTOM0 has the direction of
// each piece and a random number. Where it is depends only on its age.

instance uniform float age = 0.0;
instance uniform float seconds = 1.1;
instance uniform float speed = 9.0;
instance uniform vec3 color : source_color = vec3(0.3, 0.8, 1.0);
// How much they glow at first. With little, they are seen to be metal.
instance uniform float heat = 1.0;

varying float hot;

void vertex() {
	float t = age;
	vec3 axis = normalize(CUSTOM0.zxy + vec3(0.01));
	float angle = t * (8.0 + CUSTOM0.w * 14.0);
	float c = cos(angle);
	float s = sin(angle);
	float size = smoothstep(1.0, 0.65, t / seconds);
	vec3 local = VERTEX * size;
	local = local * c + cross(axis, local) * s + axis * dot(axis, local) * (1.0 - c);
	NORMAL = NORMAL * c + cross(axis, NORMAL) * s + axis * dot(axis, NORMAL) * (1.0 - c);
	vec3 path = CUSTOM0.xyz * speed * (0.4 + 0.6 * CUSTOM0.w) * (1.0 - exp(-1.6 * t)) / 1.6;
	path.y += 2.5 * t - 7.0 * t * t;
	float ground = 0.1 - MODEL_MATRIX[3].y;
	path.y = path.y < ground ? ground + (ground - path.y) * 0.25 : path.y;
	VERTEX = local + path;
	hot = exp(-t * 3.5);
}

void fragment() {
	ALBEDO = vec3(0.16, 0.17, 0.25);
	METALLIC = 0.4;
	ROUGHNESS = 0.4;
	EMISSION = mix(color, vec3(1.0), hot) * hot * 1.8 * heat;
}
