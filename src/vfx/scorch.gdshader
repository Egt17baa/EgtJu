shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A burn on a surface: black in the middle, with ragged edges, and embers around it.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// From 1, red-hot, to 0.
instance uniform float heat = 0.0;
instance uniform float left = 1.0;
instance uniform float turn = 0.0;
instance uniform vec3 color : source_color = vec3(1.0, 0.2, 0.02);

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float rough = texture(noise, at * 0.35 + turn).r;
	float r = length(at) + (rough - 0.5) * 0.55;
	float burnt = 1.0 - smoothstep(0.3, 0.85, r);
	float ember = smoothstep(0.2, 0.5, r) * (1.0 - smoothstep(0.5, 0.75, r)) * heat;
	ALBEDO = mix(vec3(0.012, 0.01, 0.01), color * 0.9, ember);
	ALPHA = max(burnt * 0.8, ember) * left * (1.0 - smoothstep(0.85, 1.0, length(at)));
}
