shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// What stays on a surface: a burn, black with ragged edges and red-hot at first, or a pool of
// oil that spreads and shines. Each one is an item of a Swarm, flat on X and Z; its Y tells
// its time. In the custom data: how much of it is oil, its heat, and the color of the heat.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;

varying vec4 about;
varying float age;
varying float left;
varying float turn;

void vertex() {
	vec3 time = MODEL_MATRIX[1].xyz;
	// Whatever the engine did with the matrix, only two of its columns are a place.
	vec3 normal = normalize(cross(MODEL_MATRIX[2].xyz, MODEL_MATRIX[0].xyz));
	about = INSTANCE_CUSTOM;
	age = max(clock - time.x, 0.0);
	left = 1.0 - smoothstep(time.y - 2.0, time.y, clock);
	turn = time.z;
	float spread = mix(1.0, 0.35 + 0.65 * (1.0 - exp(-age * 1.6)), about.r);
	vec2 at = (UV * 2.0 - 1.0) * spread;
	VERTEX = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * at.x + MODEL_MATRIX[2].xyz * at.y;
	NORMAL = normal;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float rough = texture(noise, at * 0.35 + turn).r;
	float r = length(at) + (rough - 0.5) * 0.55;
	float limit = 1.0 - smoothstep(0.85, 1.0, length(at));
	float burnt = 1.0 - smoothstep(0.3, 0.85, r);
	float heat = about.g * exp(-age * 5.0);
	float ember = smoothstep(0.2, 0.5, r) * (1.0 - smoothstep(0.5, 0.75, r)) * heat;
	// The oil has an edge; the soot does not.
	float pool = 1.0 - smoothstep(0.6, 0.66, r);
	vec3 glow = mix(vec3(1.0, 0.72, 0.28), vec3(1.0, 0.2, 0.02), about.b);
	ALBEDO = vec3(0.012, 0.01, 0.01) * (1.0 - ember);
	EMISSION = glow * 0.9 * ember;
	ROUGHNESS = mix(1.0, 0.1, about.r);
	SPECULAR = mix(0.1, 0.4, about.r);
	ALPHA = mix(max(burnt * 0.8, ember), pool * 0.9, about.r) * left * limit;
}
