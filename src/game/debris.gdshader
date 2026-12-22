shader_type spatial;
// One material for every piece: vertex color, whose alpha says how much it glows.
// Pieces in orbit thin out, dot by dot, where they would hide the crosshair or the
// character. Their neon stays more visible, so they still read as a shield.

// The center of the vortex, in world space.
uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
// 1 while in orbit.
instance uniform float in_orbit = 0.0;

const float METAL_LEFT = 0.12;
const float NEON_LEFT = 0.5;
// Half length and radius of the character, with some air around it.
const float BODY_HALF = 0.75;
const float BODY_RADIUS = 0.42;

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
		offset -= up * clamp(dot(offset, up), -0.5 - BODY_HALF, -0.5 + BODY_HALF);
		result = min(result, smoothstep(BODY_RADIUS, BODY_RADIUS + 0.4, length(offset)));
	}
	return result;
}

void fragment() {
	if (in_orbit > 0.5 && !IN_SHADOW_PASS) {
		float least = mix(METAL_LEFT, NEON_LEFT, step(0.5, COLOR.a));
		float seen = mix(least, 1.0, clearance(VERTEX, SCREEN_UV, VIEWPORT_SIZE, VIEW_MATRIX));
		if (dither(FRAGCOORD.xy) > seen) {
			discard;
		}
	}
	// Squared, the neon keeps its hue instead of burning to white.
	EMISSION = COLOR.rgb * COLOR.rgb * COLOR.a * 1.5;
	ALBEDO = COLOR.rgb * (1.0 - COLOR.a);
	METALLIC = 0.3 * (1.0 - COLOR.a);
	ROUGHNESS = 0.42;
}
