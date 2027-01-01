shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// What the hole takes from each piece that it holds or pulls: a thread of light that leaves it and falls in along a
// spiral, wide where it leaves and thin where it ends. Each one is an instance of Streams, at its piece.

#include "res://src/vfx/cover.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
/// Of the hole, and how far from it the threads end, in metres.
uniform vec3 center = vec3(0.0);
uniform float end_radius = 0.5;
uniform float flow = 0.0;
uniform vec3 near_color : source_color = vec3(1.0, 0.62, 1.0);
uniform vec3 far_color : source_color = vec3(0.55, 0.12, 1.0);

/// Turns that a thread gives around the hole, in radians.
const float WINDING = 2.3;

varying float along;
varying float power;
varying float seed;

/// t goes from the piece, 0, to the hole, 1.
vec3 place(vec3 offset, float t) {
	float falls = t * t * (3.0 - 2.0 * t);
	float angle = -WINDING * pow(t, 1.6);
	float c = cos(angle);
	float s = sin(angle);
	vec3 turned = vec3(offset.x * c + offset.z * s, offset.y * (1.0 - falls), offset.z * c - offset.x * s);
	float far = length(offset);
	return center + turned * mix(1.0, min(end_radius / max(far, 0.01), 1.0), falls);
}

void vertex() {
	vec3 offset = MODEL_MATRIX[3].xyz - center;
	along = UV.y;
	power = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.g;
	vec3 at = (VIEW_MATRIX * vec4(place(offset, along), 1.0)).xyz;
	vec3 next = (VIEW_MATRIX * vec4(place(offset, along + 0.02), 1.0)).xyz;
	vec3 side = normalize(cross(next - at, at) + vec3(0.00001));
	float width = mix(0.15, 0.022, pow(along, 0.6)) + 0.0012 * -at.z;
	VERTEX = at + side * (UV.x - 0.5) * 2.0 * width;
	// Neither right in front of the camera nor over the crosshair.
	power *= smoothstep(1.0, 3.0, -at.z);
	vec4 seen = PROJECTION_MATRIX * vec4(at, 1.0);
	power *= smoothstep(0.08, 0.3, length(seen.xy / seen.w * vec2(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0], 1.0)));
}

void fragment() {
	// With several samples by pixel it can be a little beyond its edge, and a power of that is not a number.
	float off = min(abs(UV.x - 0.5) * 2.0, 1.0);
	// Strands that run towards the hole, faster than the eye follows one but never as a blink.
	float strands = textureLod(noise, vec2(UV.x * 0.35 + seed, along * 0.5 - flow + seed * 7.0), 0.0).r;
	float body = pow(1.0 - off, 1.5) * smoothstep(0.3, 0.75, strands + along * 0.25);
	float heart = smoothstep(0.35, 0.0, off) * smoothstep(0.15, 0.7, along);
	float ends = smoothstep(0.0, 0.12, along) * smoothstep(1.0, 0.96, along);
	ALBEDO = (mix(far_color, near_color, along * along) * body * 1.5 + near_color * heart * 0.9) * ends * power;
	ALPHA = cover(ALBEDO, 0.8);
}
