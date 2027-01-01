shader_type canvas_item;
render_mode unshaded;
// Red that grows softly towards the edges of the screen when the player is hurt.

// Of the very edge.
uniform float strength = 0.0;
// How far it comes in, as a part of the height.
uniform float reach = 0.14;
uniform vec3 color : source_color = vec3(1.0, 0.07, 0.05);

void fragment() {
	// All in heights, so that the band is as wide on every side. Its corners are round.
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 to_edge = (0.5 - abs(UV - 0.5)) * vec2(aspect, 1.0);
	float near = min(length(max(reach - to_edge, 0.0)) / reach, 1.0);
	COLOR = vec4(color, near * near * near * strength);
}
