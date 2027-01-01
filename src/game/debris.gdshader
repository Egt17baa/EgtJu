shader_type spatial;
// Every piece of debris, drawn by DebrisView. INSTANCE_CUSTOM: x, 1 while in orbit; y,
// how much the vortex makes it shine; z, 1 if it comes from a robot: it lies among what is
// left of it, and has to be known as something to be taken; w, its look, from 0 to 1: its color, whether it has lost what
// was loose, and its dents. At 0 it is as it was made.
// UV2: x, how bright it is, if it is a light; y, its kind. CUSTOM0: where it is in its box, from -1 to 1, and 1 if it is loose.
// Pieces in orbit thin out, dot by dot, where they would hide the crosshair, the
// character or an enemy.

// In its alpha, how much of the color of each piece it takes.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform vec3 lamp_color : source_color = vec3(0.1, 0.78, 1.0);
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

// Four of each kind, linear. Never red: that is danger.
const int COLORS = 4;
const vec3 PALETTE[20] = vec3[](
	vec3(0.004, 0.147, 0.711), vec3(0.004, 0.190, 0.600), vec3(0.030, 0.100, 0.800), vec3(0.010, 0.110, 0.520),
	vec3(0.010, 0.296, 0.064), vec3(0.200, 0.448, 0.013), vec3(0.070, 0.460, 0.110), vec3(0.016, 0.340, 0.130),
	vec3(0.828, 0.420, 0.010), vec3(0.890, 0.604, 0.055), vec3(0.604, 0.319, 0.022), vec3(0.800, 0.480, 0.020),
	vec3(0.012, 0.420, 0.420), vec3(0.060, 0.620, 0.560), vec3(0.006, 0.230, 0.270), vec3(0.020, 0.500, 0.380),
	vec3(0.263, 0.180, 0.780), vec3(0.420, 0.360, 0.860), vec3(0.171, 0.110, 0.620), vec3(0.500, 0.480, 0.787));
// Of what is loose, how much there is; and of all, how many have a dent, and how deep it is, in metres.
const float KEPT = 0.55;
const float DENTED = 0.6;
const float DENT = 0.055;
// Of a barrel, whose outline tells what it is.
const float ROUND_DENT = 0.02;
const int BARREL = 1;

varying flat vec3 state;
varying flat vec3 tint;
varying flat float is_lamp;
varying vec3 place;

const float LAMP = 1.3;
const float LEAST = 0.14;
// Half length and radius of the character, with some air around it.
const float BODY_HALF = 0.6;
const float BODY_RADIUS = 0.42;

void vertex() {
	state = INSTANCE_CUSTOM.xyz;
	float look = INSTANCE_CUSTOM.w;
	tint = PALETTE[int(UV2.y + 0.5) * COLORS + min(int(look * float(COLORS)), COLORS - 1)];
	is_lamp = step(0.5, UV2.x);
	// The same number, further on, serves for all the rest.
	vec3 chances = fract(look * vec3(37.0, 61.0, 113.0));
	if (chances.y > 1.0 - DENTED) {
		vec3 corner = (step(0.5, fract(chances.yzx * 7.0)) * 2.0 - 1.0) * vec3(0.8, 0.9, 0.8);
		VERTEX -= normalize(corner) * (int(UV2.y + 0.5) == BARREL ? ROUND_DENT : DENT) * (1.0 - smoothstep(0.0, 0.8, distance(CUSTOM0.xyz, corner)));
	}
	if (CUSTOM0.w > 0.5 && chances.x > KEPT) {
		VERTEX = vec3(0.0);
	}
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
	vec4 painted = texture(albedo_map, UV);
	vec3 color = painted.rgb * mix(vec3(1.0), tint, painted.a);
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
	METALLIC = orm.b;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = glow_color * state.y * (0.02 + 0.6 * edge * edge * edge);
	if (is_lamp > 0.5) {
		ALBEDO = vec3(0.01);
		EMISSION += lamp_color * LAMP;
	}
	EMISSION += glow_color * state.z * (1.0 - state.x) * (0.03 + 0.75 * edge * edge);
}
