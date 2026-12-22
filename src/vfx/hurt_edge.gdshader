shader_type canvas_item;
render_mode unshaded;
// Red from the edges of the screen when the player is hurt. The center stays clear.

uniform float strength = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.07, 0.05);

void fragment() {
	vec2 from_center = abs(UV * 2.0 - 1.0);
	float edge = length(pow(from_center, vec2(2.0)));
	COLOR = vec4(color, smoothstep(0.55, 1.3, edge) * strength);
}
