shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled, skip_vertex_transform;
//VARIANT
// A zone of gravity: a few thin rays and the two edges of its column and, with PAD, the rings of its floor. Only what is
// seen has triangles: there is no fill, which would wash the picture and cost all its pixels. What goes up is violet and
// white; what presses, deep blue and amber; what only hangs is violet, and amber where it would fall. Before it changes, the
// ring of its floor fills up. See GravityView, which makes the ribbons and says how much each column is in the way.

uniform float time = 0.0;
const vec3 COLORS[4] = { vec3(0.34, 0.21, 1.0), vec3(0.30, 0.55, 1.0), vec3(0.01, 0.06, 0.8), vec3(0.34, 0.21, 1.0) };
const vec3 EDGES[4] = { vec3(0.79, 0.71, 1.0), vec3(0.69, 0.8, 1.0), vec3(1.0, 0.263, 0.007), vec3(0.79, 0.71, 1.0) };
// Nothing of it is this near the camera, in metres; and it is whole from there on.
const vec2 NEAR = vec2(2.5, 6.0);
// The least that a ray can measure for each metre that it is away, to be there on a small screen.
const float THIN = 0.0015;

varying flat vec3 tint;
varying float alpha;

float hash(float n) {
	return fract(sin(n * 78.233 + 4.1) * 43758.5453);
}

#ifdef PAD
// VERTEX.x: around, from 0 to 1. UV.x: 0 inside and 1 outside. UV.y: which ring.
varying float around;
varying flat float told;

void vertex() {
	int look = int(INSTANCE_CUSTOM.x + 0.5);
	float strength = INSTANCE_CUSTOM.y;
	vec3 edge = look == 3 ? EDGES[2] : EDGES[look];
	around = VERTEX.x;
	told = -1.0;
	vec2 rim;
	if (UV.y < 0.5) {
		// Its edge.
		rim = vec2(0.93, 1.0);
		tint = edge;
		alpha = mix(0.4, 0.95, strength);
	} else if (UV.y < 1.5) {
		// What is left until it changes goes round it.
		rim = vec2(0.80, 0.88);
		tint = edge;
		alpha = INSTANCE_CUSTOM.z > 0.0 ? 0.95 : 0.0;
		told = INSTANCE_CUSTOM.z;
	} else {
		// A ring that goes in, or out, as what is on it does.
		float way = look == 2 ? time : -time;
		float at = fract(way * 0.45 * (look == 1 ? 0.4 : 1.0) + (UV.y - 2.0) * 0.5);
		rim = vec2(at * 0.76) + vec2(0.0, 0.055);
		tint = mix(COLORS[look], edge, look == 3 ? 1.0 : 0.55);
		alpha = strength * 0.6 * sin(at * PI);
	}
	float r = alpha > 0.0 ? mix(rim.x, rim.y, UV.x) : 0.0;
	VERTEX = (MODELVIEW_MATRIX * vec4(cos(around * TAU) * r, 0.0, sin(around * TAU) * r, 1.0)).xyz;
}

void fragment() {
	if (told >= 0.0 && around > told) {
		discard;
	}
	ALBEDO = tint;
	ALPHA = alpha;
}
#else
// VERTEX.x: across a ribbon, from -1 to 1. VERTEX.y: along it, from 0 to 1. UV.x: which one of its kind. UV.y: 0 a ray, 1 an
// edge. COLOR.x: how much it is in the way of the camera; COLOR.y: what is left of it when others are in line with it.
varying vec2 at;
varying flat float is_edge;

void vertex() {
	int look = int(INSTANCE_CUSTOM.x + 0.5);
	float warning = INSTANCE_CUSTOM.z;
	// Before it lets go, it goes pale and comes back, slowly; before it starts, a hint of it.
	float power = INSTANCE_CUSTOM.w > 0.5 ? INSTANCE_CUSTOM.y * (1.0 - 0.55 * warning * (0.5 + 0.5 * sin(time * 9.0))) : 0.35 * warning;
	float radius = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 to_eye = CAMERA_POSITION_WORLD.xz - foot.xz;
	float away = max(length(to_eye), 0.001);
	vec2 eye = to_eye / away;
	at = VERTEX.xy;
	is_edge = UV.y;
	float clear = COLOR.x;
	vec3 place;
	if (UV.y > 0.5) {
		// Where the column ends for the eye, on each side; the ribbon goes in from there.
		float side = UV.x < 0.5 ? -1.0 : 1.0;
		float cosine = clamp(radius / away, 0.0, 1.0);
		vec2 right = vec2(-eye.y, eye.x) * side;
		vec2 end = (eye * cosine + right * sqrt(1.0 - cosine * cosine)) * radius;
		end -= right * (at.x * 0.5 + 0.5) * radius * 0.2;
		place = foot + vec3(end.x, at.y * height, end.y);
		tint = look == 2 ? EDGES[2] : mix(COLORS[look], EDGES[look], 0.35);
		// Those of others in line are inside of it, or out of it: they add up to little.
		alpha = power * mix(0.85, 0.6, clear) * mix(0.55, 1.0, COLOR.y) * smoothstep(radius, radius * 1.5, away);
	} else {
		float its = hash(UV.x * 31.0);
		float other = hash(UV.x * 57.0 + 2.0);
		float turn = TAU * (UV.x + its * 0.04) + (look == 1 ? time * 0.15 : 0.0);
		vec2 out_way = vec2(cos(turn), sin(turn));
		float way = look == 2 ? -1.6 : look == 1 ? 0.2 : 1.0;
		float along = fract(its * 7.0 + way * time * mix(0.16, 0.36, other));
		float high = clamp(along * height * 1.1 + (at.y - 0.5) * mix(0.9, 2.4, its), 0.0, height);
		place = foot + vec3(out_way.x * radius * 0.94, high, out_way.y * radius * 0.94);
		vec3 sight = CAMERA_POSITION_WORLD - place;
		float far = length(sight);
		vec3 across = normalize(vec3(sight.z, 0.0, -sight.x) + vec3(0.00001));
		place += across * at.x * max(mix(0.018, 0.04, other), THIN * far);
		tint = mix(EDGES[look], vec3(1.0), look == 2 ? 0.0 : 0.25);
		// Only on its far side: never in front of who is in it. In the way of the camera, only those near its edges.
		float back = smoothstep(0.35, -0.1, dot(out_way, eye));
		float stays = mix(1.0, smoothstep(0.6, 0.85, abs(dot(out_way, vec2(-eye.y, eye.x)))), clear);
		alpha = power * 0.85 * back * stays * COLOR.y * sin(clamp(along, 0.0, 1.0) * PI);
	}
	if (alpha < 0.01) {
		// Not a pixel of it.
		place = foot;
	}
	alpha *= smoothstep(NEAR.x, NEAR.y, distance(CAMERA_POSITION_WORLD, place));
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
}

void fragment() {
	float light;
	if (is_edge > 0.5) {
		// A thin line at its side, soft inwards, less and less as it goes up.
		float inwards = at.x * 0.5 + 0.5;
		light = (0.32 * (1.0 - inwards) * (1.0 - inwards) + 0.68 * smoothstep(0.16, 0.05, inwards)) * mix(1.0, 0.0, at.y * at.y);
	} else {
		light = smoothstep(0.0, 0.35, at.y) * smoothstep(1.0, 0.65, at.y) * (1.0 - at.x * at.x * 0.6);
	}
	ALBEDO = tint;
	ALPHA = alpha * light;
}
#endif
