shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The curtain of light of a StationWave: threads that stand on the ring and are lost upwards.

#include "res://src/vfx/cover.gdshaderinc"

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// From 0 to 1.
instance uniform float progress = 0.0;
instance uniform float power = 1.0;
instance uniform vec3 color : source_color = vec3(0.3, 0.8, 1.0);

// As it goes by the camera, it must not cover the view.
const vec2 CLOSE = vec2(1.5, 6.0);

varying float near;

void vertex() {
	near = smoothstep(CLOSE.x, CLOSE.y, distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, CAMERA_POSITION_WORLD.xz));
}

void fragment() {
	float threads = textureLod(noise, vec2(UV.x * 9.0, UV.y * 0.12 - progress * 0.5), 0.0).r;
	// Never under 0: at its edge UV.y goes over 1 when there is MSAA, and pow() would give what is no number.
	float up = max(1.0 - UV.y, 0.0);
	float veil = up * up * (0.12 + 0.55 * threads * threads);
	float foot = pow(up, 14.0) * 0.9;
	ALBEDO = mix(color, vec3(1.0), foot * 0.35) * (veil + foot) * near * power * (1.0 - progress);
	ALPHA = cover(ALBEDO, 0.8);
}
