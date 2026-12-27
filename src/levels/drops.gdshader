shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// What water leaves on the stones, each one an item of a MultiMesh flat on the floor: the pale ring of a drop that dried
/// long ago, or one that has just fallen, which is dark and dries. Custom data: when it fell, and a number of its own.

uniform bool is_fresh = false;
uniform vec3 color : source_color = vec3(0.86, 0.87, 0.84);
uniform float strength = 0.34;
/// Of the level, in seconds, and how long a fresh one lasts.
uniform float clock = 0.0;
const float DRY = 22.0;

varying float own;
varying float left;

void vertex() {
	own = INSTANCE_CUSTOM.y;
	left = is_fresh ? smoothstep(0.0, 0.12, clock - INSTANCE_CUSTOM.x) * (1.0 - smoothstep(DRY * 0.35, DRY, clock - INSTANCE_CUSTOM.x)) : 1.0;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float turn = atan(at.y, at.x);
	// No drop is round, and none is like another.
	float r = length(at) * (1.0 + 0.09 * sin(turn * 2.0 + own * 6.0) + 0.05 * sin(turn * 5.0 + own * 17.0) + 0.025 * sin(turn * 11.0 + own * 31.0));
	float soft = max(fwidth(r) * 1.5, 0.03);
	float inside = 1.0 - smoothstep(0.80 - soft, 0.80 + soft, r);
	// The salt stays at the edge, and a fainter one further in.
	float ring = inside * (0.20 + 0.80 * smoothstep(0.52, 0.78, r) + 0.30 * smoothstep(0.06, 0.0, abs(r - 0.42)));
	ALBEDO = color;
	ALPHA = clamp(is_fresh ? inside : ring, 0.0, 1.0) * strength * left;
}
