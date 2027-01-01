shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The Guardian. The lines of its armour are pale cyan at rest, and red when it is about to strike: first and most of all
// what it is going to strike with, that lights up as the warning goes on. Its heart and the veins of the plates around it
// show how much it can be hurt there, and what is under the covers of its cannons, how hot they are. In the fourth value
// of CUSTOM0, what each part strikes with. See Guardian and tools/blender/things/guardian.py.
#include "res://src/game/machine.gdshaderinc"
#include "res://src/game/robot.gdshaderinc"

/// The orders of its lights. Under the first, those that count how far the warning has got.
const float SCALE = 1.25;
const float EYES = 2.0;
const float VEINS = 3.0;
const float HEART = 4.0;
const float VENTS = 5.0;
/// Of a light that waits.
const float ASLEEP = 0.12;
/// Of what its lights light around them.
const float SPILL = 1.2;
/// What its paint gives off, from near and from afar: the rooms are dark.
const vec2 PAINT_LIGHT = vec2(0.08, 0.2);
/// As in Guardian.CORE, and how far its light gets, in metres.
const vec3 CORE = vec3(0.0, 4.05, 2.15);
const float CORE_REACH = 2.6;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform vec3 calm_color : source_color = vec3(0.2, 0.85, 1.0);
uniform vec3 alert_color : source_color = vec3(1.0, 0.07, 0.01);
uniform vec3 rim_color : source_color = vec3(1.0, 0.94, 0.84);

/// From 0 to 1: it is about to attack.
instance uniform float alert = 0.0;
/// From 0 to 1: how far the warning has got.
instance uniform float charge = 0.0;
/// What it strikes with: 0, its hands; 1, its cannons; 2, its heart.
instance uniform float weapon = 0.0;
/// It has just been hit.
instance uniform float flash = 0.0;
/// Of its lights: 0 is off.
instance uniform float power = 1.0;
/// Of its heart: over 1, it is worth the most.
instance uniform float core_power = 0.0;
/// From 0 to 1: how hot its cannons are.
instance uniform float vent = 0.0;

varying flat float limb;

void vertex() {
	place = CUSTOM0.xyz;
	limb = CUSTOM0.w;
	if (wound > 0.0) {
		VERTEX += dents(place);
	}
}

void fragment() {
	if (is_veiled(FRAGCOORD.xy, -VERTEX.z)) {
		discard;
	}
	float is_lamp = step(0.5, UV2.x);
	float order = UV2.y;
	vec4 painted = texture(albedo_map, UV);
	vec3 albedo = mix(painted.rgb, vec3(0.01), is_lamp);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.4, 0.0), is_lamp);
	float metallic = orm.b;
	float roughness = orm.g;
	wear_down(0.8 * (1.0 - is_lamp), -VERTEX.z, albedo, roughness);
	float shade = orm.r;
	albedo *= mix(0.55, 1.0, shade);
	// What is about to strike is all fire. The rest keeps its volume, in dark red with its edges lit.
	float striker = 1.0 - step(0.5, abs(limb - 1.0 - weapon));
	float value = dot(albedo, vec3(0.3, 0.59, 0.11));
	vec3 burning = alert_color * mix(0.03 + 0.3 * value, 0.12 + 0.6 * value, striker);
	albedo = mix(albedo, burning, alert * 0.99);
	vec3 color = mix(calm_color, alert_color, alert);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float afar = smoothstep(6.0, 18.0, -VERTEX.z);
	vec3 light = rim_color * mix(0.04, 0.55, afar) * rim * rim * rim * min(power, 1.0) * (1.0 - alert);
	// Its upper faces burn more than those below.
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	light += alert_color * alert * alert * mix(0.05 + 0.1 * shade * (0.4 + 0.6 * up.y) + 0.9 * rim * rim, 0.3 + 0.9 * rim * rim, striker);
	// What a light gives, or what falls of it on what is around.
	vec3 falls = mix((albedo + 0.03) * painted.a * painted.a * SPILL, vec3(UV2.x), is_lamp);
	if (is_lamp + painted.a > 0.05) {
		float lit = power;
		if (order > VENTS) {
			// White when it is the hottest.
			color = mix(color, vec3(0.85, 1.0, 1.0), vent * 0.6);
			lit = power * (0.1 + 2.2 * vent);
		} else if (order > HEART) {
			// A star held inside: its skin boils, and it is whiter in its middle.
			vec3 way = normalize(place - CORE + vec3(0.0, 0.0, 0.1));
			float boil = clouds(way * 3.5 + vec3(0.0, TIME * 0.3, TIME * 0.5)) * 0.6 + clouds(way * 9.0 - vec3(TIME * 0.7)) * 0.4;
			color = mix(calm_color * vec3(0.3, 0.6, 1.0), mix(calm_color, vec3(1.0), 0.75), smoothstep(0.3, 0.7, boil + 0.35 * (1.0 - rim) - 0.12));
			color = mix(color, mix(alert_color, vec3(1.0, 0.5, 0.2), boil), alert * step(1.5, weapon));
			lit = 0.35 + 1.5 * core_power;
		} else if (order > VEINS) {
			// The beat goes out from the heart along them.
			float far = length(place.xy - CORE.xy);
			lit = (0.25 + core_power) * (0.75 + 0.35 * sin(far * 5.0 - TIME * 6.0));
		} else if (order > EYES) {
			lit = power * (1.0 + alert);
		} else if (order < SCALE) {
			float far = 1.0 - smoothstep(charge - 0.03, charge + 0.03, order + 0.03);
			lit = power * mix(ASLEEP, 1.7, far * striker);
		} else {
			lit = power * mix(1.0, 1.4, alert);
		}
		light += color * falls * lit;
	}
	if (is_lamp < 0.5) {
		// What the heart lights, when it is open.
		vec3 to_core = CORE + vec3(0.0, 0.0, 0.4) - place;
		float near = max(1.0 - length(to_core) / CORE_REACH, 0.0);
		light += color * albedo * near * near * core_power * 1.4;
	}
	light += albedo * mix(PAINT_LIGHT.x, PAINT_LIGHT.y, afar) * shade * min(power, 1.0);
	light += vec3(0.75, 0.9, 1.0) * flash * (0.03 + 0.4 * rim * rim);
	show_wounds(place, max(alert, is_lamp * step(VEINS, order)), albedo, metallic, roughness, light);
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
