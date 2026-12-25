shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_back, depth_draw_never;
/// The air that a lamp lights under it: a cone, that needs no volumetric fog. It has no edge, and it is not there for
/// whoever is inside. See Look.add_shafts().

uniform vec3 color : source_color = vec3(0.4, 0.8, 1.0);
/// Set by Look, with all the lamps of the level.
uniform float lamps = 1.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// From its lamp, at 1, to where it is lost.
	float down = local.y + 0.5;
	float turn = atan(local.z, local.x);
	float streaks = 0.75 + 0.25 * sin(turn * 9.0 + TIME * 0.13) * sin(turn * 5.0 - TIME * 0.09);
	float power = facing * facing * facing * smoothstep(0.0, 0.75, down) * smoothstep(1.0, 0.93, down) * streaks;
	ALBEDO = color * lamps * power * smoothstep(1.0, 7.0, -VERTEX.z);
}
