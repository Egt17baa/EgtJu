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
	vec3 u;
	vec3 v;
};

Laid lay(vec3 spot, vec3 normal, float metres) {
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
	return laid;
}

/// How small the texture is from there is told by the distance alone, in metres, and not by how it changes from
/// a pixel to the next ones: much cheaper, and no line is seen where the axis changes. What is seen edgeways has to
/// say that it is further.
float wear_lod(float away) {
	return log2(max(away, 1.0)) + 0.5;
}

vec4 read_wear(vec2 at, float away) {
	return textureLod(wear_map, at, wear_lod(away));
}

#ifdef RICH
/// What to add to the normal, in the space of the place.
vec3 read_relief(Laid laid, float away) {
	vec2 slope = textureLod(wear_normal_map, laid.at, wear_lod(away)).rg * 2.0 - 1.0;
	return laid.u * slope.x + laid.v * slope.y;
}
#endif

/// How much of the paint is gone. bare goes from 0, nothing, to 1, nearly all of it.
float chipped(vec4 wear, float bare) {
	float limit = 1.0 - bare;
	return smoothstep(limit, limit + 0.05, wear.b);
}
