shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// A ball of light beyond the windows, drawn on their glass: the sky is painted there too,
/// so whatever is really farther away is behind it and is never seen.

uniform vec3 color : source_color = vec3(1.0, 0.42, 0.08);
uniform float strength = 0.0;
/// Where its center is, and how far its air shines, in m.
uniform vec3 center = vec3(30.0, 6.0, 2.0);
uniform float reach = 9.0;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(place - CAMERA_POSITION_WORLD);
	vec3 to_center = center - CAMERA_POSITION_WORLD;
	float away = clamp(1.0 - length(to_center - way * dot(to_center, way)) / reach, 0.0, 1.0);
	ALBEDO = color * strength * away * away * away;
}
