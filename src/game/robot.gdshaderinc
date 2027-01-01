// What all the robots that fight have in common, whatever they are made of: how they thin out in front of the
// player, and what the hits leave on them. Place is where each point was before any bone moved it.

/// Closer than this to the camera, in metres, it is between it and the player, whom it must
/// not hide: see CameraRig. 0: nobody is hidden.
global uniform float veil_depth;

/// From 0 to 1: how much of its health it has lost.
instance uniform float wound = 0.0;
/// The last hits: where, as in place, and how large.
instance uniform vec4 mark_0 = vec4(0.0);
instance uniform vec4 mark_1 = vec4(0.0);
instance uniform vec4 mark_2 = vec4(0.0);
instance uniform vec4 mark_3 = vec4(0.0);
/// Of the last one, from 1 to 0.
instance uniform float mark_heat = 0.0;

/// Of a robot that is on top of the camera, what is still seen, and in how many metres it
/// becomes whole.
const float LEAST = 0.1;
const float VEIL_EDGE = 1.4;

/// Soft spots from 0 to 1, with no seams.
float clouds(vec3 at) {
	vec3 cell = floor(at);
	vec3 part = fract(at);
	part = part * part * (3.0 - 2.0 * part);
	vec4 corners = vec4(0.0, 57.0, 113.0, 170.0) + dot(cell, vec3(1.0, 57.0, 113.0));
	vec4 near = mix(fract(sin(corners) * 43758.55), fract(sin(corners + 1.0) * 43758.55), part.x);
	vec2 level = mix(near.xz, near.yw, part.y);
	return mix(level.x, level.y, part.z);
}

/// Ordered 4x4 pattern, from 1/32 to 31/32, as in debris.gdshader.
float dither(vec2 pixel) {
	uvec2 p = uvec2(pixel) & uvec2(3u);
	uint x = p.x ^ p.y;
	uint rank = ((x & 1u) << 3u) | ((p.y & 1u) << 2u) | (x & 2u) | (p.y >> 1u);
	return (float(rank) + 0.5) / 16.0;
}

bool is_veiled(vec2 pixel, float away) {
	return away < veil_depth && dither(pixel) > mix(LEAST, 1.0, smoothstep(veil_depth - VEIL_EDGE, veil_depth, away));
}

/// The metal gives inwards.
vec3 dent(vec4 mark, vec3 from) {
	float near = smoothstep(mark.w, 0.0, distance(from, mark.xyz));
	return normalize(vec3(mark.x, 0.0, mark.z) + 0.001) * near * mark.w * -0.4;
}

vec3 dents(vec3 from) {
	return dent(mark_0, from) + dent(mark_1, from) + dent(mark_2, from) + dent(mark_3, from);
}

/// How burnt it is there, and how scraped around it.
vec2 look_at(vec4 mark, vec3 from, float rough) {
	if (mark.w <= 0.0) {
		return vec2(0.0);
	}
	float r = distance(from, mark.xyz) / mark.w + (rough - 0.5) * 0.5;
	return vec2(1.0 - smoothstep(0.35, 1.0, r), smoothstep(0.5, 0.62, r) * (1.0 - smoothstep(0.7, 0.86, r)));
}

/// Soot, bare metal and what is still hot. kept: of its lights, what goes on over the soot.
void show_wounds(vec3 from, float kept, inout vec3 albedo, inout float metallic, inout float roughness, inout vec3 emission) {
	if (wound <= 0.0) {
		return;
	}
	float rough = clouds(from * 9.0);
	vec2 last = look_at(mark_0, from, rough);
	vec2 all = max(max(last, look_at(mark_1, from, rough)), max(look_at(mark_2, from, rough), look_at(mark_3, from, rough)));
	float soot = smoothstep(1.0 - 0.75 * wound, 1.2 - 0.75 * wound, clouds(from * 2.2) + rough * 0.4);
	float scraped = all.y * (1.0 - all.x);
	albedo = mix(albedo, vec3(0.5, 0.5, 0.52), scraped * 0.85) * (1.0 - 0.93 * all.x) * (1.0 - 0.8 * soot);
	metallic = mix(metallic, 0.7, scraped);
	roughness = mix(roughness, 0.9, max(all.x, soot));
	emission *= 1.0 - all.x * (1.0 - kept);
	emission += vec3(1.0, 0.72, 0.28) * mark_heat * last.y * 1.6;
}
