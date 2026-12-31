shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Where to stand to feed a generator: a line around it and arrows that go inwards, to the machine. Amber while it takes
// scrap and cyan while it runs. The door of a place is a full circle that fills up, and what is about to burst is red: see
// strike_zone.gdshader.

uniform vec3 feed_color : source_color = vec3(1.0, 0.62, 0.08);
uniform vec3 run_color : source_color = vec3(0.08, 0.72, 1.0);
/// How much larger than the circle the square is.
uniform float grown = 1.0;
const float ARROWS = 12.0;

instance uniform float charge = 0.0;
instance uniform float running = 0.0;
instance uniform float gulp = 0.0;
instance uniform float liveliness = 1.0;

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * grown;
	float r = length(at);
	float soft = fwidth(r) * 1.2 + 0.002;
	float ring = smoothstep(0.958 - soft, 0.958, r) * (1.0 - smoothstep(1.0, 1.0 + soft, r));
	// Two arrows, one after the other, on each ray.
	float away = abs(fract(atan(at.y, at.x) / TAU * ARROWS) - 0.5) / ARROWS * TAU * r;
	float along = r - away * 0.9;
	float in_arrow = 1.0 - smoothstep(0.088, 0.088 + soft, away);
	float arrows = 0.0;
	for (int i = 0; i < 2; i++) {
		float start = 0.7 + 0.115 * float(i);
		float wave = fract(float(i) * 0.4 + TIME * 0.7);
		float shown = mix(0.8, 0.45 + 0.55 * wave, liveliness);
		arrows += smoothstep(start - soft, start, along) * (1.0 - smoothstep(start + 0.055, start + 0.055 + soft, along)) * shown;
	}
	arrows *= in_arrow * mix(1.0, 0.55, running);
	// What the machine lights around its foot.
	float pool = (1.0 - smoothstep(0.35, 0.95, r)) * (0.22 * running + 0.1 * charge * (1.0 - running) + 0.15 * gulp);
	vec3 color = mix(feed_color, run_color, running);
	float light = max(ring, arrows);
	float inside = 1.0 - smoothstep(1.0, max(grown, 1.01), r);
	// Dark around what shines, so that it stands out over a bright floor.
	float band = smoothstep(0.62, 0.72, r) * inside * 0.3;
	float shining = light * 0.92 + pool;
	ALPHA = clamp(max(light * 0.92, band) + pool, 0.0, 0.95);
	ALBEDO = color * clamp(shining / max(ALPHA, 0.001), 0.0, 1.0);
}
