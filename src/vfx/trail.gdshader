shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// The wake of a launched piece: a strip from its tail (UV.y 0) to the piece (1),
// along -Z, always facing the camera.

#include "res://src/vfx/cover.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
instance uniform float power = 1.0;
instance uniform float width = 0.5;
instance uniform float slide = 0.0;
instance uniform vec3 color : source_color = vec3(0.4, 0.7, 1.0);

varying float seen;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(0.0, 0.0, -UV.y, 1.0)).xyz;
	vec3 next = (MODELVIEW_MATRIX * vec4(0.0, 0.0, -UV.y - 0.1, 1.0)).xyz;
	vec3 across = cross(normalize(next - at), normalize(at));
	// From behind it would be a white blot on the crosshair.
	seen = smoothstep(0.03, 0.2, length(across));
	vec3 side = normalize(across + vec3(0.00001));
	VERTEX = at + side * (UV.x - 0.5) * 2.0 * width * mix(0.2, 1.0, UV.y);
}

void fragment() {
	float off = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	float strands = texture(noise, vec2(UV.x * 0.55, UV.y * 0.25 - slide)).r;
	float halo = pow(1.0 - off, 1.6) * smoothstep(0.25, 0.75, strands + UV.y * 0.35);
	float core = smoothstep(0.3, 0.0, off) * UV.y;
	ALBEDO = (color * halo * 1.5 + vec3(0.9, 0.95, 1.0) * core) * UV.y * UV.y * power * seen;
	ALPHA = cover(ALBEDO, 0.6);
}
