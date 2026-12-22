shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// The air that shines around the core. It always faces the camera, in front of the ball.

uniform vec3 color : source_color = vec3(1.0, 0.42, 0.08);
uniform float strength = 0.55;
uniform float core_radius = 3.0;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - center);
	vec3 place = center + to_camera * core_radius
			+ INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float away = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = color * strength * away * away * away * (1.0 + 0.06 * sin(TIME * 1.9));
}
