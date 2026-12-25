shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Threads of light that fall into the black hole along spirals. The mesh is made by
// SparkMesh: NORMAL is where each thread comes from and UV2 two random numbers.
// The position depends only on time, so nothing is simulated.

#include "res://src/vfx/cover.gdshaderinc"

uniform float phase = 0.0;
uniform float strength = 0.0;
uniform float reach = 5.0;
uniform vec3 far_color : source_color = vec3(0.5, 0.14, 1.0);
uniform vec3 near_color : source_color = vec3(1.0, 0.55, 1.0);

varying float glow;
varying float closeness;

vec3 place(vec3 from, float t, float start) {
	// Falls faster and faster, and turns more the closer it gets.
	float r = start * (1.0 - t * t);
	float angle = 2.6 * t * t * t + t;
	float c = cos(angle);
	float s = sin(angle);
	vec3 out_dir = normalize(from * vec3(1.0, 0.42, 1.0));
	return vec3(out_dir.x * c - out_dir.z * s, out_dir.y, out_dir.x * s + out_dir.z * c) * r;
}

void vertex() {
	float t = fract(phase * (0.55 + UV2.x * 0.5) + UV2.y);
	float start = reach * (0.45 + 0.55 * UV2.x);
	vec3 head = (MODELVIEW_MATRIX * vec4(place(NORMAL, t, start), 1.0)).xyz;
	vec3 tail = (MODELVIEW_MATRIX * vec4(place(NORMAL, max(t - 0.06, 0.0), start), 1.0)).xyz;
	vec3 along = head - tail;
	vec3 side = cross(along, head);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float width = 0.007 + 0.0011 * -head.z;
	VERTEX = mix(tail, head, UV.y) + side * (UV.x - 0.5) * 2.0 * width;
	closeness = t;
	glow = smoothstep(0.0, 0.25, t) * smoothstep(1.0, 0.93, t) * strength;
	// Never right in front of the camera.
	glow *= smoothstep(1.5, 4.0, -head.z);
	// Nor over the crosshair.
	vec4 seen = PROJECTION_MATRIX * vec4(head, 1.0);
	glow *= smoothstep(0.12, 0.4, length(seen.xy / seen.w * vec2(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0], 1.0)));
}

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = mix(far_color, near_color, closeness) * across * UV.y * glow * mix(0.7, 1.7, closeness);
	ALPHA = cover(ALBEDO, 0.5);
}
