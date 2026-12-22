shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// A sphere of pushed air: bends what is behind its rim. Without DISTORTION it is
// only the glow of the rim.
//VARIANT

#ifdef DISTORTION
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
#endif
// From 0 to 1.
instance uniform float progress = 0.0;
instance uniform float power = 1.0;
instance uniform vec3 color : source_color = vec3(0.5, 0.4, 1.0);

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float left = (1.0 - progress) * (1.0 - progress);
	// The edge itself fades out, or its polygons would show.
	float band = smoothstep(0.35, 0.8, rim) * smoothstep(1.0, 0.9, rim);
	vec3 light = color * (pow(band, 3.0) * 1.5 + 0.012) * left * power;
#ifdef DISTORTION
	vec2 push = normalize(NORMAL.xy + 0.0001) * vec2(-1.0, 1.0) * band * left * 0.075 * power;
	light += textureLod(screen, clamp(SCREEN_UV + push, 0.0, 1.0), 0.0).rgb * band;
	ALPHA = band;
#else
	ALPHA = 0.0;
#endif
	ALBEDO = light;
}
