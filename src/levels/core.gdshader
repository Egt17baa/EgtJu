shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
/// The captive fragment: a ball of plasma that boils, whiter in the middle.

uniform sampler2D noise_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_b : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.22);
uniform vec3 warm : source_color = vec3(1.0, 0.38, 0.03);
uniform vec3 dark : source_color = vec3(0.75, 0.12, 0.02);
uniform float energy = 1.7;

void vertex() {
	float wave = sin(TIME * 2.1 + VERTEX.y * 2.6) * sin(TIME * 1.7 + VERTEX.x * 3.1);
	VERTEX += NORMAL * wave * 0.05;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 drift = vec2(TIME * 0.05, -TIME * 0.035);
	float slow = texture(noise_a, UV * vec2(2.0, 1.0) + drift).r;
	float fast = texture(noise_b, UV * vec2(3.0, 1.5) - drift * 1.7 + slow * 0.25).r;
	float heat = clamp(facing * 0.95 + (slow + fast - 1.0) * 0.5, 0.0, 1.0);
	ALBEDO = mix(mix(dark, warm, smoothstep(0.0, 0.4, heat)), hot, smoothstep(0.4, 0.95, heat)) * energy;
}
