shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
/// The water that runs in the fountain of the plaza, over the one that lies there: threads that fall, thinner as they go, and rings where they
/// land; and what goes along the channel. u: 0 for what falls, 0.5 for the rings, 0.75 for the stones that it wets, 1 for the channel; v: how far it has gone. See tools/blender/plaza_life.py.

/// How much of it there is: 1, as always.
uniform float flow = 1.0;
uniform vec3 color : source_color = vec3(0.86, 0.95, 1.0);
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

/// The channel: where it goes, how long it is, and how fast it runs, in metres.
const vec2 WAY = vec2(-0.6805, 0.7328);
const float CHANNEL = 11.1;
const float CHANNEL_SPEED = 0.55;
/// What the wet stones have of the sky: only light is added.
uniform vec3 sheen : source_color = vec3(0.95, 0.80, 0.84);
const vec3 SHALLOW = vec3(0.10, 0.42, 0.46);

varying vec3 place;
varying float is_ring;

void vertex() {
	place = VERTEX;
	is_ring = step(0.25, UV.x);
	// With little water the jet is low, and the sheets fall nearer.
	if (VERTEX.y > 1.9) {
		VERTEX.y = 1.9 + (VERTEX.y - 1.9) * flow * flow;
	}
	if (UV.x < 0.25) {
		VERTEX.xz *= mix(0.93, 1.0, min(flow, 1.0));
	}
}

void fragment() {
	if (UV.x > 0.9) {
		float along = UV.y * CHANNEL - TIME * CHANNEL_SPEED;
		float across = dot(place.xz, vec2(WAY.y, -WAY.x));
		float wave = texture(noise, vec2(across * 0.9, along * 0.16)).r + texture(noise, vec2(across * 1.7 + 0.4, along * 0.27 - TIME * 0.05)).r;
		float glint = smoothstep(1.02, 1.35, wave) * mix(0.5, 1.0, flow);
		ALBEDO = mix(SHALLOW * (0.6 + 0.5 * wave), color, glint);
		ALPHA = mix(0.62, 0.9, glint);
	} else if (UV.x > 0.6) {
		float puddles = texture(noise, place.xz * 0.21).r * 0.6 + texture(noise, place.xz * 0.5 + 0.3).r * 0.4;
		float wet = smoothstep(UV.y * 0.75 + 0.12, UV.y * 0.75 + 0.34, puddles);
		float edgeways = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO = sheen;
		ALPHA = wet * (0.08 + 0.55 * edgeways * edgeways) * (1.0 - UV.y * UV.y);
	} else {
		float around = atan(place.x, place.z) / 6.28318;
		float threads = texture(noise, vec2(around * 6.0, UV.y * 0.35 - TIME * 0.85)).r;
		float fine = texture(noise, vec2(around * 17.0 + 0.3, UV.y * 0.22 - TIME * 1.25)).r;
		float falls = smoothstep(0.36 + 0.22 * UV.y, 0.72, threads * 0.55 + fine * 0.55);
		// As far as it goes, what falls breaks into drops.
		falls *= mix(0.95, 0.62, UV.y) * min(flow * 1.3, 1.0);
		float ripple = 0.5 + 0.5 * sin(UV.y * 34.0 - TIME * 5.0 + threads * 3.0);
		float ring = pow(ripple, 3.0) * smoothstep(1.0, 0.25, UV.y) * 0.42 * flow;
		ALBEDO = color * mix(0.78, 1.0, fine);
		ALPHA = clamp(mix(falls * 0.8, ring, is_ring), 0.0, 1.0);
	}
}
