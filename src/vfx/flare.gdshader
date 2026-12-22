shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// A flash of light that faces the camera, with a horizontal streak like the one of
// an anamorphic lens.

#include "res://src/vfx/cover.gdshaderinc"

instance uniform float power = 0.0;
instance uniform float size = 1.0;
instance uniform vec3 color : source_color = vec3(0.4, 0.8, 1.0);

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// A bit closer, so that it does not sink into what is exploding.
	center -= normalize(center) * min(size * 0.4, 1.0);
	VERTEX = center + vec3(VERTEX.x * 2.4, VERTEX.y, 0.0) * size * 2.0;
}

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * vec2(2.4, 1.0);
	float r = length(at);
	float core = pow(max(1.0 - r, 0.0), 3.0);
	float streak = pow(max(1.0 - abs(at.x) / 2.4, 0.0), 3.0) * pow(max(1.0 - abs(at.y) * 9.0, 0.0), 2.0);
	ALBEDO = mix(color, vec3(1.0), core * core) * (core * 1.3 + streak * 0.7) * power;
	ALPHA = cover(ALBEDO, 0.5);
}
