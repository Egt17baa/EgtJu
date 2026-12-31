shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The thread of light from the floor to what comes down. See StationDrop.

#include "res://src/vfx/cover.gdshaderinc"

instance uniform vec3 color : source_color = vec3(0.2, 1.0, 0.6);

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = color * pow(facing, 3.0) * mix(0.3, 0.75, 1.0 - UV.y);
	ALPHA = cover(ALBEDO, 0.5);
}
