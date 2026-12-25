shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// Sparks in the air: they rise, sway and fade by themselves.

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.36);
/// From 0 to 1: they are sparks no longer, only dust in the light.
uniform float asleep = 0.0;
uniform float height = 14.0;

varying float brightness;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float own = fract(sin(dot(home.xz, vec2(12.99, 78.23))) * 437.58);
	float rise = fract(home.y / height + TIME * (0.012 + own * 0.02));
	vec3 place = vec3(home.x + sin(TIME * 0.4 + own * 40.0) * 0.7, rise * height,
			home.z + cos(TIME * 0.33 + own * 70.0) * 0.7);
	float distance_to_camera = distance(place, CAMERA_POSITION_WORLD);
	// Neither a blot next to the camera nor less than a pixel far away.
	float size = 0.35 + own * 0.6 + distance_to_camera * 0.02;
	place += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	brightness = sin(rise * PI) * smoothstep(1.5, 5.0, distance_to_camera) * (0.6 + 0.4 * sin(TIME * 2.0 + own * 90.0));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float away = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = mix(color, vec3(0.3, 0.42, 0.5), asleep) * away * away * brightness;
}
