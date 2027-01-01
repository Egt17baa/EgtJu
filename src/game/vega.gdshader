shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The body of VEGA-7. Its lines tell its health: the order of each one is the health from which it is lit, so
// they go out from the feet up, and the ring on its back empties as a clock. See PlayerModel. Its small detail is in textures,
// that tools/blender bakes; its lights are not in them, but what falls of them around is: the alpha of albedo_map.

const float ALWAYS = 1.25;
const float EYES = 2.0;
const float EYES_MIDDLE = 2.5;
/// Of what its lines light around them.
const float SPILL = 0.55;
/// How much its upper edges catch the light: far from the camera it is what draws it over the floor.
const float EDGE = 0.9;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
/// From how near there is wear to see: none in low quality, where its smallest relief is not worth its price either.
global uniform float wear_near;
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

void fragment() {
	float is_lamp = step(0.5, UV2.x);
	vec4 painted = texture(albedo_map, UV);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.4, 0.0), is_lamp);
	vec3 albedo = mix(painted.rgb, vec3(0.01), is_lamp);
	float shade = orm.r;
	albedo *= mix(0.72, 1.0, shade);
	float order = UV2.y;
	// Few are left: they shine more.
	vec3 color = mix(line_color, low_color * 1.6, need);
	float lit = mix(0.05, 1.0, 1.0 - smoothstep(health - 0.015, health + 0.015, order - 0.01));
	if (order > EYES) {
		color = line_color;
		lit = mix(eyes, 1.0 - smoothstep(eyes * 0.4 - 0.05, eyes * 0.4 + 0.02, abs(order - EYES_MIDDLE)), is_lamp);
	} else if (order > ALWAYS) {
		lit = 1.0;
	}
	vec3 falls = (albedo + 0.03) * painted.a * painted.a * SPILL;
	float turned_away = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = clamp(dot(NORMAL, VIEW_MATRIX[1].xyz) * 0.6 + 0.4, 0.0, 1.0);
	vec3 rim = albedo * (turned_away * turned_away * turned_away * up * shade * EDGE);
	EMISSION = color * lit * power * mix(falls, vec3(UV2.x), is_lamp) + rim + hurt_color * shine;
	ALBEDO = mix(albedo, hurt_color, burn * 0.9);
	METALLIC = orm.b * (1.0 - burn * 0.8);
	ROUGHNESS = orm.g;
	SPECULAR = 0.55;
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	if (wear_near > 0.0) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	}
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
}
