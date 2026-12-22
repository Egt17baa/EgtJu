shader_type spatial;
render_mode unshaded, shadows_disabled;
// Skyscrapers for a MultiMesh of unit cubes. COLOR is the neon accent and
// INSTANCE_CUSTOM is (seed, share of lit windows, crown strength, hologram strength).
// Windows never get bright enough to compete with what happens on the roof.

uniform vec3 haze_color : source_color = vec3(0.2, 0.05, 0.36);
uniform vec2 window_size = vec2(2.6, 3.4);
uniform float window_energy = 0.75;

varying vec3 metres;
varying vec3 size;
varying flat vec3 face;
varying flat vec4 params;
varying float world_y;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	// Measured from the roof down, in metres.
	metres = vec3(VERTEX.x + 0.5, 0.5 - VERTEX.y, VERTEX.z + 0.5) * size;
	face = NORMAL;
	params = INSTANCE_CUSTOM;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// 1 inside [low, high], with an edge one pixel wide.
float band(float x, float low, float high, float pixel) {
	return smoothstep(low - pixel, low + pixel, x) - smoothstep(high - pixel, high + pixel, x);
}

void fragment() {
	bool side_x = abs(face.x) > 0.5;
	float width = side_x ? size.z : size.x;
	float u = side_x ? metres.z : metres.x;
	float v = metres.y;
	float seed = floor(params.x * 251.0) + (side_x ? 17.0 : 0.0) + (face.x + face.z > 0.0 ? 5.0 : 0.0);
	vec2 pixel = max(vec2(fwidth(u), fwidth(v)), vec2(0.0001));
	vec3 accent = COLOR.rgb;
	vec3 color = vec3(0.006, 0.006, 0.018);

	if (abs(face.y) < 0.5) {
		vec2 grid = vec2(u, v) / window_size;
		vec2 cell = floor(grid);
		vec2 inside = fract(grid);
		vec2 blur = pixel / window_size;
		float pane = band(inside.x, 0.16, 0.84, blur.x) * band(inside.y, 0.22, 0.78, blur.y);
		float chance = hash(cell + vec2(seed * 3.0, seed));
		// Some whole floors are working late.
		float share = params.y + step(0.93, hash(vec2(cell.y, seed + 91.0))) * 0.6;
		float lit = step(1.0 - share, chance) * (0.35 + 0.65 * hash(cell.yx + seed));
		// Far away the windows are smaller than a pixel: use their average instead of flickering.
		float far = smoothstep(0.35, 0.9, max(blur.x, blur.y));
		float light = mix(pane * lit, 0.38 * share * 0.65, far);
		vec3 tint = mix(vec3(0.45, 0.65, 1.0), vec3(1.0, 0.55, 0.85), step(0.72, hash(cell + seed + 7.0)));
		color += mix(tint, accent, 0.3) * light * window_energy;

		// Neon along the crown and the corners.
		float crown = band(v, 0.4, 1.3, pixel.y);
		float corner = 1.0 - smoothstep(0.35, 0.35 + pixel.x * 1.5, min(u, width - u));
		corner *= 1.0 - smoothstep(0.0, 55.0, v);
		color += accent * (crown * 1.6 + corner * 0.9) * params.z;

		// A hologram with moving bars, near the top.
		if (params.w > 0.0) {
			float across = u / width;
			float down = (v - 7.0) / (width * 1.1);
			float panel = band(across, 0.16, 0.84, pixel.x / width) * band(down, 0.0, 1.0, pixel.y / width);
			float column = floor(across * 14.0);
			float level = 0.5 + 0.35 * sin(TIME * (0.7 + hash(vec2(column, seed))) + column * 1.7);
			float bars = step(1.0 - level, down) * band(fract(across * 14.0), 0.15, 0.85, pixel.x / width * 14.0);
			color += accent * panel * (0.12 + bars * 0.9) * params.w;
		}
	}

	// The street glow swallows the lower floors.
	color = mix(color, haze_color, 0.85 * (1.0 - smoothstep(-95.0, -15.0, world_y)));
	ALBEDO = color;
}
