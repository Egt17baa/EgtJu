shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Where something good comes down: four corners that close in and arrows that go to the middle. See StationDrop.

// Of the fall, from 0 to 1.
instance uniform float progress = 0.0;
instance uniform float power = 1.0;
instance uniform vec3 color : source_color = vec3(0.2, 1.0, 0.6);

// One corner of a square of that half size: its line and how long its arms are.
float corners(vec2 at, float size, float width, float arm, float soft) {
	vec2 q = abs(at);
	float edge = max(q.x, q.y);
	float line = smoothstep(size - width - soft, size - width, edge) * (1.0 - smoothstep(size, size + soft, edge));
	return line * smoothstep(size - arm - soft, size - arm, min(q.x, q.y));
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float soft = fwidth(at.x) + 0.004;
	float size = mix(0.92, 0.6, smoothstep(0.0, 1.0, progress));
	float light = corners(at, size, 0.085, 0.3, soft);
	// An arrow on each side, that goes in as the piece comes down.
	vec2 q = abs(at.x) > abs(at.y) ? vec2(abs(at.x), at.y) : vec2(abs(at.y), at.x);
	float along = q.x - abs(q.y) * 0.8;
	float start = mix(0.42, 0.18, progress);
	light = max(light, smoothstep(start - soft, start, along) * (1.0 - smoothstep(start + 0.085, start + 0.085 + soft, along)) * (1.0 - smoothstep(0.17, 0.17 + soft, abs(q.y))));
	float dark = (1.0 - smoothstep(size - 0.02, size + 0.08, max(abs(at.x), abs(at.y)))) * 0.28;
	ALPHA = max(light * 0.95, dark) * power;
	ALBEDO = mix(vec3(0.0, 0.05, 0.06), mix(color, vec3(1.0), 0.15), light);
}
