shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// A bolt along -Z from 0 to 1, made by Lightning. UV.y goes along the bolt, UV.x
// across, and UV2 says where each branch leaves the trunk and which way.
// The shape jumps to another, but fewer than three times per second: each jump is a flash.

#include "res://src/vfx/cover.gdshaderinc"

instance uniform float age = 0.0;
instance uniform float seed = 0.0;
instance uniform float power = 1.0;
instance uniform float width = 0.06;
instance uniform vec3 color : source_color = vec3(0.45, 0.7, 1.0);

float hash(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

float noise_at(float x, float key) {
	float cell = floor(x);
	return mix(hash(cell + key), hash(cell + 1.0 + key), fract(x)) * 2.0 - 1.0;
}

vec3 trunk(float t, float key) {
	float pinned = sin(t * PI);
	vec2 off = vec2(noise_at(t * 6.0, key), noise_at(t * 6.0, key + 37.0)) * 0.13
			+ vec2(noise_at(t * 17.0, key + 11.0), noise_at(t * 17.0, key + 53.0)) * 0.05;
	return vec3(off * pinned, -t);
}

vec3 place(float t, vec2 branch, float key) {
	if (branch.x == 0.0) {
		return trunk(t, key);
	}
	// A branch: leaves the trunk and gets lost.
	vec3 start = trunk(branch.x, key);
	float angle = branch.y * TAU + key;
	vec3 way = vec3(cos(angle) * 0.5, sin(angle) * 0.5, -0.75) * 0.38;
	vec2 off = vec2(noise_at(t * 7.0, key + branch.y * 71.0), noise_at(t * 7.0, key + branch.y * 97.0)) * 0.06 * t;
	return start + way * t + vec3(off, 0.0);
}

void vertex() {
	float key = seed + floor(age * 2.5) * 7.31;
	float t = UV.y;
	vec3 at = (MODELVIEW_MATRIX * vec4(place(t, UV2, key), 1.0)).xyz;
	vec3 next = (MODELVIEW_MATRIX * vec4(place(t + 0.02, UV2, key), 1.0)).xyz;
	vec3 side = normalize(cross(next - at, at) + vec3(0.00001));
	float thin = UV2.x == 0.0 ? 1.0 : 0.55 * (1.0 - t * 0.8);
	VERTEX = at + side * (UV.x - 0.5) * 2.0 * (width + 0.004 * -at.z) * thin * 2.2;
}

void fragment() {
	float off = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	float core = smoothstep(0.32, 0.1, off);
	float halo = pow(1.0 - off, 2.5);
	ALBEDO = (color * halo * 1.1 + vec3(1.0) * core * 1.6) * power;
	ALPHA = cover(ALBEDO, 0.5);
}
