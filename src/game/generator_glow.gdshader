shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// What a generator breathes: the whirl in its mouth, where UV.y is 0 at the lip and 1 at the bottom, and, with 1 in the red
// of its color, the shaft of light that comes out of it while it runs, where UV.y goes from the lip to its end. UV.x goes
// around. See Generator.
#include "res://src/vfx/cover.gdshaderinc"

uniform vec3 feed_color : source_color = vec3(1.0, 0.6, 0.1);
uniform vec3 run_color : source_color = vec3(0.1, 0.74, 1.0);
/// From close by the shaft would only be in the way.
const vec2 CLOSE = vec2(3.5, 8.0);

instance uniform float charge = 0.0;
instance uniform float running = 0.0;
instance uniform float turn = 0.0;
instance uniform float gulp = 0.0;

varying float near;

void vertex() {
	near = smoothstep(CLOSE.x, CLOSE.y, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz));
}

void fragment() {
	vec3 color = mix(feed_color, run_color, running);
	float strength;
	if (COLOR.r > 0.5) {
		float facing = abs(dot(normalize(NORMAL), VIEW));
		float rays = 0.75 + 0.25 * sin(UV.x * TAU * 6.0 + turn);
		strength = running * near * 0.85 * rays * smoothstep(0.1, 0.8, facing) * pow(max(1.0 - UV.y, 0.0), 1.3);
	} else {
		// Three arms, that wind inwards as they turn.
		float arm = fract(UV.x * 3.0 - turn * 3.0 / TAU + UV.y * 1.3);
		float gas = smoothstep(0.35, 1.0, arm) * smoothstep(1.0, 0.94, arm);
		float thread = pow(abs(sin((UV.x * 5.0 - turn * 5.0 / TAU + UV.y * 2.6) * PI)), 9.0);
		float power = max(running, smoothstep(0.0, 0.1, charge) * (0.18 + 0.32 * charge)) + 0.6 * gulp;
		strength = power * (gas * 0.75 + thread * 0.3 + UV.y * UV.y * 0.6) * smoothstep(0.0, 0.14, UV.y);
		color = mix(color, vec3(0.8, 0.95, 1.0), running * UV.y * 0.5);
	}
	ALBEDO = color * strength;
	ALPHA = cover(ALBEDO, 0.45);
}
