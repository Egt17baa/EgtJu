shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
/// Leaves and flowers: cards cut out of a sheet of four by four sprigs (tools/assetlib/village.py). Their light is baked in
/// their vertices, as in room.gdshaderinc, with their normals round as the whole plant: the lights of the scene do not
/// reach them.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 fill_light : source_color = vec3(0.0);
uniform float light_energy = 1.0;
/// Which of its two lights the level has, from 0 to 1.
uniform float day = 0.0;
/// How far the tip of a sprig goes with the air, in metres.
uniform float sway = 0.035;

const float LIGHT_RANGE = 6.0;
const float LIGHT_GAMMA = 2.2;
const float SHEET = 1024.0;
const float ROWS = 4.0;
/// Metres from the camera at which they start to vanish, so that it does not get into a bush.
const float FADE_NEAR = 0.5;
const float FADE_FAR = 1.7;
/// From afar the holes between the leaves would eat them.
const float KEEP = 0.28;

varying vec3 arriving;

void vertex() {
	vec3 light = pow(COLOR.rgb, vec3(LIGHT_GAMMA));
	if (day > 0.0) {
		int packed = int(CUSTOM0.x + 0.5);
		vec3 other = vec3(ivec3(packed & 255, (packed >> 8) & 255, (packed >> 16) & 255)) / 255.0;
		light = mix(light, pow(other, vec3(LIGHT_GAMMA)), day);
	}
	arriving = light * LIGHT_RANGE * light_energy + fill_light * (1.15 + 0.35 * NORMAL.y);
	float tip = 1.0 - fract(UV.y * ROWS);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 0.9 + at.x * 0.45 + at.z * 0.3) * 0.6 + sin(TIME * 2.1 + at.x * 1.7 - at.z * 1.3 + at.y) * 0.4;
	VERTEX += vec3(gust, 0.0, gust * 0.6) * tip * sway;
}

void fragment() {
	vec4 leaf = texture(albedo_map, UV);
	vec2 texel = UV * SHEET;
	float level = 0.5 * log2(max(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel))), 1.0));
	float hole = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (leaf.a * (1.0 + level * KEEP) < 0.5 || hole > smoothstep(FADE_NEAR, FADE_FAR, -VERTEX.z)) {
		discard;
	}
	// The light goes through them: those in the shade are greener, not gray.
	ALBEDO = leaf.rgb * arriving * 1.25;
}
