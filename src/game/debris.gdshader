shader_type spatial;
// Every piece of debris, drawn by DebrisView. INSTANCE_CUSTOM: x, 1 while in orbit; y,
// how much the vortex makes it shine; z, 1 if it comes from a robot: it lies among what is
// left of it, and has to be known as something to be taken.
// Pieces in orbit thin out, dot by dot, where they would hide the crosshair, the
// character or an enemy.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform float metallic = 1.0;
uniform vec3 glow_color : source_color = vec3(0.42, 0.3, 1.0);
// The center of the vortex, in world space.
uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
// Center and radius of the enemies, in world space.
const int MAX_TARGETS = 6;
uniform vec4 targets[MAX_TARGETS];
uniform int target_count = 0;

global uniform float wear_near;

#include "res://src/levels/wear.gdshaderinc"
const float WEAR_METRES = 0.9;

varying flat vec3 state;
varying vec3 place;

const float LEAST = 0.14;
// Half length and radius of the character, with some air around it.
const float BODY_HALF = 0.6;
const float BODY_RADIUS = 0.42;

void vertex() {
	state = INSTANCE_CUSTOM.xyz;
	place = VERTEX;
}

// Ordered 4x4 pattern, from 1/32 to 31/32.
float dither(vec2 pixel) {
	uvec2 p = uvec2(pixel) & uvec2(3u);
	uint x = p.x ^ p.y;
	uint rank = ((x & 1u) << 3u) | ((p.y & 1u) << 2u) | (x & 2u) | (p.y >> 1u);
	return (float(rank) + 0.5) / 16.0;
}

// 0 in the middle of what must be seen, 1 away from it.
float clearance(vec3 at, vec2 screen_uv, vec2 screen_size, mat4 view) {
	vec2 from_center = (screen_uv - 0.5) * vec2(screen_size.x / screen_size.y, 1.0);
	float result = smoothstep(0.07, 0.15, length(from_center));
	result = min(result, smoothstep(1.8, 3.6, -at.z));
	vec3 player = (view * vec4(focus, 1.0)).xyz;
	if (at.z > player.z) {
		// Where this line of sight passes by the character.
		vec3 offset = at * (player.z / at.z) - player;
		vec3 up = view[1].xyz;
		// The center of the vortex is above the middle of the body.
		offset -= up * clamp(dot(offset, up), -0.65 - BODY_HALF, -0.65 + BODY_HALF);
		result = min(result, smoothstep(BODY_RADIUS, BODY_RADIUS + 0.4, length(offset)));
	}
	for (int i = 0; i < target_count; i++) {
		vec3 enemy = (view * vec4(targets[i].xyz, 1.0)).xyz;
		if (at.z > enemy.z && enemy.z < -0.5) {
			vec3 offset = at * (enemy.z / at.z) - enemy;
			result = min(result, smoothstep(targets[i].w, targets[i].w * 1.5, length(offset)));
		}
	}
	return result;
}

void fragment() {
	if (state.x > 0.5) {
		float seen = mix(LEAST, 1.0, clearance(VERTEX, SCREEN_UV, VIEWPORT_SIZE, VIEW_MATRIX));
		if (dither(FRAGCOORD.xy) > seen) {
			discard;
		}
	}
	vec3 color = texture(albedo_map, UV).rgb;
	// Red is only for danger: here it becomes a dark steel.
	float red = clamp((color.r - max(color.g * 4.5, color.b)) * 6.0, 0.0, 1.0);
	color = mix(color, vec3(0.55, 0.62, 0.72) * (0.1 + color.r * 0.7), red);
	// Clean and pale, as nothing of the wreck is.
	color = mix(color, vec3(0.66, 0.69, 0.78) * (0.3 + 1.1 * max(color.r, max(color.g, color.b))), state.z * 0.8);
	vec3 orm = texture(orm_map, UV).rgb;
	// The same for the whole draw, as derivatives need: inside what depends on the pixel they are not defined.
	if (wear_near > 0.0) {
		vec3 flat_normal = cross(dFdx(place), dFdy(place));
		float near = 1.0 - smoothstep(wear_near * 0.35, wear_near * 0.7, -VERTEX.z);
		if (near > 0.0) {
			// Their textures have the large marks; these are the ones that are seen from a step away.
			vec4 wear = read_wear(lay(place, flat_normal, WEAR_METRES).at, -VERTEX.z);
			color = mix(color, color * 1.5 + 0.03, wear.r * near * 0.4);
			color *= 1.0 - 0.12 * wear.a * near;
			orm.g = clamp(orm.g * mix(1.0, 0.55 + 0.9 * wear.g, near) - wear.r * near * 0.12, 0.08, 1.0);
		}
	}
	ALBEDO = color;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b * metallic;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = glow_color * state.y * (0.02 + 0.6 * edge * edge * edge);
	EMISSION += glow_color * state.z * (1.0 - state.x) * (0.03 + 0.75 * edge * edge);
}
