shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A flat ring that grows, on a square: on the floor or across the path of a shot.

#include "res://src/vfx/cover.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// From 0 to 1.
instance uniform float progress = 0.0;
instance uniform float power = 1.0;
instance uniform vec3 color : source_color = vec3(0.4, 0.7, 1.0);

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float front = 1.0 - pow(1.0 - progress, 3.0);
	// Most of the square is outside of the ring, and much of it on the screen.
	if (r > min(front + 0.02, 1.0)) {
		discard;
	}
	float turn = atan(at.y, at.x) / TAU;
	float breaks = textureLod(noise, vec2(turn * 3.0, progress * 0.4), 0.0).r;
	float behind = front - r;
	float line = smoothstep(-0.02, 0.0, behind) * exp(-max(behind, 0.0) * 26.0);
	float wake = smoothstep(0.0, 0.02, behind) * exp(-max(behind, 0.0) * 5.0) * breaks * 0.35;
	ALBEDO = mix(color, vec3(1.0), line * 0.25) * (line * 1.6 + wake) * (1.0 - progress) * power;
	ALPHA = cover(ALBEDO, 1.0);
}
