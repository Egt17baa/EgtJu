shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// The dark spot under something that stands on the floor, where no light arrives.

uniform vec3 color : source_color = vec3(0.01, 0.015, 0.03);
uniform float strength = 0.62;

void fragment() {
	float away = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = color;
	ALPHA = smoothstep(0.0, 0.75, away) * strength;
}
