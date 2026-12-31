shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// The arrows of StationWeight. Each quad of the mesh is one: NORMAL says at which side of the body and UV2 are its own
// random numbers. The scale of each instance is half the size of who it is around.

#include "res://src/vfx/cover.gdshaderinc"

instance uniform float strength = 0.0;
instance uniform float clock = 0.0;
instance uniform vec3 color : source_color = vec3(0.5, 0.55, 1.0);

varying float light;

void vertex() {
	float t = fract(UV2.x + clock * (0.55 + 0.25 * UV2.y));
	vec3 half_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec2 side = normalize(NORMAL.xz + vec2(0.0001));
	// It sinks faster and faster.
	float height = mix(1.25, -1.05, t * (0.55 + 0.45 * t));
	vec3 at = MODEL_MATRIX[3].xyz + vec3(side.x * half_size.x, height * half_size.y, side.y * half_size.z);
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float size = 0.1 + 0.006 * -seen.z;
	// Upright, whatever the view does.
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 across = normalize(cross(up, -seen));
	VERTEX = seen + (across * (UV.x - 0.5) + up * (UV.y - 0.5) * 1.3) * 2.0 * size;
	light = strength * smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.75, t);
}

void fragment() {
	// Two arrows that point down, one after the other.
	float across = abs(UV.x - 0.5) * 2.0;
	float along = UV.y - across * 0.36;
	float arrow = 0.0;
	for (int i = 0; i < 2; i++) {
		float start = 0.06 + 0.3 * float(i);
		arrow += smoothstep(start - 0.05, start, along) * (1.0 - smoothstep(start + 0.13, start + 0.18, along)) * (1.0 - 0.45 * float(i));
	}
	arrow *= 1.0 - smoothstep(0.82, 0.92, across);
	ALBEDO = color * arrow * light * 0.8;
	ALPHA = cover(ALBEDO, 0.8);
}
