shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The armour of VEGA-7. Its lines tell its health: the order of each one is the health from which it is lit, so
// they go out from the feet up, and the ring on its back empties as a clock. See PlayerModel.
#include "res://src/game/machine.gdshaderinc"

const float ALWAYS = 1.25;
const float EYES = 2.0;
const float EYES_MIDDLE = 2.5;

uniform vec3 line_color : source_color = vec3(0.1, 0.78, 1.0);
/// Of the lines that are left when it has little health.
uniform vec3 low_color : source_color = vec3(1.0, 0.2, 0.04);
uniform vec3 hurt_color : source_color = vec3(1.0, 0.1, 0.06);
/// What the lines show, from 0 to 1.
uniform float health = 1.0;
/// From 0 to 1: how much of that is little.
uniform float need = 0.0;
/// Of all its lights: a blow makes them fail.
uniform float power = 1.0;
/// How open its eyes are.
uniform float eyes = 1.0;
/// Of a blow: how red it is, and how much it shines.
uniform float burn = 0.0;
uniform float shine = 0.0;

void vertex() {
	place = CUSTOM0.xyz;
	COLOR.rgb = paint_of(COLOR.rgb);
}

void fragment() {
	vec3 albedo = COLOR.rgb;
	float roughness = UV.y;
	float is_lamp = step(0.01, UV2.x);
	wear_down(1.0 - is_lamp, -VERTEX.z, albedo, roughness);
	float shade = COLOR.a;
	ALBEDO = mix(albedo * mix(0.45, 1.0, shade), hurt_color, burn * 0.9);
	METALLIC = UV.x;
	ROUGHNESS = roughness;
	SPECULAR = 0.55;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	if (is_lamp > 0.5) {
		float order = UV2.y;
		// Few are left: they shine more.
		vec3 color = mix(line_color, low_color * 1.6, need);
		float lit = 1.0 - smoothstep(health - 0.015, health + 0.015, order - 0.01);
		lit = mix(0.05, 1.0, lit);
		if (order > EYES) {
			color = line_color;
			lit = 1.0 - smoothstep(eyes * 0.4 - 0.05, eyes * 0.4 + 0.02, abs(order - EYES_MIDDLE));
		} else if (order > ALWAYS) {
			lit = 1.0;
		}
		EMISSION = color * UV2.x * lit * power;
	}
	EMISSION += hurt_color * shine;
}
