shader_type spatial;
render_mode unshaded, shadows_disabled;
/// The coolant of the reactor inside of its tanks of glass: all of it is painted on the glass, so that it costs as a wall. Bubbles
/// go up through it, more in a fight, and its surface moves with the blows. See ReactorWorks.

uniform vec3 deep : source_color = vec3(0.01, 0.16, 0.36);
uniform vec3 clear : source_color = vec3(0.10, 0.62, 0.86);
uniform vec3 foam : source_color = vec3(0.62, 0.94, 1.0);
uniform vec3 glass : source_color = vec3(0.05, 0.10, 0.16);
/// How high the glass is, in metres, and where the coolant gets in it, from 0 to 1.
uniform float high = 7.8;
uniform float level = 0.86;
/// How long it has been running: faster in a fight, which goes from 0 to 1 in effort.
uniform float run = 0.0;
uniform float effort = 0.0;
/// How much its surface moves, in metres, and where that is.
uniform vec2 slosh = vec2(0.0);
/// The beat of who is badly hurt, from 0 to 1.
uniform float beat = 0.0;
/// The lamps of the room, and the energy of the station.
uniform float lamps = 1.0;
uniform float powered = 0.0;

varying vec3 at;
varying float own;

void vertex() {
	at = VERTEX;
	own = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.071);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

/// Bubbles of a size, that go up in columns. p: in metres, along the glass and up it.
float bubbles(vec2 p, float size, float pace, float part) {
	float column = floor(p.x / size);
	float fate = hash(vec2(column, size * 7.0 + own));
	vec2 cell = vec2(p.x / size - column, p.y / size / 1.6 - run * pace * (0.7 + 0.6 * fate) - fate * 9.0);
	float row = floor(cell.y);
	float chance = hash(vec2(column + own * 31.0, row));
	vec2 middle = vec2(0.5 + 0.22 * sin(run * 2.0 + chance * 40.0), 0.5);
	vec2 away = (vec2(cell.x, cell.y - row) - middle) * vec2(1.0, 1.6);
	float radius = 0.10 + 0.20 * fract(chance * 17.0);
	float far = length(away);
	float pixel = fwidth(p.x) / size;
	float rim = smoothstep(radius + pixel, radius - pixel, far) * (0.35 + 0.65 * smoothstep(radius * 0.4, radius, far));
	return rim * step(chance, part) * clamp(1.0 - pixel * 3.0, 0.0, 1.0);
}

void fragment() {
	float angle = atan(at.x, at.z);
	float y = at.y / high + 0.5;
	// Seen through a column, its sides are thicker.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float top = level + (slosh.x * sin(angle + slosh.y) + 0.03 * sin(angle * 3.0 + run * 2.3)) / high;
	float pixel = fwidth(y);
	float inside = 1.0 - smoothstep(-pixel, pixel, y - top);
	vec2 wall = vec2(angle * 1.9, at.y);
	float light = 0.30 + 0.5 * y * y + 0.35 * facing;
	// Slow bands of light, as at the bottom of a pool.
	light += 0.10 * sin(wall.x * 2.1 + sin(wall.y * 0.9 - run * 0.8) * 1.6 + run * 0.5) * (0.5 + 0.5 * y);
	vec3 color = mix(deep, clear, clamp(light, 0.0, 1.0));
	float some = mix(0.16, 0.55, effort);
	color = mix(color, foam, clamp(bubbles(wall, 0.42, 0.55, some) + 0.7 * bubbles(wall + 3.7, 0.22, 0.8, some), 0.0, 1.0) * 0.75);
	// Foam on its surface.
	color = mix(color, foam, smoothstep(0.035, 0.0, abs(y - top + 0.012)) * (0.6 + 0.4 * effort));
	color *= 1.0 + 0.25 * effort + 0.55 * beat + 0.2 * powered;
	color = mix(glass * (0.6 + facing), color, inside);
	// What shines on the glass: two long lamps.
	float shine = smoothstep(0.06, 0.0, abs(NORMAL.x + 0.45)) + 0.5 * smoothstep(0.03, 0.0, abs(NORMAL.x - 0.62));
	ALBEDO = (color * 0.95 + shine * 0.14) * lamps;
}
