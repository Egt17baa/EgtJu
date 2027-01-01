shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// The air that shines around the core: a crown of threads close to it, and shafts of light that go further and turn
/// slowly. It always faces the camera, in front of the ball.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.5, 0.1);
uniform float strength = 0.55;
uniform float core_radius = 3.0;
/// Side of the square, in radiuses of the core.
uniform float size = 9.0;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - center);
	vec3 place = center + to_camera * core_radius
			+ INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float away = clamp(1.0 - r, 0.0, 1.0);
	float turn = atan(at.y, at.x) / TAU;
	// From the edge of the ball, in radiuses.
	float out_of = max(r * size * 0.5 - 1.0, 0.0);
	float threads = textureLod(noise, vec2(turn * 5.0 + out_of * 0.03, out_of * 0.22 - TIME * 0.06), 0.0).r;
	float shafts = textureLod(noise, vec2(turn * 2.0 + TIME * 0.006, TIME * 0.008), 1.0).r;
	float crown = exp(-out_of * 3.4) * smoothstep(0.25, 0.8, threads) * 0.75;
	float air = away * away * away;
	ALBEDO = color * strength * (air * 0.8 + crown + away * away * smoothstep(0.42, 0.85, shafts) * 0.55 * smoothstep(0.0, 0.6, out_of));
}
