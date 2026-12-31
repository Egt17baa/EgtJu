shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
/// Warm air that comes out of a grating and is lost on its way up. Each item is a puff: where it comes out, how high it
/// gets in the length of its second column, and how wide in that of the first. The graphics card moves them.

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.1, 0.13, 0.16);
/// What it is once the fire that lit it is out. See Look.lose_fire().
uniform vec3 cold : source_color = vec3(0.05, 0.08, 0.1);
uniform float fire_lost = 0.0;

varying float strength;
varying vec2 shift;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float own = fract(sin(dot(home.xz, vec2(12.99, 78.23))) * 437.58);
	float age = fract(TIME * mix(0.07, 0.11, own) + own * 7.0);
	float high = length(MODEL_MATRIX[1].xyz);
	float size = length(MODEL_MATRIX[0].xyz) * mix(0.45, 1.2, age);
	vec3 place = home + vec3(sin(TIME * 0.3 + own * 40.0) * 0.5 * age, high * age, cos(TIME * 0.24 + own * 60.0) * 0.5 * age);
	float away = distance(place, CAMERA_POSITION_WORLD);
	// Never a veil in front of the player.
	strength = smoothstep(0.0, 0.18, age) * (1.0 - age) * smoothstep(5.0, 11.0, away);
	shift = vec2(own * 9.0, own * 5.0 - TIME * 0.03);
	place += INV_VIEW_MATRIX[0].xyz * VERTEX.x * size;
	place += normalize(INV_VIEW_MATRIX[1].xyz + vec3(0.0, 1.0, 0.0)) * VERTEX.y * size * 1.3;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
	if (strength <= 0.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	float soft = clamp(1.0 - dot(from_middle, from_middle), 0.0, 1.0);
	float body = texture(noise, UV * 0.55 + shift).r;
	ALBEDO = mix(color, cold, fire_lost) * soft * soft * smoothstep(0.15, 0.85, body) * strength;
}
