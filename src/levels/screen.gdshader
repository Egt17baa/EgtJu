shader_type spatial;
render_mode unshaded, shadows_disabled;
/// The large displays on the walls: what the station keeps an eye on. Each one is a box of side 1, as large as its item
/// says, and what it shows depends on INSTANCE_CUSTOM.x. Everything in them is slow and large: they are seen from afar,
/// and must not call more than an enemy does. See PlaceLife.

uniform vec3 line : source_color = vec3(0.10, 0.72, 1.0);
uniform vec3 bright : source_color = vec3(0.5, 0.86, 1.0);
uniform vec3 back : source_color = vec3(0.015, 0.075, 0.15);
/// Set by Look, with all the lamps of the level.
uniform float lamps = 1.0;
/// From 0 to 1, the energy of the station.
uniform float powered = 0.0;

varying vec3 at;
varying flat float seed;
varying flat float wide;

void vertex() {
	at = VERTEX;
	seed = INSTANCE_CUSTOM.x;
	wide = length(MODEL_MATRIX[0].xyz) / max(length(MODEL_MATRIX[1].xyz), 0.01);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

/// 1 inside of a box of that half size, with an edge of a pixel.
float box(vec2 p, vec2 half_size, float pixel) {
	vec2 out_of = abs(p) - half_size;
	return 1.0 - smoothstep(-pixel, pixel, max(out_of.x, out_of.y));
}

/// Columns that go up and down, each one at its own pace.
float columns(vec2 p, float count, float pixel) {
	float which = floor(p.x * count);
	float high = 0.25 + 0.6 * (0.5 + 0.5 * sin(TIME * (0.25 + 0.5 * hash(vec2(which, seed))) + which * 1.7));
	float inside = 1.0 - smoothstep(0.32, 0.32 + pixel * count, abs(fract(p.x * count) - 0.5));
	return inside * (1.0 - smoothstep(high - pixel, high + pixel, p.y));
}

/// Rows of something written, that go up one by one.
float rows(vec2 p, float count, float pixel) {
	float y = p.y * count - floor(TIME * 0.4 + seed * 9.0);
	float row = floor(y);
	float word = floor(p.x * 9.0);
	float there = step(0.35, hash(vec2(word, row + seed * 31.0))) * step(p.x, 0.45 + 0.55 * hash(vec2(row, seed)));
	return there * (1.0 - smoothstep(0.22, 0.22 + pixel * count, abs(fract(y) - 0.5)));
}

/// A wave that goes by.
float wave(vec2 p, float pixel) {
	float t = p.x * 7.0 - TIME * 0.8 + seed * 20.0;
	float high = 0.5 + 0.22 * sin(t) + 0.16 * sin(t * 2.3 + 1.0);
	return 1.0 - smoothstep(0.012, 0.012 + pixel * 2.0, abs(p.y - high) * 0.5);
}

/// A dial: a ring with an arc that turns, and its needle of light.
float dial(vec2 p, float pixel) {
	float r = length(p);
	float turn = fract(atan(p.y, p.x) / TAU + TIME * 0.05 + seed);
	float ring = 1.0 - smoothstep(0.012, 0.012 + pixel, abs(r - 0.36));
	float arc = (1.0 - smoothstep(0.035, 0.035 + pixel, abs(r - 0.28))) * turn * step(0.25, turn);
	return ring * 0.6 + arc + (1.0 - smoothstep(0.08, 0.08 + pixel, r)) * 0.8;
}

void fragment() {
	// From the left and from below, in heights of the screen.
	vec2 p = vec2((at.x + 0.5) * wide, at.y + 0.5);
	float pixel = max(fwidth(p.y), 0.002);
	vec3 color = vec3(0.012, 0.016, 0.024);
	if (at.z > 0.49) {
		float inside = box(p - vec2(wide, 1.0) * 0.5, vec2(wide * 0.5 - 0.045, 0.455), pixel);
		vec2 q = p - vec2(0.10);
		float lit = 0.0;
		float white = 0.0;
		// A band above, with its title.
		white += box(q - vec2(0.17, 0.77), vec2(0.17, 0.028), pixel);
		lit += box(q - vec2(wide * 0.5 - 0.1, 0.70), vec2(wide * 0.5 - 0.1, 0.004), pixel) * 0.7;
		// Two halves: one of them is larger.
		float left = 0.62;
		if (q.x < left && q.y < 0.68) {
			if (seed < 0.5) {
				lit += dial(q - vec2(0.31, 0.33), pixel);
			} else {
				lit += columns(clamp(q / vec2(left - 0.04, 0.62), 0.0, 1.0), 6.0, pixel) * 0.75;
			}
		} else if (q.y < 0.68 && q.x < wide - 0.2) {
			vec2 r = (q - vec2(left + 0.06, 0.0)) / vec2(wide - 0.26 - left, 0.64);
			if (r.x > 0.0) {
				if (fract(seed * 2.0) < 0.5) {
					white += wave(r, pixel) * 0.9;
					vec2 mesh = abs(fract(r * vec2(6.0, 4.0)) - 0.5);
					lit += smoothstep(0.5 - pixel * 6.0, 0.5, max(mesh.x, mesh.y)) * 0.16;
				} else {
					lit += rows(r, 7.0, pixel) * 0.8;
				}
			}
		}
		vec3 shown = back * (1.0 + 0.6 * p.y) + line * lit * 0.75 + bright * white * 0.7;
		color = mix(color, shown * lamps * mix(1.0, 1.35, powered), inside);
	}
	ALBEDO = color;
}
