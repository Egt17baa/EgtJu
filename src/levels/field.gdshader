shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// The field that keeps the air of the hangar: a light that comes out of its frame and goes slowly along it.

uniform sampler2D gas : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.10, 0.62, 1.0);
uniform float strength = 0.55;

void fragment() {
	// Two veils that go to opposite sides: nothing in them blinks.
	float veil = texture(gas, vec2(UV.y * 0.045 + TIME * 0.012, UV.x * 0.35 - TIME * 0.02)).r;
	veil *= texture(gas, vec2(UV.y * 0.027 - TIME * 0.009, UV.x * 0.22 + 0.4)).r;
	float near = 1.0 - UV.x;
	ALBEDO = color * strength * (near * near * near * 0.55 + near * near * smoothstep(0.05, 0.5, veil) * 0.9);
}
