shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// What stays on a surface: a burn, black with ragged edges and red-hot at first, or a pool of
// oil that spreads and shines. Each one is an item of a Swarm, flat on X and Z; its Y tells
// its time. In the custom data: how much of it is oil, its heat, and the color of the heat.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;

/// How fast the metal cools: a fifth of its heat is left after three seconds.
const float COOLING = 0.55;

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
	// The blast leaves rays of soot around a burn, and the oil some drops away from its pool.
	float rays = textureLod(noise, vec2(atan(at.y, at.x) * 0.95493, turn), 1.0).r;
	float limit = 1.0 - smoothstep(0.85, 1.0, length(at));
	float burnt = max(1.0 - smoothstep(0.3, 0.85, r), smoothstep(0.5, 0.75, rays) * 0.55 * (1.0 - smoothstep(0.45, 0.95, length(at))));
	// What an attack leaves goes out at once: a red that stays would be a warning of nothing. What the player leaves
	// cools slowly, from its edge, and the last of it is in its cracks.
	float heat = about.g * exp(-age * mix(COOLING, 5.0, about.b));
	float edge = smoothstep(0.2, 0.5, r) * (1.0 - smoothstep(0.5, 0.75, r));
	float cracks = (1.0 - smoothstep(0.02, 0.09, abs(rough - 0.5))) * burnt * (1.0 - about.b);
	float ember = clamp(max(edge * mix(heat * heat, heat, about.b), cracks * heat), 0.0, 1.0);
	// The oil has an edge; the soot does not.
	float pool = max(1.0 - smoothstep(0.6, 0.66, r), smoothstep(0.72, 0.76, texture(noise, at * 1.3 + turn).r));
	// White-hot, gold and amber, and never red but for what attacks: as the scrap.
	vec3 glow = mix(mix(vec3(1.0, 0.5, 0.1), vec3(1.0, 0.8, 0.42), heat), vec3(1.0, 0.2, 0.02), about.b);
	ALBEDO = vec3(0.012, 0.01, 0.01) * (1.0 - ember);
	EMISSION = glow * mix(1.5, 0.9, about.b) * ember;
	ROUGHNESS = mix(1.0, 0.1, about.r);
	SPECULAR = mix(0.1, 0.4, about.r);
	ALPHA = mix(max(burnt * 0.8, ember), pool * 0.9, about.r) * left * limit;
}
