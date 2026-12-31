shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_front;
//VARIANT
// A zone of gravity: its column, seen from its far side so that it is never in front of who is in it, and, with PAD, its
// floor. What goes up is violet and white; what presses, deep blue with an amber edge. Before it changes, the ring of
// its floor fills up.

// 0: it lifts; 1: nothing weighs; 2: it presses.
instance uniform float kind = 0.0;
instance uniform vec3 color : source_color = vec3(0.62, 0.5, 1.0);
instance uniform vec3 edge : source_color = vec3(1.0);
// Its strength, how near its next change is, if it works, and its time.
instance uniform vec4 state = vec4(1.0, 0.0, 1.0, 0.0);

float hash(float n) {
	return fract(sin(n * 78.233) * 43758.5453);
}

// Thin lines that go up or down, each one at its pace.
float lines(vec2 at, float count, float way) {
	float column = floor(at.x * count);
	float across = fract(at.x * count) - 0.5;
	float its = hash(column + 3.0);
	float along = fract(at.y * mix(0.7, 1.3, its) - way * state.w * mix(0.25, 0.6, its) + its * 7.0);
	return smoothstep(0.32, 0.0, abs(across)) * smoothstep(0.0, 0.5, along) * smoothstep(1.0, 0.92, along) * step(0.35, hash(column * 1.7));
}

#ifdef PAD
void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * 1.15;
	float r = length(at);
	float soft = fwidth(r) + 0.004;
	float ring = smoothstep(0.90 - soft, 0.90, r) * (1.0 - smoothstep(1.0, 1.0 + soft, r));
	float turn = atan(at.y, at.x) / TAU + 0.5;
	// What is left until it changes goes round it.
	float told = step(turn, state.y) * smoothstep(0.76, 0.76 + soft, r) * (1.0 - smoothstep(0.86, 0.86 + soft, r));
	// Rings that go in, or out, as what is on it does.
	float way = kind > 1.5 ? 1.0 : -1.0;
	float wave = fract(r * 2.0 - way * state.w * 0.45);
	float waves = smoothstep(0.75, 1.0, wave) * (1.0 - smoothstep(0.85, 0.95, r)) * state.x * (kind > 0.5 && kind < 1.5 ? 0.35 : 0.8);
	// Four marks on its edge, to be known also when it does not work.
	float marks = step(0.86, abs(sin(turn * TAU * 2.0))) * smoothstep(1.03, 1.03 + soft, r) * (1.0 - smoothstep(1.11, 1.11 + soft, r));
	float light = max(ring * mix(0.35, 1.0, state.x), max(told, max(waves * 0.6, marks * 0.8)));
	float body = (1.0 - smoothstep(0.93, 0.95, r)) * mix(0.10, 0.34, state.x);
	ALBEDO = mix(color * 0.55, mix(edge, vec3(1.0), 0.15), light);
	ALPHA = clamp(max(light * 0.9, body), 0.0, 1.0);
}
#else
void fragment() {
	float up = 1.0 - UV.y * 2.0;
	up = clamp(up, 0.0, 1.0);
	float way = kind > 1.5 ? -1.0 : kind > 0.5 ? 0.15 : 1.0;
	float light = lines(vec2(UV.x, up * 1.6), kind > 1.5 ? 26.0 : 34.0, way);
	// Softer to its sides, as a volume would be.
	float facing = abs(dot(NORMAL, VIEW));
	float side = smoothstep(0.0, 0.45, facing);
	float body = 0.30 * side * mix(1.0, 0.3, up);
	float fade = kind > 1.5 ? smoothstep(0.0, 0.35, up) * smoothstep(1.0, 0.9, up) + 0.5 * (1.0 - up) : smoothstep(1.0, 0.55, up);
	// Before it lets go, it goes pale and comes back, slowly; before it starts, a hint of it.
	float told = state.z > 0.5 ? 1.0 - 0.55 * state.y * (0.5 + 0.5 * sin(state.w * 9.0)) : 0.0;
	float power = max(state.x * told, 0.22 * state.y * (1.0 - state.z));
	ALBEDO = mix(color, mix(edge, vec3(1.0), 0.3), light * 0.85);
	ALPHA = clamp((body + light * 0.6 * mix(0.35, 1.0, side)) * fade * power, 0.0, 0.85);
}
#endif
