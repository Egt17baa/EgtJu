shader_type canvas_item;
render_mode blend_premul_alpha;
// The vortex for the interface: a dark disc with its ring of light, and the disc of matter that
// turns around it, seen almost from the side. All in one square, without textures.

// Half the side of the square, in radii of the dark part.
const float EXTENT = 3.1;
const float SQUASH = 0.15;

uniform float lean = -0.24;
uniform float spin = 0.0;
uniform float glow = 1.0;

float streaks(float angle, float radius) {
	float along = angle * 2.0 + spin * 2.4 / max(radius, 0.6);
	float wave = sin(along + radius * 9.0) + 0.6 * sin(along * 3.0 - radius * 23.0 + 1.7)
			+ 0.45 * sin(along * 5.0 + radius * 41.0 + 0.4);
	return 0.78 + 0.2 * wave;
}

// From the inside out: white, magenta, violet and blue.
vec3 heat(float far) {
	vec3 color = mix(vec3(1.0, 0.93, 1.0), vec3(1.0, 0.36, 0.86), smoothstep(0.0, 0.3, far));
	color = mix(color, vec3(0.55, 0.28, 1.0), smoothstep(0.25, 0.65, far));
	return mix(color, vec3(0.16, 0.42, 1.0), smoothstep(0.6, 1.0, far));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0 * EXTENT;
	at = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * at;
	float radius = length(at);
	float soft = fwidth(radius);
	float angle = atan(at.y, at.x);
	// What comes towards us shines more.
	float side = 1.0 - 0.32 * at.x / max(radius, 0.001);
	float dark = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, radius);

	float far = clamp((radius - 1.0) / 1.25, 0.0, 1.0);
	float ring = (1.0 - dark) * pow(1.0 - far, 3.2) * streaks(angle, radius) * 1.15;
	vec3 light = heat(far * 1.5) * ring * side;
	light += vec3(1.0, 0.9, 1.0) * exp(-pow((radius - 1.07) / 0.05, 2.0)) * side;

	// The near half of the disc crosses in front of the dark part.
	vec2 flat_at = vec2(at.x, at.y / SQUASH);
	float reach = length(flat_at);
	float out_there = clamp((reach - 1.15) / (EXTENT - 1.25), 0.0, 1.0);
	float disk = smoothstep(1.1, 1.35, reach) * pow(1.0 - out_there, 1.7);
	disk *= streaks(atan(flat_at.y, flat_at.x), reach);
	float is_near = smoothstep(-0.05, 0.05, at.y);
	disk *= mix(1.0 - dark, 1.0, is_near) * mix(0.55, 1.0, is_near);
	light += heat(out_there * 1.05) * disk * 1.25 * side;

	light *= glow;
	float cover = max(dark * (1.0 - clamp(disk, 0.0, 1.0) * is_near), clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0));
	// Nothing is cut at the edge of the square.
	float edge = 1.0 - smoothstep(0.86, 1.0, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
	COLOR = vec4(min(light, vec3(1.0)), cover) * edge * COLOR.a;
}
