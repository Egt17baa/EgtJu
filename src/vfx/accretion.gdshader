shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The pull seen on the floor: arms that spiral towards the player, out to where
// the vortex reaches. The mesh is a square of 2 x 2.

#include "res://src/vfx/cover.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float strength = 0.0;
uniform float spin = 0.0;
uniform float heat = 0.0;
uniform vec3 near_color : source_color = vec3(0.85, 0.35, 1.0);
uniform vec3 far_color : source_color = vec3(0.36, 0.1, 1.0);

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	if (r > 1.0 || r < 0.04) {
		discard;
	}
	float turn = atan(at.y, at.x) / TAU;
	float wound = log(r) * 0.62;
	float arms = textureLod(noise, vec2(turn * 2.0 - wound + spin * 0.10, wound * 0.5 + spin * 0.22), 1.0).r;
	float threads = textureLod(noise, vec2(turn * 5.0 - wound * 2.4 + spin * 0.2, wound + spin * 0.4), 0.0).r;
	float gas = pow(smoothstep(0.42, 0.95, arms * 0.6 + threads * 0.52), 1.6);
	// Fine lines in it, as of iron filings.
	float lines = textureLod(noise, vec2(turn * 4.0 - wound * 4.2 + spin * 0.16, wound * 0.6 + spin * 0.3), 0.0).r;
	gas = gas * 0.55 + pow(1.0 - abs(lines * 2.0 - 1.0), 7.0) * smoothstep(0.3, 0.7, arms) * 0.8;
	float body = smoothstep(1.0, 0.55, r) * smoothstep(0.08, 0.3, r);
	// A thin line marks the reach.
	float reach = smoothstep(0.015, 0.0, abs(r - 0.985)) * 0.6 * (0.5 + arms);
	vec3 color = mix(near_color, far_color, smoothstep(0.15, 0.6, r));
	color = mix(color, vec3(1.0, 0.35, 0.8), heat * 0.6);
	ALBEDO = color * (gas * body * 1.3 + reach) * strength;
	ALPHA = cover(ALBEDO, 0.7);
}
