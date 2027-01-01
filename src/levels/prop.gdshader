shader_type spatial;
// What stands in a room and can move, made with tools/blender: its textures, and what shines by itself, that is what has UV2.x
// over 0.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform vec3 lamp_color : source_color = vec3(0.1, 0.78, 1.0);

const float LAMP = 1.3;
/// Of the light of its lamps on what is around them.
const float SPILL = 1.0;

varying flat float lamp;

void vertex() {
	lamp = UV2.x;
}

void fragment() {
	vec4 painted = texture(albedo_map, UV);
	vec3 orm = texture(orm_map, UV).rgb;
	float is_lamp = step(0.01, lamp);
	ALBEDO = painted.rgb * (1.0 - is_lamp);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	EMISSION = lamp_color * mix((painted.rgb + 0.03) * painted.a * painted.a * SPILL, vec3(LAMP), is_lamp);
}
