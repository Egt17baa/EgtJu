shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// Walls, machines and everything fixed: the light is in the vertices.

#include "res://src/levels/room.gdshaderinc"

varying vec3 world_position;
varying vec3 light_direction;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	light_direction = decode_direction(UV2);
}

void fragment() {
	vec3 albedo = texture(albedo_map, UV).rgb * tint;
	vec3 orm = texture(orm_map, UV).rgb * vec3(1.0, roughness, metallic);
	vec3 bump = texture(normal_map, UV).rgb * 2.0 - 1.0;
	bump.xy *= normal_scale;
	bump.z = sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.0));
	vec3 normal = safe_normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z, VIEW);
	mat3 to_world = mat3(INV_VIEW_MATRIX);
	ALBEDO = albedo;
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	AO = orm.r;
	NORMAL = normal;
	EMISSION = baked(decode_light(COLOR.rgb), safe_normalize(light_direction, vec3(0.0, 1.0, 0.0)), COLOR.a, to_world * NORMAL, to_world * normal,
			to_world * VIEW, world_position, albedo, orm) + texture(emission_map, UV).rgb * emission_energy * lamp_energy;
}
