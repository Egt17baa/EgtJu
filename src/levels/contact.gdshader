shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// The dark spot under something that stands on the floor, where no light arrives.

uniform vec3 color : source_color = vec3(0.01, 0.015, 0.03);
uniform float strength = 0.5;
/// Of the narrow part right under it, where it touches the floor.
uniform float touch_strength = 0.55;

void fragment() {
	// Between a circle and a square: what stands on it can be either.
	vec2 out_from = abs(UV * 2.0 - 1.0);
	float away = clamp(1.0 - pow(pow(out_from.x, 2.7) + pow(out_from.y, 2.7), 1.0 / 2.7), 0.0, 1.0);
	float wide = smoothstep(0.0, 0.75, away) * strength;
	float touch = smoothstep(0.16, 0.42, away) * touch_strength;
	ALBEDO = color;
	ALPHA = 1.0 - (1.0 - wide) * (1.0 - touch);
}
