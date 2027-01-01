shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The generator of a place. Amber is what it is given, and it fills its gauge and its tank; cyan, that it runs, and then
// its mouth turns. Its lines and screens come back one by one each time that it is restored. Neither is ever red.
// See Generator and tools/blender/things/generator.py. Its small detail is in textures; the alpha of its color is how much of the
// light of its lamps falls there.
#include "res://src/game/machine.gdshaderinc"
#include "res://src/game/robot.gdshaderinc"

/// The orders of its lights, as in generator.py. Under the first, those of the gauge.
const float GAUGE = 1.25;
const float HEART = 2.0;
const float LINES = 4.0;
const float SCREENS = 7.0;
/// What turns, and around what: see generator.py.
const int ROTOR = 1;
const vec3 PIVOT = vec3(0.0, 1.45, 0.0);
const vec3 AXIS = vec3(0.0, 0.52992, -0.84805);
/// Of the bottom of its throat, along the axis.
const float BOTTOM = -0.08;
/// Of a mark of the gauge that is not lit: it still says how much is missing.
const float ASLEEP = 0.1;
/// Of the lines and screens that are not restored.
const float BROKEN = 0.02;
const float RESTORED = 0.7;
/// Of the light of its lamps on what is around them.
const float SPILL = 1.5;
/// Of its own paint, from near and from afar: the rooms are dark.
const float PAINT_LIGHT = 0.08;
const float PAINT_LIGHT_AFAR = 0.3;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform vec3 feed_color : source_color = vec3(1.0, 0.62, 0.1);
uniform vec3 run_color : source_color = vec3(0.1, 0.76, 1.0);
uniform vec3 empty_color : source_color = vec3(0.55, 0.68, 0.8);
uniform vec3 rim_color : source_color = vec3(0.75, 0.86, 1.0);

/// From 0 to 1, how full it is; while it runs, what is left.
instance uniform float charge = 0.0;
/// From 0, still, to 1.
instance uniform float running = 0.0;
/// How far its rotor has turned.
instance uniform float turn = 0.0;
/// What has just gone in, from 0 to 1.
instance uniform float gulp = 0.0;
/// How many times it has been powered, from 0 to 3.
instance uniform float restored = 0.0;
/// How much its lights move: less with fewer flashes.
instance uniform float liveliness = 1.0;

float line(float away, float wide, float soft) {
	return 1.0 - smoothstep(wide, wide + soft, abs(away));
}

/// What a screen shows, from -1 to 1 on each side: how full it is, how it beats and how it turns.
float screen(int which, vec2 at, float soft) {
	float edge = line(max(abs(at.x) - 0.84, abs(at.y) - 0.8), 0.02, soft) * 0.4;
	if (which == 0) {
		float bar = floor((at.x + 0.7) / 0.28);
		float tall = clamp(mix(0.2 + 0.12 * bar, 0.85 + 0.1 * sin(TIME * 1.3 + bar * 2.0) * liveliness, max(charge, running * 0.8)), 0.0, 1.0);
		float inside = step(0.0, bar) * step(bar, 4.0) * step(abs(fract((at.x + 0.7) / 0.28) - 0.45), 0.32);
		return edge + inside * step(-0.6, at.y) * (1.0 - smoothstep(tall * 1.2 - 0.6, tall * 1.2 - 0.6 + soft, at.y));
	}
	if (which == 1) {
		float wave = sin(at.x * 7.0 - TIME * 1.6 * liveliness) * mix(0.12, 0.5, running) * (1.0 - at.x * at.x);
		return edge + line(at.y - wave, 0.05, 0.08 + soft) + line(at.y, 0.0, soft) * 0.25;
	}
	float r = length(at * vec2(1.25, 1.0));
	float sweep = fract(atan(at.y, at.x * 1.25) / TAU - TIME * 0.25 * liveliness);
	return edge + line(r - 0.62, 0.04, soft) + line(r - 0.32, 0.03, soft) * 0.7 + step(r, 0.62) * sweep * sweep * 0.7;
}

void vertex() {
	place = CUSTOM0.xyz;
	if (int(CUSTOM0.w + 0.5) == ROTOR) {
		float c = cos(turn);
		float s = sin(turn);
		mat3 across = mat3(vec3(0.0, AXIS.z, -AXIS.y), vec3(-AXIS.z, 0.0, AXIS.x), vec3(AXIS.y, -AXIS.x, 0.0));
		mat3 spin = mat3(1.0) * c + across * s + outerProduct(AXIS, AXIS) * (1.0 - c);
		VERTEX = PIVOT + spin * (VERTEX - PIVOT);
		NORMAL = spin * NORMAL;
		TANGENT = spin * TANGENT;
	}
}

void fragment() {
	if (is_veiled(FRAGCOORD.xy, -VERTEX.z)) {
		discard;
	}
	float is_lamp = step(0.01, UV2.x);
	vec4 painted = texture(albedo_map, UV);
	vec3 albedo = mix(painted.rgb, vec3(0.012), is_lamp);
	// Its lamps do not shine with the light of the room: they would look lit.
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.7, 0.0), is_lamp);
	float metallic = orm.b;
	float roughness = orm.g;
	wear_down(0.9 * (1.0 - is_lamp), -VERTEX.z, albedo, roughness);
	float shade = orm.r;
	albedo *= mix(0.5, 1.0, shade);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float afar = smoothstep(4.0, 16.0, -VERTEX.z);
	vec3 color = mix(feed_color, run_color, running);
	// How much its throat burns. Empty it still breathes a little, very slowly: it can be fed.
	float heart = mix(0.13 + 0.05 * sin(TIME * 1.6) * liveliness, 0.45 + 0.5 * charge, smoothstep(0.0, 0.06, charge));
	heart = mix(heart, 1.05 + 0.07 * sin(TIME * 7.0) * liveliness, running) + 0.7 * gulp;
	vec3 light = rim_color * mix(0.04, 0.35, afar) * rim * rim * rim;
	float order = UV2.y;
	bool is_screen = order > SCREENS;
	// Of the lamp, or of the one whose light falls here: its textures know how much.
	vec3 shines;
	if (order < GAUGE) {
		float lit = 1.0 - smoothstep(charge - 0.004, charge + 0.004, order);
		// The next one to be filled is waiting.
		float next = (1.0 - lit) * (1.0 - smoothstep(charge + 0.05, charge + 0.09, order)) * step(0.01, charge) * (1.0 - running);
		float wave = fract(order * 0.8 - TIME * 0.45);
		float flow = mix(1.0 + 0.5 * gulp, 0.86 + 0.5 * wave * wave * liveliness, running);
		shines = mix(empty_color * (ASLEEP + 0.16 * next), color * flow, lit);
	} else if (order < LINES) {
		// Rings of light that go inwards.
		float deep = order - HEART;
		float wave = fract(deep * 0.75 - TIME * mix(0.35, 0.8, running));
		float chase = mix(1.0, 0.45 + 0.9 * wave * wave, liveliness * step(0.01, charge));
		shines = color * heart * mix(chase, 1.25, smoothstep(0.8, 0.95, deep));
	} else {
		float which = floor(order - (is_screen ? SCREENS : LINES));
		float power = mix(BROKEN, RESTORED, clamp(restored - which, 0.0, 1.0));
		shines = run_color * max(power, running * (is_screen ? 1.0 : 1.15));
		if (is_screen && is_lamp > 0.5) {
			vec2 at = vec2((0.28 - 0.28 * which - place.x) / 0.1075, (place.y - 0.605) / 0.081);
			float soft = max(fwidth(at.y), 0.03);
			vec3 shown = mix(run_color, vec3(0.75, 0.95, 1.0), 0.25) * screen(int(which), at, soft) * 1.5 + run_color * 0.16;
			shines = shown * max(power, running);
		}
	}
	if (is_lamp > 0.5) {
		light += shines * UV2.x;
	} else {
		light += shines * (albedo + 0.03) * painted.a * painted.a * SPILL;
		// What burns in its throat lights what is around it.
		float near = max(1.0 - distance(place, PIVOT + AXIS * BOTTOM) / 0.78, 0.0);
		light += color * (albedo + 0.02) * near * near * 3.6 * heart;
		light += albedo * mix(PAINT_LIGHT, PAINT_LIGHT_AFAR, afar) * shade;
	}
	ALBEDO = albedo;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = mix(mix(0.55, 0.35, afar), 0.08, is_lamp);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = light;
}
