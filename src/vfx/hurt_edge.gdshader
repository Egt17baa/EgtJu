shader_type canvas_item;
render_mode unshaded;
// Red from the edges of the screen when the player is hurt. The center stays clear.

uniform float strength = 0.0;
// Nothing inside is touched. The part of the screen outside is 1 - 0.927 * start, up to 1.
uniform float start = 0.896;
uniform vec3 color : source_color = vec3(1.0, 0.07, 0.05);

void fragment() {
	vec2 from_center = abs(UV * 2.0 - 1.0);
	float edge = length(pow(from_center, vec2(2.0)));
	COLOR = vec4(color, smoothstep(start, start + 0.32, edge) * strength);
}
