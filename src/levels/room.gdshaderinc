// What the fixed parts of a level look like. Their light comes baked, from
// tools/import_assets.py, so it costs nothing to compute; the lights of the scene only
// add to it. The reflections come from a panorama of the room, seen from its center.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metallic = 0.5;
uniform float roughness = 1.0;
uniform float normal_scale = 1.0;
uniform float emission_energy = 0.0;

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

const float LIGHT_RANGE = 6.0;
const float LIGHT_GAMMA = 2.2;
/// Under 1, the metals keep some of their own color: they reflect only a panorama.
const float METAL_DARKNESS = 0.75;
const float MAX_REFLECTION = 4.0;
const float SURROUNDINGS_LODS = 6.0;

vec3 decode_light(vec3 stored) {
	return pow(stored, vec3(LIGHT_GAMMA)) * LIGHT_RANGE;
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
	// Where it leaves the cylinder of the room.
	float a = max(dot(ray.xz, ray.xz), 1e-4);
	float b = dot(from.xz, ray.xz);
	float side = (-b + sqrt(max(b * b - a * (dot(from.xz, from.xz) - room_size.x * room_size.x), 0.0))) / a;
	float flat_end = ((ray.y > 0.0 ? room_size.y : 0.0) - from.y) / (abs(ray.y) < 1e-3 ? 1e-3 : ray.y);
	vec3 seen = normalize(from + ray * min(side, max(flat_end, 0.5)) - surroundings_eye);
	vec2 uv = vec2(atan(seen.x, -seen.z) / TAU + 0.5, acos(clamp(seen.y, -1.0, 1.0)) / PI);
	vec3 found = textureLod(surroundings, uv, blur * SURROUNDINGS_LODS).rgb;
	// Never so bright that it burns the floor, but with its color.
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
	vec3 mirrored = reflection(from, reflect(-view, normal), sqrt(orm.g)) * open * reflection_energy;
	return arriving * albedo * (1.0 - orm.b * METAL_DARKNESS) * orm.r + mirrored * fresnel * orm.r;
}
