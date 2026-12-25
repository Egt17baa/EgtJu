// What shines over a bright room, for the effects that use blend_premul_alpha: if they
// only added their light, over a white wall there would be nothing but white. So they
// also cover what is behind, the more the brighter they are.

float cover(vec3 light, float strength) {
	return clamp(max(max(light.r, light.g), light.b) * strength, 0.0, 0.85);
}

// How white the hottest part turns. Red has to stay red: whitened, it would be the pink of
// a red light over any bright floor.
float whitening(vec3 color) {
	return clamp(color.b * 2.0, 0.08, 1.0);
}
