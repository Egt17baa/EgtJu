shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Dark smoke of oil that burns. Each puff is an item of a Swarm: its first column is its
// speed and its third its size, how dark it is and how much of it there is.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;

varying float progress;
varying float seed;
varying float dark;
varying float amount;

void vertex() {
	vec3 about = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	float t = max(clock - about.x, 0.0);
	seed = about.z;
	progress = clamp(t / max(about.y - about.x, 0.01), 0.0, 1.0);
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - exp(-2.0 * t)) / 2.0;
	at.y += 0.75 * t;
	at.xz += vec2(sin(t * 1.3 + seed * 6.0), cos(t * 1.1 + seed * 9.0)) * 0.12 * t;
	float size = more.x * (0.35 + 1.25 * sqrt(progress)) * step(clock, about.y);
	float angle = seed * 6.28 + t * (seed - 0.5) * 1.6;
	vec2 corner = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xy * 2.0;
	vec4 center = VIEW_MATRIX * vec4(at, 1.0);
	VERTEX = center.xyz + vec3(corner * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	dark = more.y;
	// It never covers the view of the camera that goes into it.
	amount = more.z * smoothstep(1.2, 3.5, -center.z);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float cloud = texture(noise, UV * 0.45 + seed * 7.0).r;
	float body = 1.0 - smoothstep(0.15, 1.0, length(at) + (cloud - 0.5) * 0.9);
	float life = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.35, 1.0, progress));
	ALBEDO = mix(vec3(0.16, 0.165, 0.18), vec3(0.018, 0.017, 0.018), dark) * (0.7 + 0.6 * cloud);
	ALPHA = body * life * amount;
}
