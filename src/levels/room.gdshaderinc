// What the fixed parts of a level look like. Their light comes baked, from
// tools/import_assets.py, so it costs nothing to compute; the lights of the scene only
// add to it. The reflections come from a panorama of the room, seen from its center.
//
// Shaders that include it can define, before: FLOOR, for the floor, whose light is in a
// texture seen from above, with sharp shadows; CHEAP, for the low quality: no relief, no wear
// and reflections that do not depend on the place; and RICH, for the high one: the wear has
// relief, and changes from one place to another. DAY is for the levels with two lights: the second one comes in
// CUSTOM0 (see pack() in tools/assetlib/bake.py), and in textures of its own.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metallic = 0.5;
uniform float roughness = 1.0;
uniform float normal_scale = 1.0;
/// 0 if nothing glows in it: then its texture is not even read.
uniform float emission_energy = 0.0;

/// How much color it has lost, from 0 to 1, and how used it is: 1 is as the rest of the station.
uniform float faded = 0.15;
uniform float used = 1.0;
/// How much of the room it mirrors: dark paint in front of a fire would be the color of the fire.
uniform float mirror = 1.0;
/// How many sizes smaller its textures are read from afar: joints that are thin and dark would look drawn with a pen.
/// Only with FAR_BLUR: when the whole room had it, it cost some 7 % of the frame.
uniform float far_blur = 0.0;

/// Set for the whole level by Look.
uniform sampler2D surroundings : filter_linear_mipmap, repeat_enable;
uniform vec3 surroundings_eye = vec3(0.0, 3.0, 6.0);
/// Radius and height of the room, to know what a reflection hits.
uniform vec2 room_size = vec2(33.0, 28.0);
/// Light added everywhere, more from above, so that nothing is lost in the dark.
uniform vec3 fill_light : source_color = vec3(0.0);
uniform float light_energy = 1.0;
uniform float reflection_energy = 1.0;
uniform float lamp_energy = 1.0;
/// From 0 to 1, how much of the orange fire that was baked with the rest is gone.
uniform float fire_lost = 0.0;
#ifdef RICH
/// From 0 to 1, the energy of the station: it goes by along the lamps, as in neon.gdshader. How long each wave is, in
/// metres, and how many go by each second.
uniform float powered = 0.0;
const float PULSE = 24.0;
const float PULSE_RATE = 0.3;
#endif

/// Metres from the camera at which that starts, and at which it is whole.
const float BLUR_NEAR = 7.0;
const float BLUR_FAR = 24.0;
#ifdef FAR_BLUR
#define BLUR , far_blur * smoothstep(BLUR_NEAR, BLUR_FAR, -VERTEX.z)
#else
#define BLUR
#endif
#ifdef DAY
/// Which of the two lights there is, from 0 to 1, and what the lamps have left with the second one.
uniform float day = 0.0;
uniform float day_lamps = 0.2;
uniform sampler2D surroundings_day : filter_linear_mipmap, repeat_enable;
#ifndef FLOOR
/// What people have painted, linear: each vertex says which one it has. The first one is white.
uniform vec3 paints[16];
varying vec3 coat;
#endif
#ifdef FLOOR
uniform sampler2D floor_light_day : filter_linear, repeat_disable;
uniform sampler2D floor_flow_day : filter_linear, repeat_disable;
#endif
#endif
const float LEAST_KEY = 0.2;
const float LIGHT_RANGE = 6.0;
/// Of the fill light, what the upright parts get on top of the rest.
const float WALL_LIFT = 3.6;
const float LIGHT_GAMMA = 2.2;
/// Under 1, the metals keep some of their own color: they reflect only a panorama.
const float METAL_DARKNESS = 0.82;
#ifdef CHEAP
// Without relief, they would shine all at once.
const float MAX_REFLECTION = 0.8;
#else
const float MAX_REFLECTION = 4.0;
#endif
const float SURROUNDINGS_LODS = 6.0;
/// The light of the fire. In a level that has one, nothing else is redder than it is blue.
const vec3 FIRE = vec3(1.0, 0.4, 0.08);
/// What comes in its place, so that what only had the fire is not left in the dark.
const vec3 AFTER_FIRE = vec3(0.09, 0.15, 0.2);

#ifndef CHEAP
#include "res://src/levels/wear.gdshaderinc"
/// Set by Look. A computer leaves the wear for the high quality: a twelfth of what a frame of the medium one took.
uniform bool is_worn = true;
/// Side of the square of wear that repeats, and of the one that says where there is more of it.
const float WEAR_METRES = 2.3;
const float WEAR_PATCHES = 13.0;
/// From here on, in metres from the camera, it fades until nothing is left.
#ifdef RICH
const float WEAR_NEAR = 8.0;
const float WEAR_FAR = 18.0;
// Little: on what is smooth, more of it breaks each highlight into specks, and shimmers.
const float WEAR_RELIEF = 0.04;
/// Its relief is only seen from nearer, and further away it is not even read.
const float RELIEF_FAR = 6.0;
#else
const float WEAR_NEAR = 6.0;
const float WEAR_FAR = 13.0;
#endif
const float LEAST_FACING = 0.15;
const vec3 BARE_METAL = vec3(0.25, 0.255, 0.265);
const vec3 GRIME = vec3(0.045, 0.04, 0.036);
/// How high on the walls the dirt of the floor climbs.
const float FOOT = 0.9;

/// Leaves the surface used: rougher and smoother in patches, chipped at its edges, and dirty
/// where nobody cleans. bump: the relief of its texture. facing: 1 if it is seen from the front, and 0 edgeways.
/// Returns what to add to the normal.
vec3 use(inout vec3 albedo, inout vec3 orm, vec3 bump, vec3 place, vec3 plain, float away, float facing) {
	Laid laid = lay(place, plain, WEAR_METRES);
#ifdef RICH
	// From afar only the large stains are left: the same texture, much larger.
	vec4 stains = textureLod(wear_map, laid.at * (WEAR_METRES / WEAR_PATCHES) + 0.37, 2.0);
	float patches = clamp((stains.g - 0.5) * 1.5 + 0.5, 0.0, 1.0);
#else
	// Medium, for phones, reads the texture only once, and only from near.
	vec4 stains = vec4(0.0);
	float patches = 0.5;
#endif
	float corner = clamp((1.0 - orm.r) * 1.7, 0.0, 1.0);
#ifdef FLOOR
	float foot = 0.0;
	float streaks = 0.0;
	// People walk on it: it is polished rather than dirty.
	const float DUST = 0.2;
#else
	float foot = exp(-max(place.y, 0.0) / FOOT) * (1.0 - abs(plain.y)) * 0.5;
	float streaks = stains.a * (1.0 - abs(plain.y)) * 0.25;
	const float DUST = 0.3;
#endif
	float near = 1.0 - smoothstep(WEAR_NEAR, WEAR_FAR, away);
	vec4 wear = vec4(0.0, 0.5, 0.0, 0.3);
	vec3 relief = vec3(0.0);
	if (near > 0.0) {
		// The floor is seen edgeways, where its marks are as tight as from further: sharper, it shimmers with each step.
		float seen_from = away / max(facing, LEAST_FACING);
		wear = mix(wear, read_wear(laid.at, seen_from), near);
#ifdef RICH
		if (away < RELIEF_FAR) {
			relief = read_relief(laid, seen_from) * (1.0 - smoothstep(RELIEF_FAR * 0.5, RELIEF_FAR, away)) * used;
		}
#endif
	}
	// Paint chips where things hit it; a metal without paint only gets scratched.
	float edge = clamp(length(bump.xy) * 1.6 - 0.12, 0.0, 1.0);
	float paint = 1.0 - smoothstep(0.45, 0.8, orm.b);
	float bare = (-0.06 + 0.3 * edge + 0.06 * foot + 0.1 * (patches - 0.4)) * used;
	float chip = chipped(wear, clamp(bare, 0.0, 0.6)) * paint * near;
	float scratch = wear.r * (0.25 + 0.75 * patches);
	// It is looked after: what is left is in the corners and at the foot of the walls, not in the open.
	float dirt = clamp(corner * (0.25 + 0.4 * wear.a) + foot * (0.2 + wear.a) + DUST * (1.0 - patches) * (0.1 + 0.3 * wear.g)
			+ smoothstep(0.5, 1.0, wear.a) * 0.04 + streaks * 0.2, 0.0, 1.0);
	albedo = mix(albedo, BARE_METAL * (0.6 + 0.6 * wear.g), chip * 0.9);
	albedo = mix(albedo, albedo * 1.5 + 0.03, scratch * 0.5);
	albedo = mix(albedo, albedo * 0.3 + GRIME, dirt * 0.6 * (1.0 - chip * 0.6));
	orm.b = mix(orm.b, 0.75, chip) * (1.0 - dirt * 0.6);
	float rough = mix(orm.g, 0.3, chip * 0.8) * (0.8 + 0.3 * wear.g) * (1.0 - 0.12 * patches);
	orm.g = clamp(mix(rough - scratch * 0.18, 0.88, dirt * 0.6), 0.08, 1.0);
	return relief;
}
#endif

vec3 decode_light(vec3 stored) {
	return pow(stored, vec3(LIGHT_GAMMA)) * LIGHT_RANGE;
}

/// The same light without the part of it that came from the fire.
vec3 without_fire(vec3 light) {
	float fire = max(light.r - light.b, 0.0) / (FIRE.r - FIRE.b) * fire_lost;
	vec3 left = max(light - fire * FIRE, vec3(0.0));
	// Next to the fire the baked light was cut, and what is left would be green.
	// With the fire on, not even a green light changes.
	left.g = mix(left.g, min(left.g, max(left.r, left.b)), fire_lost);
	return left + fire * AFTER_FIRE;
}

vec3 decode_direction(vec2 stored) {
	vec2 f = stored * 2.0 - 1.0;
	vec3 d = vec3(f.x, 1.0 - abs(f.x) - abs(f.y), f.y);
	float below = max(-d.y, 0.0);
	d.x += d.x >= 0.0 ? -below : below;
	d.z += d.z >= 0.0 ? -below : below;
	return normalize(d);
}

/// Of a sum of directions that may cancel each other: a single invalid pixel would spread
/// over the screen with the glow.
vec3 safe_normalize(vec3 v, vec3 otherwise) {
	float size = dot(v, v);
	return size > 1e-6 ? v * inversesqrt(size) : otherwise;
}

/// What a ray from a point of the room sees, blurred.
vec3 reflection(vec3 from, vec3 ray, float blur) {
#ifdef CHEAP
	vec3 seen = ray;
#else
	// Where it leaves the cylinder of the room.
	float a = max(dot(ray.xz, ray.xz), 1e-4);
	float b = dot(from.xz, ray.xz);
	float side = (-b + sqrt(max(b * b - a * (dot(from.xz, from.xz) - room_size.x * room_size.x), 0.0))) / a;
	float flat_end = ((ray.y > 0.0 ? room_size.y : 0.0) - from.y) / (abs(ray.y) < 1e-3 ? 1e-3 : ray.y);
	vec3 seen = normalize(from + ray * min(side, max(flat_end, 0.5)) - surroundings_eye);
#endif
	vec2 uv = vec2(atan(seen.x, -seen.z) / TAU + 0.5, acos(clamp(seen.y, -1.0, 1.0)) / PI);
#ifdef DAY
	// Most of the time only one of them is read.
	vec3 found = vec3(0.0);
	if (day < 1.0) {
		found = textureLod(surroundings, uv, blur * SURROUNDINGS_LODS).rgb * (1.0 - day);
	}
	if (day > 0.0) {
		found += textureLod(surroundings_day, uv, blur * SURROUNDINGS_LODS).rgb * day;
	}
#else
	vec3 found = textureLod(surroundings, uv, blur * SURROUNDINGS_LODS).rgb;
#endif
	// Never so bright that it burns the floor, but with its color.
	found = without_fire(found);
	return found * min(1.0, MAX_REFLECTION / max(max(found.r, found.g), max(found.b, 0.001)));
}

/// The baked light on a surface. one_sided goes from 0, from everywhere, to 1.
vec3 baked(vec3 light, vec3 direction, float one_sided, vec3 plain_normal, vec3 normal, vec3 view,
		vec3 from, vec3 albedo, vec3 orm) {
	// The relief faces the main light more or less than the plain surface does.
	float k = one_sided * 0.9;
	float relief = (1.0 + k * (dot(normal, direction) * 2.0 - 1.0))
			/ max(1.0 + k * (dot(plain_normal, direction) * 2.0 - 1.0), 0.25);
	vec3 arriving = light * clamp(relief, 0.0, 2.5) * light_energy + fill_light * (0.7 + 0.3 * normal.y);
	vec3 f0 = mix(vec3(0.04), albedo, orm.b);
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	vec3 fresnel = f0 + (max(vec3(1.0 - orm.g), f0) - f0) * pow(1.0 - facing, 5.0);
	// Dark corners do not reflect the bright room.
	float open = clamp(dot(arriving, vec3(0.4)) * 2.5, 0.0, 1.0);
	vec3 mirrored = reflection(from, reflect(-view, normal), sqrt(orm.g)) * open * reflection_energy * mirror;
	// Walls and ceilings are lifted, metal too, so that the room is not dark. The floor is bright enough.
	vec3 lifted = fill_light * albedo * WALL_LIFT * (1.0 - max(plain_normal.y, 0.0));
	return (arriving * albedo * (1.0 - orm.b * METAL_DARKNESS) + lifted) * orm.r + mirrored * fresnel * orm.r;
}

#ifdef FLOOR
uniform sampler2D floor_light : filter_linear, repeat_disable;
uniform sampler2D floor_flow : filter_linear, repeat_disable;
/// Half of the side of the square that the textures cover.
uniform float floor_half = 36.0;
/// A floor that somebody polishes, from 0 to 1: over its own shine, a clear one, that shows the room upside down.
uniform float polish = 0.0;
/// A ball of light inside the room, its radius and its color: a panorama puts it in another place.
uniform vec4 ball = vec4(0.0, 10.0, 0.0, 1.0);
uniform vec3 ball_light = vec3(0.0);

/// The clear layer on it. rough: how matt the floor is there, around 0.5.
vec3 polished(vec3 from, vec3 view, vec3 normal, float rough) {
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	float shine = polish * (0.06 + 0.42 * pow(1.0 - facing, 3.0)) * clamp(1.6 - rough * 1.4, 0.15, 1.0);
	vec3 ray = reflect(-view, normal);
	vec3 seen = min(reflection(from, ray, 0.16 + 0.2 * rough), vec3(1.6)) * reflection_energy;
	// Without the fire, what is left of it in the panorama would be the brightest thing of the room.
	seen *= 1.0 - 0.65 * fire_lost;
	// How near the ray goes to the ball. It is longer than it is wide, as on any floor that is not a mirror.
	vec3 path = ball.xyz - from;
	vec3 side = normalize(vec3(-path.z, 0.001, path.x));
	vec3 miss = path - ray * dot(path, ray);
	float across = dot(miss, side);
	float upright = length(miss - side * across);
	float off = length(vec2(across, upright * 0.62)) / ball.w;
	float hit = smoothstep(1.25, 0.55, off) + 0.22 * smoothstep(3.4, 0.8, off);
	return (seen + ball_light * hit * (1.0 - fire_lost) * light_energy) * shine;
}
#else
varying vec3 light_direction;
#endif

varying vec3 world_position;
#ifndef CHEAP
/// Where the wear is laid: on the part itself, so that it goes with the ones that move.
varying vec3 own_position;
varying vec3 own_normal;
#endif

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifndef CHEAP
	own_position = VERTEX;
	own_normal = NORMAL;
#endif
#ifndef FLOOR
	light_direction = decode_direction(UV2);
#ifdef DAY
	ivec2 packed = ivec2(CUSTOM0.xy + 0.5);
	int painted = (packed.y >> 16) & 15;
	coat = painted > 0 ? paints[painted] : vec3(1.0);
	if (day > 0.0) {
		vec4 color = vec4(vec3(ivec3(packed.x & 255, (packed.x >> 8) & 255, (packed.x >> 16) & 255)) / 255.0, float((packed.y >> 20) & 15) / 15.0);
		vec3 way = decode_direction(vec2(ivec2(packed.y & 255, (packed.y >> 8) & 255)) / 255.0);
		// Its light is added up as such, not as it is kept.
		COLOR.rgb = pow(mix(pow(COLOR.rgb, vec3(LIGHT_GAMMA)), pow(color.rgb, vec3(LIGHT_GAMMA)), day), vec3(1.0 / LIGHT_GAMMA));
		COLOR.a = mix(COLOR.a, color.a, day);
		light_direction = mix(light_direction, way, day);
	}
#endif
#endif
}

void fragment() {
	vec3 albedo = texture(albedo_map, UV BLUR).rgb * tint;
#if defined(DAY) && !defined(FLOOR)
	albedo *= coat;
#endif
	albedo = mix(albedo, vec3(dot(albedo, vec3(0.2126, 0.7152, 0.0722))), faded);
	vec3 orm = texture(orm_map, UV BLUR).rgb * vec3(1.0, roughness, metallic);
	vec3 normal = NORMAL;
#ifndef CHEAP
	vec3 bump = texture(normal_map, UV BLUR).rgb * 2.0 - 1.0;
	bump.xy *= normal_scale;
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	normal = safe_normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z, VIEW);
#endif
	mat3 to_world = mat3(INV_VIEW_MATRIX);
#ifndef CHEAP
	vec3 relief = vec3(0.0);
	if (is_worn) {
		relief = use(albedo, orm, bump, own_position, normalize(own_normal), -VERTEX.z, dot(NORMAL, VIEW));
	}
#ifdef RICH
	normal = safe_normalize(normal + (relief * to_world) * WEAR_RELIEF, VIEW);
#endif
#endif
#ifdef FLOOR
	vec2 place = world_position.xz / (floor_half * 2.0) + 0.5;
#ifdef DAY
	vec3 light = vec3(0.0);
	vec3 flow = vec3(0.0);
	if (day < 1.0) {
		light = decode_light(textureLod(floor_light, place, 0.0).rgb) * (1.0 - day);
		flow = (textureLod(floor_flow, place, 0.0).rgb * 2.0 - 1.0) * (1.0 - day);
	}
	if (day > 0.0) {
		light += decode_light(textureLod(floor_light_day, place, 0.0).rgb) * day;
		flow += (textureLod(floor_flow_day, place, 0.0).rgb * 2.0 - 1.0) * day;
	}
#else
	vec3 light = decode_light(texture(floor_light, place).rgb);
	vec3 flow = texture(floor_flow, place).rgb * 2.0 - 1.0;
#endif
	float one_sided = length(flow);
	flow /= max(one_sided, 0.01);
	vec3 plain = vec3(0.0, 1.0, 0.0);
#else
	vec3 light = decode_light(COLOR.rgb);
	vec3 flow = safe_normalize(light_direction, vec3(0.0, 1.0, 0.0));
	float one_sided = COLOR.a;
	vec3 plain = to_world * NORMAL;
#endif
	vec3 glow = vec3(0.0);
	if (emission_energy > 0.0) {
		glow = texture(emission_map, UV).rgb * emission_energy * lamp_energy;
#ifdef DAY
		glow *= mix(1.0, day_lamps, day);
#endif
#ifdef RICH
		if (powered > 0.0) {
			float pulse = fract(length(world_position) / PULSE - TIME * PULSE_RATE);
			pulse = pulse * pulse * pulse * smoothstep(1.0, 0.94, pulse);
			// Whiter too: a cyan that is only brighter turns green.
			glow = mix(glow, vec3(max(glow.r, max(glow.g, glow.b))), powered * (0.08 + 0.3 * pulse)) * (1.0 + powered * 0.7 * pulse);
		}
#endif
		// The orange lamps take their light from there.
		glow *= 1.0 - fire_lost * smoothstep(0.1, 0.4, (glow.r - glow.b) / max(glow.r, 0.001));
	}
	ALBEDO = albedo;
#if defined(DAY) && defined(FLOOR)
	// The key light, which throws the shadows of what moves, does not reach where the sun does not.
	ALBEDO *= mix(LEAST_KEY, 1.0, smoothstep(0.15, 0.6, max(light.r, light.g)));
#endif
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	AO = orm.r;
	EMISSION = glow + baked(without_fire(light), flow, one_sided, plain, to_world * normal, to_world * VIEW,
			world_position, albedo, orm);
#if defined(FLOOR) && !defined(CHEAP)
	if (polish > 0.0) {
		// Smoother than the floor under it.
		EMISSION += polished(world_position, to_world * VIEW, to_world * safe_normalize(mix(NORMAL, normal, 0.35), VIEW), orm.g) * orm.r;
	}
#endif
	NORMAL = normal;
}
