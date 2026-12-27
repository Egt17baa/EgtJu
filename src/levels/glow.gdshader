shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// A soft light in the air, round, over whatever is behind it. It breathes slowly.

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.3);
uniform float strength = 0.4;
/// How much of it comes and goes, and how many times in each second: far under 3.
uniform float breath = 0.18;
uniform float rate = 0.35;

void fragment() {
	float near = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = color * strength * near * near * (1.0 + breath * sin(TIME * TAU * rate));
}
