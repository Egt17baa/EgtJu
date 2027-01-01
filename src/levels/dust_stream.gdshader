shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
/// Dust that the wind takes along the ground, in threads. Each one goes from one side of the field to the other, again and again, and only the
/// graphics card knows where. Its own data: x, where it is in its way; y, how fast; z, how high.

/// Where the wind goes, x and z, and how strong.
uniform vec2 wind = vec2(0.8, 0.6);
uniform float gust = 1.0;
/// Kept by the game, so that it does not jump when the wind changes.
uniform float clock = 0.0;
/// How far a thread goes before it starts again.
uniform float reach = 26.0;
uniform vec3 color : source_color = vec3(1.0, 0.78, 0.52);

varying float fade;

void vertex() {
	float part = fract(INSTANCE_CUSTOM.x + clock * INSTANCE_CUSTOM.y);
	vec2 way = normalize(wind);
	vec3 along = vec3(way.x, 0.0, way.y);
	vec3 across = vec3(-way.y, 0.0, way.x);
	float s = part * reach + VERTEX.x;
	// It goes up and down over what it finds, and never straight.
	float turn = s * 0.55 + INSTANCE_CUSTOM.x * 40.0;
	vec3 at = MODEL_MATRIX[3].xyz + along * s + across * sin(turn) * 0.45;
	at.y += INSTANCE_CUSTOM.z * (0.75 + 0.35 * sin(turn * 1.7)) + VERTEX.y * (0.6 + 0.4 * gust);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	fade = smoothstep(0.0, 0.18, part) * smoothstep(1.0, 0.75, part) * min(0.55 + 0.45 * gust, 1.8);
}

void fragment() {
	// Soft as smoke: a hard line would look like a shot.
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	edge *= edge * (3.0 - 2.0 * edge);
	float ends = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.6, UV.x);
	ALBEDO = color * fade * edge * ends * 0.17;
}
