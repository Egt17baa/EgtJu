shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The Demoledor. Its lines are electric blue while it walks and red when it is about to strike, and then the bars of its
// rams, or those between the barrels of its gun, light up one after the other. What burns inside it always shines, and
// more when it has to cool down: it is where it breaks. The plates that it has lost, the weights of its rams, the flaps
// and the fan of its motor are here too: each of them tells which it is in the fourth value of CUSTOM0.
// See Miniboss and tools/assetlib/miniboss.py. Its small detail is in textures: see sentinel.gdshader.
#include "res://src/game/machine.gdshaderinc"
#include "res://src/game/robot.gdshaderinc"

/// The orders of its lights. Under the first, those that count how far the warning has got.
const float SCALE = 1.25;
const float EYES = 2.0;
const float HEAT = 3.0;
/// Of a light of the scale that waits.
const float ASLEEP = 0.12;
const float PAINT_LIGHT = 0.1;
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
		float which = floor((FLAP_HINGE.y - place.z) / FLAP_HINGE.z + 1.0);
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
	float is_lamp = step(0.01, UV2.x);
	vec3 albedo = mix(texture(albedo_map, UV).rgb, vec3(0.01), is_lamp);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.4, 0.0), is_lamp);
	float metallic = orm.b;
	float roughness = orm.g;
	wear_down(0.8 * (1.0 - is_lamp), -VERTEX.z, albedo, roughness);
	float shade = orm.r;
	albedo *= mix(0.55, 1.0, shade);
	// Its paint burns with the warning too: nothing of it stays blue.
	albedo = mix(albedo, alert_color * (0.1 + 0.5 * dot(albedo, vec3(0.3, 0.59, 0.11))), alert * 0.85);
	vec3 color = mix(calm_color, alert_color, alert);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float outline = mix(0.05, 0.4, smoothstep(4.0, 14.0, -VERTEX.z));
	vec3 light = rim_color * outline * rim * rim * rim * power * (1.0 - alert);
	light += alert_color * alert * alert * (0.13 + 0.8 * rim * rim);
	if (is_lamp > 0.5) {
		float order = UV2.y;
		float lit = 1.0;
		if (order > HEAT) {
			color = heat_color;
			lit = (0.75 + 0.15 * sin(TIME * 3.0 + place.y * 9.0)) * (1.0 + 0.8 * vent);
		} else if (order > EYES) {
			lit = 1.0 + alert;
		} else if (order < SCALE) {
			lit = mix(ASLEEP, 1.6, max(1.0 - smoothstep(charge - 0.03, charge + 0.03, order + 0.03), 0.0));
		}
		light += color * UV2.x * lit * power;
	} else {
		// What burns lights its throat, and more of it with fewer plates over it.
		float near = max(1.0 - distance(place, vec3(0.0, 1.2, 0.8)) / 0.62, 0.0);
		light += heat_color * albedo * near * near * (1.2 + 2.0 * vent) * power;
	}
	// The rooms are dark: its color must be seen from afar.
	light += albedo * PAINT_LIGHT * shade * power;
	light += vec3(0.75, 0.9, 1.0) * flash * (0.03 + 0.4 * rim * rim);
	show_wounds(place, alert, albedo, metallic, roughness, light);
	ALBEDO = albedo;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.55;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = light;
}
