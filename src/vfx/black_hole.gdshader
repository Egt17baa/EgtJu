shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// The black hole, drawn on a quad that faces the camera. Each pixel follows its ray
// of light while gravity bends it: that gives the shadow, the ring of light around
// it, the disc folded over the top and the bent background, all at once.
// Lengths are measured in radii of the event horizon.
// With little load it is a lens with a thin ring; the disc, its filaments and the jets of its poles come with it.
// Without DISTORTION it does not read the screen, and the background stays as is.
//VARIANT

const float EXTENT = 9.0;
// Impact parameter below which light falls in.
const float SHADOW = 2.6;
const float DISK_INNER = 2.3;

#ifdef DISTORTION
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform sampler2D noise : repeat_enable, filter_linear;
uniform int steps = 28;
uniform float radius = 0.2;
uniform float disk_outer = 6.0;
uniform float spin = 0.0;
// 0 calm, 1 about to burst.
uniform float heat = 0.0;
// How much of the load that it can hold it has, from 0 to 1.
uniform float charge = 0.0;
uniform vec3 disk_normal = vec3(0.0, 1.0, 0.0);
uniform vec3 inner_color : source_color = vec3(0.86, 0.9, 1.0);
uniform vec3 middle_color : source_color = vec3(0.62, 0.16, 1.0);
uniform vec3 outer_color : source_color = vec3(1.0, 0.08, 0.62);

varying flat vec3 center;

void vertex() {
	center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 forward = normalize(center);
	vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, forward);
	VERTEX = center + (right * VERTEX.x + up * VERTEX.y) * EXTENT * radius * 2.0;
}

vec4 disk(vec3 at, vec3 normal, vec3 side, vec3 ray) {
	float r = length(at);
	if (r < DISK_INNER || r > disk_outer) {
		return vec4(0.0);
	}
	float across = (r - DISK_INNER) / (disk_outer - DISK_INNER);
	vec3 front = cross(normal, side);
	float turn = atan(dot(at, front), dot(at, side)) / TAU;
	// Arms wound into a spiral, in two layers that turn at different speeds. The fine one is stretched into filaments.
	float arms = textureLod(noise, vec2(turn * 2.0 + log(r) * 0.55 + spin * 0.32, r * 0.17), 0.0).r;
	float threads = textureLod(noise, vec2(turn * 1.0 + log(r) * 0.8 + spin * 0.55, r * 1.15), 0.0).r;
	float gas = smoothstep(0.25, 0.8, arms * 0.55 + threads * 0.55);
	float filament = pow(1.0 - abs(threads * 2.0 - 1.0), 5.0);
	float edge = smoothstep(0.0, 0.05, across) * pow(1.0 - across, 1.3);
	vec3 color = mix(inner_color, middle_color, smoothstep(0.0, 0.24, across));
	color = mix(color, outer_color, smoothstep(0.35, 0.95, across));
	color = mix(color, vec3(1.0, 0.7, 0.95), heat * 0.5 * (1.0 - across));
	// The side that comes towards the camera shines more.
	float approach = dot(normalize(cross(normal, at)), -ray);
	float power = edge * (0.08 + gas * 1.1 + filament * 1.5) * (1.0 + approach * 0.7) * (0.35 + 0.65 * charge) * (1.0 + heat * 0.3);
	return vec4(color * power * mix(1.9, 1.15, across), clamp(edge * (0.15 + gas) * 1.6 * (0.35 + 0.65 * charge), 0.0, 0.96));
}

// What leaves by the poles: two thin beams, that end in nothing.
vec3 jets(vec3 eye, vec3 ray, vec3 normal) {
	vec3 across = cross(ray, normal);
	float miss = abs(dot(eye, across)) / max(length(across), 0.05);
	// Where the ray passes nearest to the axis, on the axis.
	float b = dot(ray, normal);
	float height = (dot(eye, normal) - b * dot(eye, ray)) / max(1.0 - b * b, 0.05);
	float far = abs(height);
	float wide = 0.16 + far * 0.05;
	float beam = exp(-miss * miss / (wide * wide)) + 0.22 * exp(-miss / (wide * 3.0));
	float knots = 0.65 + 0.35 * sin(far * 2.4 - spin * 9.0);
	return mix(inner_color, middle_color, smoothstep(1.5, 5.0, far)) * beam * knots
			* smoothstep(1.2, 2.6, far) * smoothstep(EXTENT * 0.92, 3.0, far);
}

void fragment() {
	vec3 ray = normalize(VERTEX);
	vec3 eye = -center / radius;
	float along = -dot(eye, ray);
	float miss = dot(eye, eye) - along * along;
	if (miss > EXTENT * EXTENT) {
		discard;
	}
	vec3 normal = normalize((VIEW_MATRIX * vec4(disk_normal, 0.0)).xyz);
	vec3 side = normalize(cross(normal, vec3(0.3, 0.1, 1.0)));
	vec3 at = eye + ray * (along - sqrt(EXTENT * EXTENT - miss));
	vec3 speed = ray;
	vec3 momentum = cross(at, speed);
	float bend = 1.5 * dot(momentum, momentum);
	float impact = length(momentum);

	vec3 light = vec3(0.0);
	float cover = 0.0;
	bool fell = false;
	for (int i = 0; i < steps; i++) {
		float r = length(at);
		if (r < 1.0) {
			fell = true;
			break;
		}
		if (r > EXTENT * 1.05 && dot(at, speed) > 0.0) {
			break;
		}
		float dt = r * (5.6 / float(steps));
		speed -= at * (bend / (r * r * r * r * r)) * dt;
		vec3 next = at + speed * dt;
		float above = dot(at, normal);
		float below = dot(next, normal);
		if (above * below < 0.0) {
			vec4 gas = disk(mix(at, next, above / (above - below)), normal, side, ray);
			light += gas.rgb * (1.0 - cover);
			cover += gas.a * (1.0 - cover);
		}
		at = next;
	}
	fell = fell || length(at) < 2.0;

	// The last orbit of light, right at the edge of the shadow.
	float past = impact - SHADOW;
	float ring = exp(-abs(past - 0.12) * 7.0) + 0.16 * exp(-past * 1.3) * step(0.0, past);
	light += mix(inner_color, middle_color, 0.3) * ring * (0.8 + 0.8 * charge + heat * 0.7) * (1.0 - cover);
	float blow = smoothstep(0.45, 1.0, charge);
	if (blow > 0.0 && !fell) {
		vec3 jet = jets(eye, ray, normal) * blow * (1.1 + heat * 0.5);
		light += jet;
		cover = clamp(cover + max(jet.r, jet.b) * 0.7, 0.0, 1.0);
	}

	float fade = 1.0 - smoothstep(0.34, 0.8, impact / EXTENT);
	if (fell) {
		cover = 1.0;
	} else {
#ifdef DISTORTION
		vec3 bent = normalize(mix(ray, normalize(speed), fade));
		vec3 back = vec3(0.02, 0.0, 0.06);
		if (bent.z < -0.15) {
			vec2 shift = (bent.xy / -bent.z - ray.xy / -ray.z)
					* vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * 0.5;
			back = textureLod(screen, clamp(SCREEN_UV + vec2(shift.x, -shift.y), 0.0, 1.0), 0.0).rgb;
		}
		// Light bent this much is stretched thin. With a load, less of it gets out from further.
		back *= mix(1.0, 0.45, smoothstep(5.0, SHADOW, impact)) * mix(1.0, 0.5, charge * smoothstep(7.0, 3.0, impact));
		light += back * (1.0 - cover) * fade;
		cover = max(cover, fade);
#else
		cover = max(cover, 0.75 * smoothstep(4.6, SHADOW, impact));
#endif
	}
	ALBEDO = light;
	ALPHA = cover;
}
