shader_type spatial;
render_mode unshaded, shadows_disabled;
/// The displays of the dock: the pulse of the robot, that goes by from right to left, over a sheet of little squares, and under it how
/// it breathes. No words nor figures. See DockWorks.

uniform vec3 back : source_color = vec3(0.02, 0.17, 0.20);
uniform vec3 mint : source_color = vec3(0.35, 1.0, 0.86);
uniform vec3 amber : source_color = vec3(1.0, 0.62, 0.20);
/// How many beats there have been.
uniform float beats = 0.0;
/// How badly they are hurt, and whether they have woken up, from 0 to 1.
uniform float strain = 0.0;
uniform float awake = 1.0;
/// The lamps of the room.
uniform float lamps = 1.0;

varying flat vec3 own;

void vertex() {
	own = INSTANCE_CUSTOM.xyz;
}

float bump(float x, float at, float wide) {
	float d = (x - at) / wide;
	return exp(-d * d);
}

/// The height of the pulse in a moment, in beats.
float beat(float when) {
	float x = fract(when);
	return 0.16 * bump(x, 0.22, 0.045) - 0.18 * bump(x, 0.335, 0.016) + bump(x, 0.38, 0.020) - 0.32 * bump(x, 0.425, 0.018) + 0.26 * bump(x, 0.64, 0.06);
}

/// Of a line that goes through that height, how much of it is here. y and thick: in metres.
float trace(float y, float height, float slope, float thick) {
	float far = abs(y - height) / sqrt(1.0 + slope * slope);
	float pixel = fwidth(y);
	return smoothstep(thick + pixel, thick - pixel * 0.5, far);
}

void fragment() {
	vec2 at = vec2(UV.x - 0.5, 0.5 - UV.y) * own.xy;
	float pixel = fwidth(at.x);
	vec3 line = mix(mint, amber, smoothstep(0.35, 0.8, strain));
	vec3 color = back * (1.1 - 0.5 * length(at / own.xy));
	vec2 cell = abs(fract(at / 0.12) - 0.5) * 0.12;
	color += back * 0.7 * smoothstep(0.055, 0.06, max(cell.x, cell.y)) * clamp(1.0 - pixel * 40.0, 0.0, 1.0);
	// Three beats fit in it.
	float span = 3.0 / own.x;
	float when = beats + (at.x - own.x * 0.5) * span + own.z * 0.37;
	float high = 0.62 * own.y * mix(0.35, 1.0, awake);
	float step_of = 0.004;
	float here = beat(when) * high * 0.72 - 0.06;
	float slope = (beat(when + step_of) - beat(when - step_of)) * high * 0.72 / (2.0 * step_of) * span;
	// What has just been drawn shines more.
	float fresh = mix(0.45, 1.0, smoothstep(-0.5, 0.5, at.x / own.x));
	color = mix(color, line * (0.9 + 0.4 * fresh), trace(at.y, here, slope, 0.016) * fresh);
	color += line * 0.16 * exp(-abs(at.y - here) / sqrt(1.0 + slope * slope) * 18.0) * fresh;
	float breath = 0.045 * sin(when * 1.7) - 0.34 * own.y;
	color = mix(color, mix(mint, vec3(1.0), 0.3) * 0.55, trace(at.y, breath, 0.0, 0.010));
	ALBEDO = color * lamps;
}
