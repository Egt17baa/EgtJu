shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// The ring of light that closes on the floor before the tide of the gravity yard comes: when it gets to the floor that
/// holds, it is there. UV.x is the way around, UV.y goes across. See yard_life.gd.

uniform float radius = 20.0;
uniform float width = 1.6;
uniform float strength = 0.0;
uniform vec3 color : source_color = vec3(0.45, 0.75, 1.0);

void vertex() {
	float turn = UV.x * TAU;
	VERTEX = vec3(sin(turn), 0.0, cos(turn)) * (radius + UV.y * width);
}

void fragment() {
	// Sharp towards the middle, where it goes, and with a wake.
	float across = smoothstep(0.0, 0.08, UV.y) * pow(1.0 - UV.y, 2.0) + step(UV.y, 0.14) * step(0.04, UV.y);
	ALBEDO = color * across * strength;
}
