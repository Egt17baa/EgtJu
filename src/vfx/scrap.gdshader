shader_type spatial;
render_mode skip_vertex_transform, shadows_disabled;
//VARIANT
// The small things that a machine throws when it breaks: bolts, with PLATE the splinters of
// its plates, with DROP the drops of its oil and with CABLE its cables. They fly, fall to the floor, bounce, and stay.
// Each one is an item of a Swarm: its matrix is not where it is but how it was thrown.

uniform float clock = 0.0;

const float GRAVITY = 18.0;
// Of the speed of a fall, what each bounce keeps.
#ifdef DROP
const float BOUNCE = 0.0;
#else
const float BOUNCE = 0.32;
#endif
const float SLIDE = 6.0;

varying float hot;
varying float tone;
#ifdef PLATE
// Of its outer side, that was painted: 1 there and 0 on the other, that is bare.
varying float painted;
#endif

vec3 turned(vec3 v, vec3 axis, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
}

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 about = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = max(clock - about.x, 0.0);
	float seed = about.z;
	float size = more.y;

	// It falls, and bounces twice.
	float drop = max(at.y - more.x, 0.0);
	float touch = sqrt(speed.y * speed.y + 2.0 * GRAVITY * drop);
	float fall = (speed.y + touch) / GRAVITY;
	float up = touch * BOUNCE;
	float first = 2.0 * up / GRAVITY;
	float second = first * BOUNCE;
	float rest = fall + first + second;
	float height = 0.0;
	if (t < fall) {
		height = drop + speed.y * t - 0.5 * GRAVITY * t * t;
	} else if (t < fall + first) {
		float own = t - fall;
		height = up * own - 0.5 * GRAVITY * own * own;
	} else if (t < rest) {
		float own = t - fall - first;
		height = up * BOUNCE * own - 0.5 * GRAVITY * own * own;
	}
	float far = min(t, fall) + (1.0 - exp(-SLIDE * max(t - fall, 0.0))) / SLIDE;
	at = vec3(at.x + speed.x * far, more.x + max(height, 0.0), at.z + speed.z * far);

	// It turns until it lies still, on its flat side.
	float left = max(rest - t, 0.0);
	vec3 axis = normalize(vec3(fract(seed * 7.13), fract(seed * 3.71), fract(seed * 5.37)) - 0.5 + 0.001);
	vec3 local = VERTEX;
	vec3 normal = NORMAL;
#ifdef DROP
	// Long while it flies and flat once it has fallen.
	float flat_now = smoothstep(fall - 0.02, fall + 0.1, t);
	vec3 way = normalize(vec3(speed.x, speed.y - GRAVITY * min(t, fall), speed.z) + 0.001);
	vec3 flying = local + way * dot(local, way) * 1.6;
	vec3 lying = local * vec3(2.2 + seed * 2.0, 0.06, 2.2 + fract(seed * 9.1) * 2.0);
	local = mix(flying, lying, flat_now);
	normal = normalize(mix(normal, vec3(normal.x * 0.2, 1.0, normal.z * 0.2), flat_now));
	at.y += 0.012;
#else
#ifdef CABLE
	// It whips about, and stays with a bend.
	float whip = min(left, 1.0);
	float along = VERTEX.x;
	float turn = along * (5.0 + 4.0 * seed) + seed * 40.0;
	local.z += sin(turn + left * 17.0) * (0.13 + 0.1 * whip) + along * along * 0.5;
	local.y += sin(turn * 1.3 + left * 23.0) * 0.28 * whip + abs(sin(turn)) * 0.02;
#endif
#ifdef PLATE
	// None is like another: long or wide, and bent by what tore it.
	float longer = mix(0.65, 1.5, fract(seed * 23.9));
	float bend = (fract(seed * 17.3) - 0.35) * 7.0;
	painted = step(0.0, normal.y);
	normal = normalize(vec3(normal.x / longer - normal.y * 2.0 * bend * local.x, normal.y, normal.z * longer));
	local.y += bend * local.x * local.x;
	local.xz *= vec2(longer, 1.0 / longer);
#endif
	float spin = left * (6.0 + 16.0 * fract(seed * 11.3));
	local = turned(local, axis, spin);
	normal = turned(normal, axis, spin);
	local = turned(local, vec3(0.0, 1.0, 0.0), seed * 50.0);
	normal = turned(normal, vec3(0.0, 1.0, 0.0), seed * 50.0);
	at.y += 0.02 * size;
#endif
	float sunk = smoothstep(about.y - 2.0, about.y, clock);
	at.y -= sunk * 0.35;
	// Out of its time it is not there.
	size *= step(clock, about.y);
	VERTEX = (VIEW_MATRIX * vec4(at + local * size, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	tone = fract(seed * 13.7);
	// The small ones and the thin ones cool first.
	hot = min(more.z, 1.6) * exp(-t * (1.5 + 3.0 * tone));
}

void fragment() {
#ifdef DROP
	ALBEDO = vec3(0.012, 0.01, 0.011);
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
#else
#ifdef CABLE
	ALBEDO = mix(vec3(0.03, 0.032, 0.036), vec3(0.17, 0.15, 0.06), step(0.72, tone));
	ROUGHNESS = 0.7;
#else
#ifdef PLATE
	// Bare metal inside. Outside, white enamel, graphite, or the amber of its marks.
	vec3 coat = tone < 0.5 ? vec3(0.50, 0.52, 0.55) : (tone < 0.86 ? vec3(0.045, 0.048, 0.056) : vec3(0.62, 0.29, 0.03));
	ALBEDO = mix(vec3(0.27, 0.275, 0.29), coat, painted);
	METALLIC = mix(0.8, 0.1, painted);
	ROUGHNESS = mix(0.38, 0.45, painted);
#else
	// Steel, clean or blackened.
	ALBEDO = mix(vec3(0.07, 0.07, 0.077), vec3(0.42, 0.43, 0.45), tone);
	METALLIC = 0.75;
	ROUGHNESS = 0.36;
#endif
#endif
	// It comes out white-hot, turns to gold and goes out as amber: only what attacks is red.
	EMISSION = mix(vec3(1.0, 0.5, 0.1), vec3(1.0, 0.86, 0.55), min(hot, 1.0)) * hot * hot * 2.4;
#endif
}
