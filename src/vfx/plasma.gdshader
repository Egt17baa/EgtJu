shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// The ball of an explosion: white, then colored, then a dark smoke with holes.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// From 0 to 1.
instance uniform float progress = 0.0;
instance uniform float seed = 0.0;
instance uniform vec3 color : source_color = vec3(0.2, 0.75, 1.0);
instance uniform vec3 late_color : source_color = vec3(0.45, 0.12, 1.0);

varying vec3 outwards;

void vertex() {
	outwards = NORMAL;
	float bump = textureLod(noise, NORMAL.xy * 0.35 + NORMAL.z * 0.2 + seed, 2.0).r;
	VERTEX += NORMAL * (bump - 0.5) * 0.9;
}

void fragment() {
	vec2 scroll = vec2(seed, seed * 1.7 - progress * 0.35);
	float clouds = texture(noise, outwards.xy * 0.45 + outwards.z * 0.25 + scroll).r * 0.6
			+ texture(noise, outwards.zy * 1.1 - outwards.x * 0.3 - scroll).r * 0.5;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = clamp(clouds + facing * 0.45 - progress * 2.2 + 0.1, 0.0, 1.4);
	vec3 burning = mix(late_color * 0.7, color * 1.3, smoothstep(0.1, 0.6, heat));
	burning = mix(burning, vec3(1.6), smoothstep(0.75, 1.15, heat));
	vec3 smoke = late_color * 0.10;
	ALBEDO = mix(smoke, burning, smoothstep(0.0, 0.25, heat));
	float holes = smoothstep(progress * 1.15 - 0.12, progress * 1.15 + 0.12, clouds);
	ALPHA = holes * smoothstep(0.0, 0.35, facing) * (1.0 - progress * progress)
			* smoothstep(0.8, 3.5, -VERTEX.z);
}
