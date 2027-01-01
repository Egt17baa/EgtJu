shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// What is torn from an enemy: its own metal, with the same textures that it wore, scorched and with its lights out. Where it was
// torn from the rest, its edges glow until they cool. See Wreckage and tears(), in tools/blender/things/machinery.py.
#include "res://src/game/robot.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
/// How much each point can be out of its place, in metres, and how large a bend is.
uniform float bent = 0.05;
uniform float bend_size = 1.0;

/// How much it glows, and what makes it different from the rest. The ones that lie still are drawn all at once, and have
/// theirs in INSTANCE_CUSTOM.
instance uniform float heat = 0.0;
instance uniform float seed = 0.0;

/// From this order on, what glows is a torn edge: under it, they are the lights that it had.
const float TORN = 9.0;
/// What was inside is out now, whatever its textures say: at least so much light gets to it, and nothing is darker than dark
/// metal, or it would be a black hole.
const float LEAST_OPEN = 0.45;
const float DARKEST = 0.045;

varying vec3 place;
varying float grain;

void vertex() {
	grain = seed + INSTANCE_CUSTOM.r;
	place = VERTEX / bend_size;
	VERTEX += (sin(place.yzx * 7.0 + grain * 40.0) + sin(place.zxy * 17.0 + grain * 90.0) * 0.4) * bent;
}

void fragment() {
	float is_lamp = step(0.5, UV2.x);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.25, 0.0), is_lamp);
	float open = max(orm.r, LEAST_OPEN);
	vec3 albedo = mix(texture(albedo_map, UV).rgb, vec3(0.02), is_lamp) * mix(0.5, 1.0, open);
	// It keeps its paint, so that it is known; but it is a dead thing: smoke has blackened a side of it, and the blow has
	// left thin lines of bare metal.
	float cloud = clouds(place * 1.6 + grain * 19.0);
	float soot = smoothstep(0.35, 0.95, clouds(place * 0.9 + grain * 11.0) * 0.8 + clouds(place * 6.0 + grain * 5.0) * 0.25);
	float scratch = 1.0 - smoothstep(0.0, 0.05, abs(clouds(place * vec3(5.0, 31.0, 5.0) + grain * 7.0) - 0.5));
	scratch *= smoothstep(0.55, 0.65, clouds(place * 2.7 + grain * 3.0));
	albedo = mix(vec3(dot(albedo, vec3(0.3, 0.59, 0.11))), albedo, 0.92) * 0.92;
	albedo = mix(albedo, vec3(0.34, 0.35, 0.37), 0.7 * scratch);
	albedo = mix(albedo, vec3(0.022, 0.021, 0.021), 0.03 + 0.55 * soot);
	// Only to what is dark: its paint stays as vivid as it was.
	ALBEDO = albedo + max(DARKEST - dot(albedo, vec3(0.3, 0.59, 0.11)), 0.0) * vec3(1.0, 1.05, 1.15);
	METALLIC = mix(mix(orm.b, 0.8, scratch), 0.1, soot);
	ROUGHNESS = mix(max(orm.g, 0.35), 0.9, soot);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	AO = open;
	// Only the cracks of the metal are hot, thin and bright, where it has burnt, and not for long: they go red as they cool.
	float crack = 1.0 - smoothstep(0.0, 0.028, abs(cloud - 0.6));
	float hot = min(heat * 4.0, 1.0);
	EMISSION = vec3(1.0, 0.62 * hot, 0.22 * hot * hot) * hot * crack * crack * smoothstep(0.2, 0.6, soot) * 2.5;
	EMISSION += vec3(1.0, 0.45 * hot, 0.08 * hot * hot) * hot * is_lamp * step(TORN, UV2.y) * 4.0;
}
