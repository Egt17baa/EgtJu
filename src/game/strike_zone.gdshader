shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// A red circle on the floor that fills up: when it is full, that place bursts. In cyan, a place to go to: see
// GoalMark.

instance uniform float progress = 0.0;
// Linear.
instance uniform vec3 color = vec3(1.0, 0.01, 0.0);

/// How much larger than the circle the square is: a dark edge goes around it, so that it stands out over any
/// floor, also one that shines.
uniform float grown = 1.0;

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * grown;
	float radius = length(at);
	float smooth_edge = fwidth(radius) * 1.5;
	float inside = 1.0 - smoothstep(1.0 - smooth_edge, 1.0, radius);
	float rim = smoothstep(0.9 - smooth_edge, 0.9, radius);
	float full = 1.0 - smoothstep(progress * 0.9 - smooth_edge, progress * 0.9, radius);
	float front = full * smoothstep(progress * 0.9 - 0.12, progress * 0.9, radius);
	// Arrows that point inwards would be lost from the side: short marks do not.
	float marks = step(0.8, fract(atan(at.y, at.x) / TAU * 16.0)) * step(0.72, radius) * (1.0 - rim);
	float light = max(max(rim, front), marks * 0.7);
	// Dark where it does not shine: red light alone would turn salmon over a bright floor.
	ALBEDO = mix(color * 0.3, color * 0.85, light) * inside;
	float edge = (1.0 - inside) * (1.0 - smoothstep(1.04, max(grown, 1.05), radius)) * 0.8;
	ALPHA = inside * clamp(0.86 + 0.06 * full + light, 0.0, 0.95) + edge;
}
