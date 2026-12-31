shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The glove of the vortex. It opens its petals here, so that all of it is a single draw, and lights the line of each
// one from its hinge to its tip, one petal after another. See Gauntlet and tools/blender/things/glove.py. It shares the
// textures of its robot: see vega.gdshader.

const float PETALS = 5.0;
/// Where a petal turns: how far from the arm, and along it.
const vec2 HINGE = vec2(0.1975, 0.424);
/// The orders of its lights: under the first, what is always lit; over the second, the coils.
const float ALWAYS = -0.5;
const float COILS = 9.5;
/// Of a line that is not lit.
const float ASLEEP = 0.07;
/// Of what its lights light around them.
const float SPILL = 0.5;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;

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

/// Where a direction points once the petal has turned.
vec3 turned(vec3 way, vec3 out_way, vec2 turn) {
	vec2 flat_way = vec2(dot(way, out_way), way.y);
	float moved = flat_way.x * turn.x - flat_way.y * turn.y;
	return vec3(0.0, flat_way.x * turn.y + flat_way.y * turn.x - way.y, 0.0) + way + out_way * (moved - flat_way.x);
}

void vertex() {
	if (CUSTOM0.w > 0.5) {
		float around = (CUSTOM0.w - 1.0) * TAU / PETALS;
		vec3 out_way = vec3(cos(around), 0.0, -sin(around));
		vec2 turn = vec2(cos(angle), sin(angle));
		vec3 hinge = out_way * HINGE.x + vec3(0.0, HINGE.y, 0.0);
		VERTEX = hinge + turned(VERTEX - hinge, out_way, turn);
		NORMAL = turned(NORMAL, out_way, turn);
		TANGENT = turned(TANGENT, out_way, turn);
		BINORMAL = turned(BINORMAL, out_way, turn);
	}
}

void fragment() {
	float is_lamp = step(0.5, UV2.x);
	vec4 painted = texture(albedo_map, UV);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.4, 0.0), is_lamp);
	vec3 albedo = mix(painted.rgb, vec3(0.01), is_lamp);
	float shade = orm.r;
	albedo *= mix(0.72, 1.0, shade);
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
		// Its enamel is not blue any more.
		albedo *= 1.0 - taken * 0.8 * step(0.01, UV2.x);
	}
	vec3 falls = (albedo + 0.03) * painted.a * painted.a * SPILL;
	// The enamel shines through its own color: what is on it is still seen.
	EMISSION = color * lit * mix(UV2.x * painted.b * 1.5 * shade + falls, vec3(UV2.x), is_lamp);
	ALBEDO = albedo;
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	SPECULAR = 0.55;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - is_lamp;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
}
