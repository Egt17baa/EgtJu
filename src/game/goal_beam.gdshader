shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// The column of light over the place to go to. It fades upwards, and from close by, where it
// would only be in the way.

uniform vec3 color = vec3(0.05, 0.62, 1.0);
uniform float strength = 0.8;
const vec2 CLOSE = vec2(4.5, 9.0);

varying float near;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	near = smoothstep(CLOSE.x, CLOSE.y, distance(foot.xz, CAMERA_POSITION_WORLD.xz));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = 1.0 - UV.y * 2.0;
	ALBEDO = mix(color, vec3(0.7, 0.95, 1.0), facing * facing * 0.6);
	ALPHA = strength * near * smoothstep(0.0, 0.5, facing) * smoothstep(1.0, 0.35, up);
}
