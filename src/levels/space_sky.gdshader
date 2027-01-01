shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
/// What there is outside: the black hole, with its disc of hot gas, and the stars.
///
/// It is painted on the panes of the windows, or on a dome, but as far away as the screen
/// allows: anything outside can be in front of it. The light that passes near the hole
/// bends. Its path is flat, so where it meets the disc depends only on two numbers, and
/// SpaceSky brings the answers in a small texture: here it costs one look for each of the
/// two times that a ray can cross the disc.

/// For a ray at a distance (across) and after turning an angle (down) around the hole,
/// the inverse of how far from it it is.
uniform sampler2D paths : filter_linear, repeat_disable;
uniform sampler2D gas : filter_linear_mipmap, repeat_enable;
/// Where the hole is, and the axis of its disc.
uniform vec3 hole = vec3(0.0, 0.0, -1.0);
uniform vec3 axis = vec3(0.0, 1.0, 0.0);
/// Angle that the radius of the hole takes, in radians. Everything else is in this unit.
uniform float hole_size = 0.036;
uniform float brightness = 1.0;
/// Of the empty sky, of its clouds and of the wisps in them.
uniform vec3 night = vec3(0.007, 0.015, 0.045);
uniform vec3 cloud = vec3(0.022, 0.1, 0.2);
uniform vec3 wisp = vec3(0.24, 0.045, 0.22);

const float MAX_ACROSS = 24.0;
const float MAX_TURN = 2.0 * PI;
const float DISC_INNER = 2.7;
const float DISC_OUTER = 12.5;
/// Of a ray that turns around the hole and comes back.
const float SHADOW = 2.6;
const vec3 HOT = vec3(1.0, 0.86, 0.66);
const vec3 WARM = vec3(1.0, 0.56, 0.2);

varying vec3 ray;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ray = place - CAMERA_POSITION_WORLD;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
	// Depth is reversed: 0 is the farthest.
	POSITION.z = POSITION.w * 1e-7;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 stars(vec3 d, float scale, float amount) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float dice = hash(cell);
	if (dice > amount) {
		return vec3(0.0);
	}
	vec3 at = cell + 0.3 + 0.4 * vec3(hash(cell + 7.0), hash(cell + 13.0), hash(cell + 29.0));
	float size = length(p - at) / 0.17;
	float light = dice / amount;
	return mix(vec3(1.0, 0.8, 0.6), vec3(0.7, 0.85, 1.0), light) * pow(max(1.0 - size, 0.0), 2.0) * (0.5 + 3.0 * light * light);
}

/// The gas where a ray crosses the disc: its light, and how much it covers.
vec4 disc(float distance_to_hole, vec3 way, vec3 out_x, vec3 out_y, vec3 to_eye) {
	float inside = smoothstep(DISC_INNER, DISC_INNER + 0.5, distance_to_hole)
			* (1.0 - smoothstep(DISC_OUTER * 0.45, DISC_OUTER, distance_to_hole));
	if (inside <= 0.0) {
		return vec4(0.0);
	}
	float turn = atan(dot(way, out_y), dot(way, out_x)) / TAU;
	float spiral = turn + log(distance_to_hole) * 0.35;
	float streaks = textureGrad(gas, vec2(spiral + TIME * 0.006, distance_to_hole * 0.21),
			vec2(0.002, 0.0), vec2(0.0, 0.01)).r;
	float rings = textureGrad(gas, vec2(spiral * 2.0 + TIME * 0.011, distance_to_hole * 0.55),
			vec2(0.002, 0.0), vec2(0.0, 0.02)).r;
	float dense = clamp(streaks * 1.5 + rings * 1.1 - 0.75, 0.03, 1.4);
	// What comes towards us is brighter and whiter than what goes away.
	float speed = sqrt(0.5 / (distance_to_hole - 1.0));
	vec3 going = cross(axis, way);
	float shift = sqrt(1.0 - 1.5 / distance_to_hole) / (1.0 - speed * dot(going, to_eye));
	float heat = pow(DISC_INNER / distance_to_hole, 1.1) * shift;
	vec3 color = mix(WARM, HOT, clamp(heat * 1.3 - 0.15, 0.0, 1.0));
	return vec4(color * dense * heat * shift * shift * 2.2, clamp(dense * 1.2, 0.0, 1.0)) * inside;
}

void fragment() {
	vec3 d = normalize(ray);
	vec3 to_eye = -hole;
	float ahead = dot(d, hole);
	vec3 aside = d - hole * ahead;
	float far = length(aside);
	vec3 side = aside / max(far, 1e-5);
	float across = atan(far, ahead) / hole_size;

	// The stars behind it, moved by the bend of the light.
	float bend = 2.0 * hole_size / max(across - 1.6, 0.4);
	vec3 seen = normalize(d - side * bend);
	float clouds = texture(gas, seen.xy * 0.55 + seen.z * 0.2).r;
	float wisps = texture(gas, seen.zy * 1.3 + clouds * 0.15).r;
	// Clouds with a body, and clear night between them: a veil all over it would only be grey.
	float body = smoothstep(0.32, 0.85, clouds);
	float thread = smoothstep(0.4, 0.9, wisps);
	vec3 color = mix(night, cloud, body) + wisp * thread * body;
	color += stars(seen, 90.0, 0.22) + stars(seen, 32.0, 0.07) * 2.0;
	// Nothing comes from the hole itself.
	float outside = smoothstep(SHADOW - 0.12, SHADOW + 0.12, across);
	color *= outside;

	if (across < MAX_ACROSS && ahead > 0.0) {
		vec3 out_y = normalize(cross(axis, to_eye));
		vec3 out_x = cross(out_y, axis);
		// The angle from us, around the hole, where this ray crosses the plane of the disc.
		float turned = atan(dot(axis, to_eye), -dot(axis, side));
		turned = turned < 0.0 ? turned + PI : turned;
		float column = across / MAX_ACROSS;
		vec2 closeness = vec2(texture(paths, vec2(column, turned / MAX_TURN)).r,
				texture(paths, vec2(column, (turned + PI) / MAX_TURN)).r);
		vec3 way = cos(turned) * to_eye + sin(turned) * side;
		if (closeness.y > 0.0) {
			vec4 behind = disc(1.0 / max(closeness.y, 0.01), -way, out_x, out_y, to_eye);
			color = color * (1.0 - behind.a) + behind.rgb;
		}
		// The light that has turned around it several times.
		color += HOT * exp(-pow((across - SHADOW - 0.05) * 9.0, 2.0)) * 1.6;
		if (closeness.x > 0.0) {
			vec4 before = disc(1.0 / max(closeness.x, 0.01), way, out_x, out_y, to_eye);
			color = color * (1.0 - before.a) + before.rgb;
		}
		// Its glow in the thin gas around.
		color += WARM * 0.055 * pow(max(1.0 - across / MAX_ACROSS, 0.0), 3.0) * outside;
	}
	ALBEDO = color * brightness;
}
