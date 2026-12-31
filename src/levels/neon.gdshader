shader_type spatial;
render_mode unshaded, shadows_disabled;
/// The lines of light of a room: a tube set into a dark channel. They come from ribbon(), in tools/assetlib/pieces.py:
/// UV.x goes across the channel and UV.y along it, in metres. Look gives them to any level that has the material.
/// Look makes SPILL of it too: what they light around them, wider and fainter, over what is there.
//VARIANT

uniform vec3 cold : source_color = vec3(0.04, 0.72, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.66, 0.2);
uniform vec3 channel : source_color = vec3(0.03, 0.04, 0.06);
uniform float brightness = 2.1;
/// Set by Look, for all the lamps of the level.
uniform float lamp_energy = 0.6;
uniform float fire_lost = 0.0;
/// From 0 to 1, the energy of the station: it goes by along the lines, which are never less than they were.
uniform float powered = 0.0;
/// On the floor, where the lines go to: near it they are warm, up to the first distance, and cold from the second one
/// on. Without distances there is no such place.
uniform vec2 source = vec2(0.0);
uniform vec2 warm_reach = vec2(0.0);

/// Of the whole channel, half of its tube.
const float TUBE = 0.2;
/// Metres of a flow, and how many go by each second: far under 3.
const float FLOW = 14.0;
const float FLOW_RATE = 0.32;
/// The same, of the energy of the station.
const float PULSE = 11.0;
const float PULSE_RATE = 0.45;
#ifdef SPILL
/// How much wider than the channel its light is on what is around.
const float SPILL_WIDTH = 9.0;
#endif

varying vec3 place;

void vertex() {
#ifdef SPILL
	VERTEX += TANGENT * (UV.x - 0.5) * SPILL_WIDTH * 0.25 + NORMAL * 0.01;
#endif
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color = cold;
	float power = lamp_energy / 0.6 * brightness;
	if (warm_reach.y > 0.0 && place.y < 1.0) {
		float away = distance(place.xz, source);
		color = mix(cold, warm, (1.0 - smoothstep(warm_reach.x, warm_reach.y, away)) * (1.0 - fire_lost));
		float flow = fract(away / FLOW + TIME * FLOW_RATE);
		power *= 0.72 + 0.5 * flow * flow * smoothstep(1.0, 0.9, flow);
	}
	float pulse = 0.0;
	if (powered > 0.0) {
		// Bright at its head, with a long tail.
		pulse = fract(UV.y / PULSE - TIME * PULSE_RATE);
		pulse = powered * pulse * pulse * pulse * smoothstep(1.0, 0.95, pulse);
		power *= 1.0 + 0.15 * powered + 1.1 * pulse;
		// As bright as this, the green of a cyan would be as strong as its blue.
		color = pow(color, vec3(1.0 + 0.4 * powered));
	}
	float off = abs(UV.x - 0.5) * 2.0;
#ifdef SPILL
	float near = 1.0 - off;
	// Less on the floor, where it is played.
	ALBEDO = color * near * near * mix(0.075, 0.17, smoothstep(0.1, 1.2, place.y)) * power;
#else
	float wide = max(fwidth(off), 0.12);
	float tube = 1.0 - smoothstep(TUBE + 0.12 * powered, TUBE + 0.12 * powered + wide, off);
	float heart = 1.0 - smoothstep(0.0, TUBE, off);
	// The sides of the channel take some of its color.
	ALBEDO = channel + color * power * (tube + (1.0 - off) * 0.16) + vec3(0.35 + 0.5 * pulse) * heart * power;
#endif
}
