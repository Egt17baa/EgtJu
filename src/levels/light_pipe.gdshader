shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
/// A pipe of glass that takes light from the core of the reactor to its walls: gold when it goes out, and blue when it arrives.
/// UV.x is how far from the core, in metres. See ReactorWorks.

uniform vec3 glass : source_color = vec3(0.03, 0.10, 0.22);
uniform vec3 gold : source_color = vec3(1.0, 0.66, 0.22);
uniform vec3 blue : source_color = vec3(0.20, 0.82, 1.0);
/// How far the light has gone, in metres.
uniform float run = 0.0;
/// From 0, calm, to 1, in a fight.
uniform float effort = 0.0;
uniform float lamps = 1.0;

/// From a light to the next one, and how long its tail is.
const float EVERY = 10.0;
const float TAIL = 4.5;

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	// Its front is sharp, and its tail is behind it.
	float behind = mod(run - UV.x, EVERY);
	float pulse = smoothstep(0.0, 0.5, behind) * exp(-behind / TAIL * 2.0);
	vec3 light = mix(gold, blue, smoothstep(8.0, 24.0, UV.x));
	// Collars of metal that hold it.
	float pixel = fwidth(UV.x);
	float collar = smoothstep(0.16 + pixel, 0.16, abs(mod(UV.x, 2.5) - 1.25)) * clamp(1.0 - pixel * 2.0, 0.0, 1.0);
	vec3 color = glass * (0.5 + 0.9 * facing) + light * (0.10 + (1.5 + 0.5 * effort) * pulse) * (0.45 + 0.55 * facing) * lamps;
	color += vec3(0.5, 0.6, 0.7) * smoothstep(0.93, 1.0, facing) * 0.18;
	ALBEDO = mix(color, vec3(0.13, 0.17, 0.24) * (0.5 + 0.7 * facing), collar);
}
