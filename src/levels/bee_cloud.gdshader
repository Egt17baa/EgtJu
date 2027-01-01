shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
/// A bee of a swarm. Everything that it does is worked out here from what src/levels/bee_cloud.gd tells of the whole swarm.
/// INSTANCE_CUSTOM: three numbers of its own, from 0 to 1, and its group. COLOR.a: 1 on the wings.

const int TRAIL = 8;
const int GROUPS = 12;
/// Seconds between two updates of where it was, to know where it goes.
const float BEFORE = 0.04;

/// Where the swarm has been, from now backwards: each bee is late by its own time.
uniform vec3 trail[TRAIL];
/// Where each group waits, and how far it has gone, from 0 to 1, to fly with the swarm.
uniform vec4 groups[GROUPS];
/// How wide the swarm is, in metres.
uniform float spread = 0.5;
/// From 0 to 1: how many have come to rest on seat.
uniform float settled = 0.0;
uniform vec3 seat = vec3(0.0);
uniform vec3 seat_size = vec3(0.22, 0.17, 0.22);
/// From 0 to 1: how many have gone in at door.
uniform float inside = 0.0;
uniform vec3 door = vec3(0.0);
uniform float size = 1.0;

vec3 around(vec4 own, float time) {
	float t = time * (0.75 + 0.6 * own.x) + own.x * 91.0;
	vec3 way = vec3(sin(t * 2.3 + own.y * TAU), sin(t * 3.1 + own.z * TAU) * 0.7, cos(t * 1.9 + own.x * TAU));
	return way * (0.3 + 0.7 * own.z) + vec3(sin(t * 7.0), cos(t * 8.3), sin(t * 6.1 + 2.0)) * 0.07;
}

vec3 place(vec4 own, float time) {
	vec4 group = groups[int(own.w + 0.5)];
	vec3 loose = around(own, time);
	float late = own.x * float(TRAIL - 1) * 0.999;
	int i = int(late);
	vec3 at = mix(trail[i], trail[i + 1], fract(late)) + loose * spread;
	float gone = smoothstep(0.0, 1.0, clamp(group.w * 1.5 - own.y * 0.5, 0.0, 1.0));
	at = mix(group.xyz + loose * vec3(1.1, 0.35, 0.6), at, gone);
	// At rest: over a round heap, where they still walk a little.
	float turn = own.y * TAU + sin(time * 0.5 + own.x * 40.0) * 0.25;
	float up = own.z * 1.7 - 0.7;
	vec3 heap = seat + vec3(cos(turn) * sqrt(max(1.0 - up * up, 0.0)), up, sin(turn) * sqrt(max(1.0 - up * up, 0.0))) * seat_size;
	at = mix(at, heap, gone * smoothstep(0.0, 1.0, clamp(settled * 1.8 - own.x * 0.8, 0.0, 1.0)));
	return mix(at, door, gone * smoothstep(0.0, 1.0, clamp(inside * 1.7 - own.y * 0.7, 0.0, 1.0)));
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 at = place(own, TIME);
	vec3 way = at - place(own, TIME - BEFORE);
	way.y *= 0.4;
	vec3 ahead = length(way) > 0.002 ? normalize(way) : normalize(vec3(cos(own.y * TAU), 0.0, sin(own.y * TAU)) + 0.001);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	vec3 up = cross(ahead, side);
	vec3 local = VERTEX;
	// The wings are only a flicker.
	local.y += COLOR.a * abs(local.x) * sin(TIME * 90.0 + own.x * 60.0) * 0.9;
	float gone = groups[int(own.w + 0.5)].w;
	float in_door = gone * smoothstep(0.75, 1.0, clamp(inside * 1.7 - own.y * 0.7, 0.0, 1.0));
	// The node of the swarm is at the origin, so this is the place in the world.
	VERTEX = at + (side * local.x + up * local.y + ahead * local.z) * size * (1.0 - in_door);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
