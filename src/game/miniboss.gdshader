shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The Demoledor. Its lines are electric blue while it walks and red when it is about to strike, and then the bars of its
// rams, or those between the barrels of its gun, light up one after the other. What burns inside it always shines, and
// more when it has to cool down: it is where it breaks. The plates that it has lost, the weights of its rams, the flaps
// and the fan of its motor are here too: each of them tells which it is in the fourth value of CUSTOM0.
// See Miniboss and tools/blender/things/miniboss.py. Its small detail is in textures: see sentinel.gdshader.
#include "res://src/game/machine.gdshaderinc"
#include "res://src/game/robot.gdshaderinc"

/// The orders of its lights. Under the first, those that count how far the warning has got.
const float SCALE = 1.25;
const float EYES = 2.0;
const float HEAT = 3.0;
/// Of a light of the scale that waits.
const float ASLEEP = 0.12;
const float PAINT_LIGHT = 0.1;
/// Of what its lights light around them.
const float SPILL = 1.2;
const float PAINT_LIGHT_AFAR = 0.24;
/// What moves by itself, or goes: as in miniboss.py.
const int DOORS = 1;
const int JAW = 2;
const int HAMMER = 3;
const int FLAPS = 4;
const int FAN = 5;
/// How far up the weights go, in metres; how far the flaps open, in radians, and where the hinge of the first one is and
/// how far one is from the next; the middle of the fan, how much it leans and how fast it turns.
const float HAMMER_WAY = 0.3;
const float FLAP_ANGLE = -1.0;
const vec3 FLAP_HINGE = vec3(2.045, -0.791, 0.15);
const vec3 FAN_AT = vec3(0.0, 1.76, -1.2);
const float FAN_LEAN = 0.1396;
const float FAN_SPEED = 7.0;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform vec3 calm_color : source_color = vec3(0.16, 0.36, 1.0);
uniform vec3 alert_color : source_color = vec3(1.0, 0.07, 0.01);
uniform vec3 heat_color : source_color = vec3(1.0, 0.66, 0.16);
uniform vec3 rim_color : source_color = vec3(0.75, 0.86, 1.0);

/// From 0 to 1: it is about to attack.
instance uniform float alert = 0.0;
/// From 0 to 1: how far the warning has got.
instance uniform float charge = 0.0;
/// What it strikes with: 0, its rams; 1, its gun.
instance uniform float shoots = 0.0;
/// It has just been hit.
instance uniform float flash = 0.0;
/// Of its lights: 0 is off.
instance uniform float power = 1.0;
/// How many it still has over its weak point: the one below goes first, and then the one on its right.
instance uniform float plates = 3.0;
/// From 0 to 1: how far up the weights of its rams are.
instance uniform float hammer = 0.0;
/// From 0 to 1: its flaps are open, and what burns inside burns more.
instance uniform float vent = 0.0;

/// How much a point is of what is about to strike.
float strikes(vec3 at) {
	float out_of_hull = abs(at.x);
	float ram = max(step(0.955, out_of_hull), step(0.84, out_of_hull) * step(0.92, at.z));
	float gun = step(1.8, at.y) * step(out_of_hull, 0.4) * step(-0.55, at.z);
	return mix(ram, gun, shoots);
}

vec3 turned(vec3 from, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec3(from.x, from.y * c - from.z * s, from.y * s + from.z * c);
}

void vertex() {
	place = CUSTOM0.xyz;
	int limb = int(CUSTOM0.w + 0.5);
	if (limb == DOORS || limb == JAW) {
		float left = limb == JAW ? 2.5 : (place.x < 0.0 ? 1.5 : 0.5);
		VERTEX *= step(left, plates);
	} else if (limb == HAMMER) {
		VERTEX.y += HAMMER_WAY * hammer;
	} else if (limb == FLAPS) {
		// Short of one: where one ends is still its own.
		float which = floor((FLAP_HINGE.y - place.z) / FLAP_HINGE.z + 0.97);
		vec3 from = place - vec3(place.x, FLAP_HINGE.x, FLAP_HINGE.y - which * FLAP_HINGE.z);
		float angle = FLAP_ANGLE * vent;
		VERTEX += turned(from, angle) - from;
		NORMAL = turned(NORMAL, angle);
		TANGENT = turned(TANGENT, angle);
	} else if (limb == FAN) {
		float angle = mod(TIME * FAN_SPEED, TAU);
		mat3 lean = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(FAN_LEAN), sin(FAN_LEAN)), vec3(0.0, -sin(FAN_LEAN), cos(FAN_LEAN)));
		mat3 spin = mat3(vec3(cos(angle), sin(angle), 0.0), vec3(-sin(angle), cos(angle), 0.0), vec3(0.0, 0.0, 1.0));
		mat3 turn = lean * spin * transpose(lean);
		VERTEX += turn * (place - FAN_AT) - (place - FAN_AT);
		NORMAL = turn * NORMAL;
		TANGENT = turn * TANGENT;
	}
	if (wound > 0.0) {
		VERTEX += dents(place);
	}
}

void fragment() {
	if (is_veiled(FRAGCOORD.xy, -VERTEX.z)) {
		discard;
	}
	float is_lamp = step(0.5, UV2.x);
	vec4 painted = texture(albedo_map, UV);
	vec3 albedo = mix(painted.rgb, vec3(0.01), is_lamp);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.4, 0.0), is_lamp);
	float metallic = orm.b;
	float roughness = orm.g;
	wear_down(0.8 * (1.0 - is_lamp), -VERTEX.z, albedo, roughness);
	float shade = orm.r;
	albedo *= mix(0.55, 1.0, shade);
	// Its paint burns with the warning too: nothing of it stays blue. What is about to strike is all fire, and the rest
	// keeps its volume, in dark red with its edges lit.
	float striker = strikes(place);
	float value = dot(albedo, vec3(0.3, 0.59, 0.11));
	vec3 burning = alert_color * mix(0.03 + 0.3 * value, 0.12 + 0.6 * value, striker);
	albedo = mix(albedo, burning, alert * 0.99);
	vec3 color = mix(calm_color, alert_color, alert);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float afar = smoothstep(4.0, 14.0, -VERTEX.z);
	vec3 light = rim_color * mix(0.05, 0.85, afar) * rim * rim * rim * power * (1.0 - alert);
	// Its upper faces burn more than those below.
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	light += alert_color * alert * alert * mix(0.05 + 0.1 * shade * (0.4 + 0.6 * up.y) + 0.9 * rim * rim, 0.3 + 0.9 * rim * rim, striker);
	// What a light gives, or what falls of it on what is around.
	vec3 falls = mix((albedo + 0.03) * painted.a * painted.a * SPILL, vec3(UV2.x), is_lamp);
	if (is_lamp + painted.a > 0.05) {
		float order = UV2.y;
		float lit = 1.0;
		if (order > HEAT) {
			color = heat_color;
			lit = (0.75 + 0.15 * sin(TIME * 3.0 + place.y * 9.0)) * (1.0 + 0.8 * vent + 0.7 * afar);
		} else if (order > EYES) {
			lit = 1.0 + alert;
		} else if (order < SCALE) {
			lit = mix(ASLEEP, 1.6, max(1.0 - smoothstep(charge - 0.03, charge + 0.03, order + 0.03), 0.0));
		}
		light += color * falls * lit * power;
	}
	if (is_lamp < 0.5) {
		// What burns lights its throat, and more of it with fewer plates over it.
		float near = max(1.0 - distance(place, vec3(0.0, 1.2, 0.8)) / 0.62, 0.0);
		light += heat_color * albedo * near * near * (1.2 + 2.0 * vent + 2.2 * afar) * power;
	}
	// The rooms are dark: its color must be seen from afar.
	light += albedo * mix(PAINT_LIGHT, PAINT_LIGHT_AFAR, afar) * shade * power;
	light += vec3(0.75, 0.9, 1.0) * flash * (0.03 + 0.4 * rim * rim);
	show_wounds(place, alert, albedo, metallic, roughness, light);
	ALBEDO = albedo;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.55 * (1.0 - 0.6 * alert);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = light;
}
