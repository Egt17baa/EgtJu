shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
/// The screens of the vault of the plaza, which make a sky: a sunset, or a morning. What they show is painted on them, so
/// it goes with them when one walks. UV: on the vault, in metres. Its colors are the ones of tools/assetlib/plaza.py.

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float day = 0.0;
uniform float energy = 0.76;
/// Towards the sun of each hour, of length one.
uniform vec3 sun_first;
uniform vec3 sun_second;
uniform vec3 eye = vec3(0.0, 1.6, 0.0);
uniform vec3 low_first : source_color = vec3(1.0, 0.60, 0.40);
uniform vec3 middle_first : source_color = vec3(0.90, 0.52, 0.62);
uniform vec3 high_first : source_color = vec3(0.42, 0.40, 0.72);
uniform vec3 low_second : source_color = vec3(0.70, 0.88, 1.0);
uniform vec3 middle_second : source_color = vec3(0.34, 0.64, 0.97);
uniform vec3 high_second : source_color = vec3(0.12, 0.38, 0.84);

/// Of a screen, in metres.
const vec2 SCREEN = vec2(3.125, 2.5);

varying vec3 place;

vec3 sky(vec3 way, vec3 low, vec3 middle, vec3 high) {
	float t = clamp(way.y, 0.0, 1.0);
	return mix(mix(low, middle, smoothstep(0.0, 0.35, t)), high, smoothstep(0.2, 0.95, t));
}

/// How high the hills are, seen towards there: far and near.
float hills(float turn, float seed, float size) {
	return size * (0.5 + 0.28 * sin(turn * 3.0 + seed) + 0.16 * sin(turn * 7.0 + seed * 2.3) + 0.06 * sin(turn * 17.0 + seed * 5.1));
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(place - eye);
	vec3 sun_way = normalize(mix(sun_first, sun_second, day));
	vec3 color = mix(sky(way, low_first, middle_first, high_first), sky(way, low_second, middle_second, high_second), day);
	float facing = max(dot(way, sun_way), 0.0);
	vec3 sun = mix(vec3(1.0, 0.55, 0.25), vec3(1.0, 0.93, 0.78), day);
	color += sun * (0.55 * pow(facing, 7.0) + 0.7 * pow(facing, 60.0));
	// Clouds, flat over the plaza and long towards the horizon.
	vec2 far = way.xz / (max(way.y, 0.0) + 0.16);
	float slow = TIME * 0.0016;
	float wide = texture(clouds, far * 0.075 + vec2(slow, 0.0)).r;
	float fine = texture(clouds, far * vec2(0.21, 0.28) + vec2(slow * 2.0, 0.31)).r;
	float cloud = smoothstep(0.46 + 0.06 * day, 0.80, wide * 0.68 + fine * 0.36) * smoothstep(0.02, 0.16, way.y);
	vec3 lit = mix(mix(vec3(0.86, 0.46, 0.55), vec3(1.0, 0.70, 0.46), smoothstep(-0.4, 0.9, dot(way, sun_way))), vec3(1.0, 0.99, 0.97), day);
	vec3 shade = mix(vec3(0.50, 0.36, 0.60), vec3(0.72, 0.82, 0.95), day);
	color = mix(color, mix(shade, lit, smoothstep(0.35, 0.75, fine)) * (1.0 + 0.5 * pow(facing, 5.0)), cloud * mix(0.85, 0.72, day));
	color = mix(color, sun * 5.0, smoothstep(0.9984, 0.9990, dot(way, sun_way)) * (1.0 - cloud * 0.6));
	// Hills, that never were there.
	float turn = atan(way.x, -way.z);
	float far_hills = smoothstep(0.0, 0.004, hills(turn, 1.7, 0.16) - way.y);
	float near_hills = smoothstep(0.0, 0.004, hills(turn, 4.4, 0.095) - way.y);
	color = mix(color, mix(mix(low_first, vec3(0.52, 0.34, 0.52), 0.65), vec3(0.42, 0.60, 0.80), day), far_hills * 0.85);
	color = mix(color, mix(vec3(0.34, 0.24, 0.42), vec3(0.26, 0.47, 0.50), day), near_hills * 0.9);
	// The joints of the screens.
	vec2 at = UV / SCREEN;
	vec2 cell = floor(at);
	vec2 edge = abs(fract(at) - 0.5) * SCREEN;
	vec2 wide_edge = max(fwidth(UV), vec2(0.012));
	vec2 joint = smoothstep(SCREEN * 0.5 - 0.03 - wide_edge, SCREEN * 0.5 - 0.03, edge);
	color *= 1.0 - 0.30 * max(joint.x, joint.y) * clamp(0.03 / max(wide_edge.x, wide_edge.y), 0.0, 1.0);
	float own = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	color *= 0.975 + 0.05 * own;
	ALBEDO = color * energy;
}
