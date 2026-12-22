shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The floor of a level: its light is in a texture seen from above, with sharp shadows.

#include "res://src/levels/room.gdshaderinc"

uniform sampler2D floor_light : filter_linear, repeat_disable;
uniform sampler2D floor_flow : filter_linear, repeat_disable;
/// Half of the side of the square that the textures cover.
uniform float floor_half = 36.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 albedo = texture(albedo_map, UV).rgb * tint;
	vec3 orm = texture(orm_map, UV).rgb * vec3(1.0, roughness, metallic);
	vec3 bump = texture(normal_map, UV).rgb * 2.0 - 1.0;
	bump.xy *= normal_scale;
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	vec3 normal = safe_normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z, VIEW);
	mat3 to_world = mat3(INV_VIEW_MATRIX);
	vec2 place = world_position.xz / (floor_half * 2.0) + 0.5;
	vec3 flow = texture(floor_flow, place).rgb * 2.0 - 1.0;
	float one_sided = length(flow);
	ALBEDO = albedo;
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	AO = orm.r;
	NORMAL = normal;
	EMISSION = baked(decode_light(texture(floor_light, place).rgb), flow / max(one_sided, 0.01), one_sided,
			vec3(0.0, 1.0, 0.0), to_world * normal, to_world * VIEW, world_position, albedo, orm)
			+ texture(emission_map, UV).rgb * emission_energy * lamp_energy;
}
