shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The sentinel, the robot that walks. Its lines are of its own color while it looks for the player; when it is about
// to shoot they turn red, and those of its cannon light up from the breech to the end. What it has at its back always
// shines: it is where it breaks. See Walker, Enemy and tools/blender/things/sentinel.py. Its small detail is in textures, that
// tools/blender bakes; its lights are not in them, but what falls of them around is: the alpha of albedo_map.
#include "res://src/game/machine.gdshaderinc"
#include "res://src/game/robot.gdshaderinc"

/// The orders of its lights. Under the first, those of the cannon: how far of it each one is.
const float CANNON = 1.25;
const float EYES = 2.0;
const float FUEL = 3.0;
/// Of a light of the cannon that waits.
const float ASLEEP = 0.12;
const float PAINT_LIGHT = 0.1;
/// Of what its lights light around them.
const float SPILL = 1.2;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform vec3 calm_color : source_color = vec3(1.0, 0.56, 0.04);
uniform vec3 alert_color : source_color = vec3(1.0, 0.09, 0.01);
uniform vec3 fuel_color : source_color = vec3(1.0, 0.76, 0.2);
/// What tells it from the room from afar. Not of its color: there is orange light behind it.
uniform vec3 rim_color : source_color = vec3(0.75, 0.86, 1.0);

/// From 0 to 1: it is about to attack.
instance uniform float alert = 0.0;
/// From 0 to 1: how far the warning has got.
instance uniform float charge = 0.0;
/// It has just been hit.
instance uniform float flash = 0.0;
/// Of its lights: 0 is off.
instance uniform float power = 1.0;

void vertex() {
	place = CUSTOM0.xyz;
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
	// Its paint burns with the warning too: nothing of it stays amber.
	albedo = mix(albedo, alert_color * (0.1 + 0.5 * dot(albedo, vec3(0.3, 0.59, 0.11))), alert * (2.0 - alert) * 0.93);
	vec3 color = mix(calm_color, alert_color, alert);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float outline = mix(0.05, 0.4, smoothstep(4.0, 14.0, -VERTEX.z));
	vec3 light = rim_color * outline * rim * rim * rim * power * (1.0 - alert);
	light += alert_color * alert * alert * (0.13 + 0.8 * rim * rim);
	vec3 falls = mix((albedo + 0.03) * painted.a * painted.a * SPILL, vec3(UV2.x), is_lamp);
	if (is_lamp + painted.a > 0.05) {
		float order = UV2.y;
		float lit = 1.0;
		if (order > FUEL) {
			color = fuel_color;
			lit = 0.8 + 0.2 * sin(TIME * 3.0 + place.y * 9.0);
		} else if (order > EYES) {
			lit = 1.0 + alert;
		} else if (order < CANNON) {
			lit = mix(ASLEEP, 1.6, max(1.0 - smoothstep(charge - 0.03, charge + 0.03, order + 0.03), 0.0));
		}
		light += color * falls * lit * power;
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
