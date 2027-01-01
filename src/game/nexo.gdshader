shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The body of Nexo. All of it is a single draw: its fins and its tail move here, and its eye is drawn here over its face, so that
// it can look, blink and smile. See NexoModel and tools/blender/things/nexo.py. Its textures are as those of vega.gdshader.

/// Where its left fin turns, and its tail: the same as in nexo.py.
const vec3 FIN = vec3(0.112, 0.022, -0.020);
const vec3 TAIL = vec3(0.0, -0.030, -0.098);
const float TAIL_LENGTH = 0.13;
const float FINS = 1.0;
/// The middle of its face and how large it is.
const vec2 FACE_AT = vec2(0.0, 0.002);
const float FACE_RADIUS = 0.0785;
/// Of its lights, the order of its face.
const float FACE = 2.0;
const float SPILL = 0.55;
const float EDGE = 0.4;
/// How far from the middle of its face the eye goes, of its size.
const float REACH = 0.34;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
/// 0 in low quality. See vega.gdshader.
global uniform float wear_near;
uniform vec3 mood_color : source_color = vec3(0.1, 0.78, 1.0);
uniform float energy = 1.0;
/// How raised the left fin and the right one are, and how far back both, in radians.
uniform vec3 fins = vec3(0.0);
/// How much its tail bends to a side and up, in radians.
uniform vec2 tail = vec2(0.0);
/// Where the eye looks, from -1 to 1: to its left and up.
uniform vec2 gaze = vec2(0.0);
/// The eye: its size, of the face; how much of it the lid leaves; how open it is; how much it smiles, and how it leans.
uniform float eye = 0.6;
uniform float lid = 1.0;
uniform float open = 1.0;
uniform float smile = 0.0;
uniform float slant = 0.0;

varying vec3 place;

vec2 spin(vec2 at, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(at.x * c - at.y * s, at.x * s + at.y * c);
}

/// A direction of the limb, once it has moved. way: for the fins, 1 on its left and -1 on its right.
vec3 moved(vec3 at, float limb, float way, float along) {
	if (limb < FINS + 0.5) {
		at.xy = spin(at.xy, way * (way > 0.0 ? fins.x : fins.y));
		at.xz = spin(at.xz, -way * fins.z);
	} else {
		at.yz = spin(at.yz, tail.y * along);
		at.xz = spin(at.xz, tail.x * along);
	}
	return at;
}

void vertex() {
	place = CUSTOM0.xyz;
	float limb = CUSTOM0.w;
	if (limb > 0.5) {
		float way = sign(place.x);
		float along = clamp((TAIL.z - place.z) / TAIL_LENGTH, 0.0, 1.0);
		vec3 root = limb < FINS + 0.5 ? FIN * vec3(way, 1.0, 1.0) : TAIL;
		VERTEX = root + moved(VERTEX - root, limb, way, along);
		NORMAL = moved(NORMAL, limb, way, along);
		TANGENT = moved(TANGENT, limb, way, along);
		BINORMAL = moved(BINORMAL, limb, way, along);
	}
}

/// What the eye shines at this point of its face.
vec3 look(vec3 color) {
	vec2 at = spin((place.xy - FACE_AT) / FACE_RADIUS - gaze * REACH, slant);
	at.y /= max(open, 0.1);
	float away = length(at);
	float out_of_it = away - eye;
	// The lid comes down, and a cheek goes up as it smiles.
	out_of_it = max(out_of_it, at.y - (lid * 2.0 - 1.0) * eye);
	out_of_it = max(out_of_it, eye * smile - length(at + vec2(0.0, eye * 0.72)));
	float soft = max(fwidth(out_of_it), 0.001);
	float lit = 1.0 - smoothstep(-soft, soft, out_of_it);
	float pupil = smoothstep(0.0, eye * 0.16, away - eye * 0.30);
	float glint = 1.0 - smoothstep(eye * 0.13, eye * 0.13 + soft, length(at - vec2(-0.36, 0.38) * eye));
	return color * (lit * mix(0.06, 1.0, max(pupil, smile)) + 0.16 * exp(-6.0 * max(out_of_it, 0.0))) + vec3(glint * lit * (1.0 - smile));
}

void fragment() {
	float is_lamp = step(0.5, UV2.x);
	vec4 painted = texture(albedo_map, UV);
	vec3 orm = mix(texture(orm_map, UV).rgb, vec3(1.0, 0.18, 0.0), is_lamp);
	vec3 albedo = mix(painted.rgb, vec3(0.01, 0.014, 0.025), is_lamp);
	float shade = orm.r;
	albedo *= mix(0.72, 1.0, shade);
	vec3 color = mood_color * energy;
	float turned_away = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = clamp(dot(NORMAL, VIEW_MATRIX[1].xyz) * 0.6 + 0.4, 0.0, 1.0);
	vec3 shines = albedo * (turned_away * turned_away * turned_away * up * shade * EDGE);
	if (UV2.y > FACE) {
		shines += look(color * 1.7);
	} else {
		shines += color * mix((albedo + 0.03) * painted.a * painted.a * SPILL, vec3(UV2.x * 0.65), is_lamp);
	}
	EMISSION = shines;
	ALBEDO = albedo;
	METALLIC = orm.b;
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
