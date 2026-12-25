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
	float off = (UV.x - 0.5) * 2.0;
	float edge = clamp(abs(off), 0.0, 1.0);
	float strands = texture(noise, vec2(UV.x * 0.55, UV.y * 0.25 - slide)).r;
	float halo = pow(1.0 - edge, 1.8) * smoothstep(0.25, 0.75, strands + UV.y * 0.35);
	float core = smoothstep(0.24, 0.0, edge) * UV.y;
	// Two threads that wind around it: it was in orbit.
	float turn = UV.y * 15.0 - slide * 9.0;
	float wide = 0.62 * (1.0 - 0.45 * UV.y);
	float threads = smoothstep(0.13, 0.0, abs(off - sin(turn) * wide)) * (0.65 + 0.35 * cos(turn))
			+ smoothstep(0.13, 0.0, abs(off + sin(turn) * wide)) * (0.65 - 0.35 * cos(turn));
	ALBEDO = (color * (halo * 1.7 + threads * 0.9) + vec3(1.0, 0.94, 1.0) * core * 1.3) * UV.y * UV.y * power * seen;
	ALPHA = cover(ALBEDO, 0.6);
}
