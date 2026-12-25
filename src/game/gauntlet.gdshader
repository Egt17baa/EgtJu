shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The glove of the vortex. It opens its petals here, so that all of it is a single draw, and lights the line of each
// one from its hinge to its tip, one petal after another. See Gauntlet and tools/assetlib/gauntlet.py.
#include "res://src/game/machine.gdshaderinc"

const float PETALS = 5.0;
/// Where a petal turns: how far from the arm, and along it.
const vec2 HINGE = vec2(0.1975, 0.424);
/// The orders of its lights: under the first, what is always lit; over the second, the coils.
const float ALWAYS = -0.5;
const float COILS = 9.5;
/// Of a line that is not lit.
const float ASLEEP = 0.07;

uniform vec3 emission : source_color = vec3(0.12, 0.72, 1.0);
uniform float energy = 1.4;
uniform vec3 danger_color : source_color = vec3(1.0, 0.2, 0.02);
/// More of it, and it would look pink.
const float DANGER_ENERGY = 2.0;
/// How full it is, from 0 to 1.
uniform float load = 0.35;
/// How near the overload is, from 0 to 1: how much of each petal it has taken, from the tip.
uniform float danger = 0.0;
/// The angle of the petals.
uniform float angle = 0.4;

void vertex() {
	place = CUSTOM0.xyz;
	COLOR.rgb = paint_of(COLOR.rgb);
	if (CUSTOM0.w > 0.5) {
		float around = (CUSTOM0.w - 1.0) * TAU / PETALS;
		vec3 out_way = vec3(cos(around), 0.0, -sin(around));
		vec2 turn = vec2(cos(angle), sin(angle));
		vec2 at = vec2(dot(VERTEX, out_way), VERTEX.y) - HINGE;
		vec2 moved = HINGE + vec2(at.x * turn.x - at.y * turn.y, at.x * turn.y + at.y * turn.x);
		VERTEX += out_way * (moved.x - at.x - HINGE.x);
		VERTEX.y = moved.y;
		vec2 facing = vec2(dot(NORMAL, out_way), NORMAL.y);
		vec2 turned = vec2(facing.x * turn.x - facing.y * turn.y, facing.x * turn.y + facing.y * turn.x);
		NORMAL += out_way * (turned.x - facing.x);
		NORMAL.y = turned.y;
	}
}

void fragment() {
	vec3 albedo = COLOR.rgb;
	float roughness = UV.y;
	float is_lamp = step(0.01, UV2.x);
	wear_down(1.0 - is_lamp, -VERTEX.z, albedo, roughness);
	float shade = COLOR.a;
	ALBEDO = albedo * mix(0.45, 1.0, shade);
	METALLIC = UV.x;
	ROUGHNESS = roughness;
	SPECULAR = 0.55;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	if (is_lamp > 0.5) {
		float order = UV2.y;
		vec3 color = emission * energy;
		vec3 red = danger_color * min(energy, DANGER_ENERGY);
		float lit = 1.0;
		if (order > COILS) {
			lit = mix(0.35, 1.0, load);
			color = mix(color, red, danger);
		} else if (order > ALWAYS) {
			lit = mix(ASLEEP, 1.0, 1.0 - smoothstep(load * PETALS - 0.02, load * PETALS + 0.02, order));
			float taken = smoothstep(-0.03, 0.03, fract(order) - (1.0 - danger * 1.06)) * step(0.001, danger);
			color = mix(color, red, taken);
			lit = max(lit, taken);
			ALBEDO *= 1.0 - taken * 0.8;
		}
		EMISSION = color * UV2.x * lit;
	}
}
