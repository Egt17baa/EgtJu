shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// The small crosses of StationMotes. Each quad of the mesh is one: NORMAL and UV2 are its own random numbers. They come
// up out of the mouth, go over in an arc and close in around the one who is mended.

#include "res://src/vfx/cover.gdshaderinc"

// To the player, from the origin.
instance uniform vec3 way = vec3(0.0, 0.0, -5.0);
instance uniform float flow = 0.0;
instance uniform float clock = 0.0;
instance uniform vec3 color : source_color = vec3(0.25, 1.0, 0.7);

const float SECONDS = 1.9;

varying float light;

void vertex() {
	float t = fract(UV2.x + clock / SECONDS * (0.85 + 0.3 * UV2.y));
	float far = length(way);
	// It leaves upwards and arrives from above.
	vec3 rise = vec3(0.0, 0.9 + far * 0.09, 0.0);
	// A third of the way each, so that they are as many everywhere.
	vec3 first = way * 0.3 + rise;
	vec3 last = way * 0.75 + rise * 0.7;
	vec3 a = mix(vec3(0.0), first, t);
	vec3 b = mix(first, last, t);
	vec3 c = mix(last, way, t);
	vec3 at = mix(mix(a, b, t), mix(b, c, t), t);
	// Around the way: wide in the middle, and around the body in the end.
	float turn = clock * 1.7 + UV2.y * TAU;
	at += (NORMAL * 0.35 * sin(t * PI) + vec3(cos(turn), 0.35 * NORMAL.y, sin(turn)) * 0.55 * smoothstep(0.55, 1.0, t));
	vec3 seen = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + at, 1.0)).xyz;
	float size = (0.1 + 0.011 * -seen.z) * (0.7 + 0.6 * UV2.y);
	VERTEX = seen + vec3(UV.x - 0.5, UV.y - 0.5, 0.0) * 2.0 * size;
	light = flow * smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.86, t);
}

void fragment() {
	vec2 at = abs(UV * 2.0 - 1.0);
	float arm = max(at.x, at.y);
	float cross = (1.0 - smoothstep(0.2, 0.28, min(at.x, at.y))) * (1.0 - smoothstep(0.66, 0.74, arm));
	float halo = pow(max(1.0 - length(at), 0.0), 2.0);
	ALBEDO = (mix(color, vec3(1.0), 0.25) * cross * 1.2 + color * halo * 0.6) * light;
	// In daylight too.
	ALPHA = cover(ALBEDO, 1.6);
}
