shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// What falls upwards in the gravity yard: the drops of its fountains, the petals of its trees and, while its tide lasts,
/// lines of light from all the floor. See yard_life.gd.
/// INSTANCE_CUSTOM: when it starts, its own luck, what it is (0 a petal, 0.5 a line, 1 water), and how fast.

/// Seconds, faster in the tide.
uniform float clock = 0.0;
/// How much of the tide there is, from 0 to 1.
uniform float tide = 0.0;
uniform float roof = 15.5;
uniform vec3 water : source_color = vec3(0.72, 0.95, 1.0);
uniform vec3 petal : source_color = vec3(1.0, 0.66, 0.80);
uniform vec3 line : source_color = vec3(0.62, 0.80, 1.0);

varying flat vec3 color;
varying flat float seen;
// How much of its length is a wake.
varying flat float wake;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float start = INSTANCE_CUSTOM.x;
	float luck = INSTANCE_CUSTOM.y;
	float turn = luck * TAU;
	vec3 place = home;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec2 corner = VERTEX.xy;
	vec2 size;
	float t;
	float bright = 1.0;
	wake = 0.0;
	if (INSTANCE_CUSTOM.z > 0.75) {
		// It opens as it goes up.
		t = fract(start + clock * mix(0.16, 0.22, INSTANCE_CUSTOM.w));
		place += vec3(sin(turn) * t * t * 1.3, t * 12.0 * (0.35 + 0.65 * t), cos(turn) * t * t * 1.3);
		size = vec2(0.07, 0.34 + 0.3 * t) * (0.7 + 0.6 * luck);
		color = water * 1.15;
		bright = 0.7;
	} else if (INSTANCE_CUSTOM.z > 0.25) {
		t = fract(start + clock * mix(0.16, 0.26, INSTANCE_CUSTOM.w));
		place.y += t * 9.0;
		wake = 1.0;
		size = vec2(0.075, 1.6) * step(0.01, tide);
		color = line * 1.2;
		bright = 0.75 * tide;
	} else {
		t = fract(start + clock * mix(0.035, 0.06, INSTANCE_CUSTOM.w));
		float sway = 0.4 * sin(t * 9.0 + turn) + t * 1.2;
		place += vec3(sin(turn) * sway, t * (roof - home.y), cos(turn) * sway);
		float spin = clock * (1.0 + luck * 2.0) + turn;
		corner = vec2(VERTEX.x * cos(spin) - VERTEX.y * sin(spin), (VERTEX.x * sin(spin) + VERTEX.y * cos(spin)) * (0.4 + 0.6 * abs(sin(spin * 0.7))));
		up = INV_VIEW_MATRIX[1].xyz;
		size = vec2(0.17, 0.13);
		color = petal * (0.9 + 0.2 * luck);
		bright = 0.95;
	}
	place += right * corner.x * size.x + up * corner.y * size.y;
	seen = bright * smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.8, 1.0, t)) * smoothstep(1.2, 3.0, distance(place, CAMERA_POSITION_WORLD));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	ALBEDO = color;
	ALPHA = (1.0 - smoothstep(0.6, 1.0, length(UV * 2.0 - 1.0))) * seen * mix(1.0, pow(1.0 - UV.y, 1.5), wake);
}
