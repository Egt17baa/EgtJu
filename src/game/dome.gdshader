shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// The dome of an escort: nearly clear in the middle, so that who is inside is seen, and
// bright at the rim. A fine pattern lights up where a piece meets it.

uniform vec3 color : source_color = vec3(0.2, 0.85, 0.35);
// Where the last piece met it, in the dome's own space, and how lit it still is.
instance uniform vec4 hit = vec4(0.0);
// From 0 to 1: it is coming apart.
instance uniform float broken = 0.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
}

// Distance to the edge of a cell of a honeycomb, 0 on the edge; and which cell it is.
vec3 cells(vec2 at) {
	const vec2 STEP = vec2(1.0, 1.7320508);
	vec2 a = mod(at, STEP) - STEP * 0.5;
	vec2 b = mod(at - STEP * 0.5, STEP) - STEP * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 p = abs(g);
	return vec3(0.5 - max(dot(p, STEP * 0.5), p.x), at - g);
}

void fragment() {
	vec3 cell = cells(UV * vec2(14.0, 9.0));
	float line = 1.0 - smoothstep(0.02, 0.09, cell.x);
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	// Its border: the dome is only a part of a ball.
	vec2 away = min(UV, 1.0 - UV) * vec2(2.4, 1.6);
	float border = 1.0 - smoothstep(0.015, 0.06, min(away.x, away.y));
	float glow = 1.0 - smoothstep(0.0, 0.3, min(away.x, away.y));
	float struck = hit.w * (1.0 - smoothstep(0.15, 0.75, distance(place, hit.xyz)));
	float light = 0.012 + fresnel * 0.55 + glow * 0.07 + border * 0.75 + line * (0.035 + fresnel * 0.2)
			+ struck * (line * 1.6 + 0.12);
	if (broken > 0.0) {
		// Cell by cell it goes out, after a flash.
		float chance = fract(sin(dot(cell.yz, vec2(12.9898, 78.233))) * 43758.5453);
		light = chance < broken ? 0.0 : (light + line * 1.2 + 0.25) * (1.0 - broken * 0.5);
	}
	ALBEDO = mix(color, vec3(1.0), clamp(struck * line + broken * 0.4, 0.0, 0.7)) * light;
}
