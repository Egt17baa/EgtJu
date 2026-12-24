// The wear of real surfaces, seen from near: scratches, dirt, chipped paint and drips. It comes
// from a texture that repeats (see tools/assetlib/wear.py) and is laid over things from the axis
// that they face most, so it needs nothing from them, and has no seams where their textures do.
//
// With RICH, for the high quality, it has relief too.

/// In its channels: scratches; how rough, around the middle; chips, that grow as their
/// threshold comes down; and drips, upright. Without anisotropy: it is faint, and it would cost much more.
uniform sampler2D wear_map : filter_linear_mipmap, repeat_enable;
#ifdef RICH
uniform sampler2D wear_normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
#endif

/// Where the texture is read, and which way its u and its v (upwards) go.
struct Laid {
	vec2 at;
	vec2 along_x;
	vec2 along_y;
	vec3 u;
	vec3 v;
};

/// step_x and step_y: how much the place changes from a pixel to the next ones. They are taken
/// before choosing, or a line would be seen wherever the axis changes.
Laid lay(vec3 spot, vec3 step_x, vec3 step_y, vec3 normal, float metres) {
	vec3 facing = abs(normal);
	Laid laid;
	laid.v = vec3(0.0, 1.0, 0.0);
	if (facing.y > max(facing.x, facing.z)) {
		laid.u = vec3(1.0, 0.0, 0.0);
		laid.v = vec3(0.0, 0.0, -1.0);
	} else if (facing.x > facing.z) {
		laid.u = vec3(0.0, 0.0, 1.0);
	} else {
		laid.u = vec3(1.0, 0.0, 0.0);
	}
	laid.at = vec2(dot(spot, laid.u), -dot(spot, laid.v)) / metres;
	laid.along_x = vec2(dot(step_x, laid.u), -dot(step_x, laid.v)) / metres;
	laid.along_y = vec2(dot(step_y, laid.u), -dot(step_y, laid.v)) / metres;
	return laid;
}

vec4 read_wear(Laid laid) {
	return textureGrad(wear_map, laid.at, laid.along_x, laid.along_y);
}

#ifdef RICH
/// What to add to the normal, in the space of the place.
vec3 read_relief(Laid laid) {
	vec2 slope = textureGrad(wear_normal_map, laid.at, laid.along_x, laid.along_y).rg * 2.0 - 1.0;
	return laid.u * slope.x + laid.v * slope.y;
}
#endif

/// How much of the paint is gone. bare goes from 0, nothing, to 1, nearly all of it.
float chipped(vec4 wear, float bare) {
	float limit = 1.0 - bare;
	return smoothstep(limit, limit + 0.05, wear.b);
}
