shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
/// The fine rain that the balloon of the plaza lets fall. Each streak looks at the camera and falls again and again. Its own data: where it is
/// in its fall, from 0 to 1, and how fast it goes.

uniform float amount = 1.0;
/// How far it falls.
uniform float high = 9.0;
uniform vec3 color : source_color = vec3(0.80, 0.92, 1.0);

varying float fade;

void vertex() {
	float part = fract(INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.y);
	vec3 at = (MODEL_MATRIX * vec4(0.0, -part * high, 0.0, 1.0)).xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - at));
	vec3 there = at + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(there, 1.0);
	fade = smoothstep(0.0, 0.08, part) * smoothstep(1.0, 0.72, part) * amount;
}

void fragment() {
	ALBEDO = color;
	ALPHA = fade * 0.5 * (1.0 - abs(UV.y * 2.0 - 1.0));
}
