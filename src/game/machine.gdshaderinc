// The surface of the machines that tools/build_characters.py models. Nothing of it is in a texture:
// COLOR is its paint, and in its alpha how much light reaches it; UV, how metallic and how rough it is.
// UV2 is for its lights: how bright, and the order of each one, whose meaning depends on the machine. CUSTOM0 is where
// each vertex was before any bone moved it: what wears or marks the metal goes with it.
#include "res://src/levels/wear.gdshaderinc"

/// Metal with no paint: what shows where it is gone.
uniform vec3 bare_metal : source_color = vec3(0.66, 0.68, 0.72);
/// Closer than this its paint is worn: see Settings. 0: never.
global uniform float wear_near;

varying vec3 place;

const float WEAR_METRES = 1.5;

vec3 paint_of(vec3 color) {
	return pow(color, vec3(2.2));
}

/// Fine scratches on what is seen from near. New machines, well kept: they hardly have any.
void wear_down(float amount, float away, inout vec3 albedo, inout float roughness) {
	vec3 facing = cross(dFdx(place), dFdy(place));
	float near = (1.0 - smoothstep(wear_near * 0.5, max(wear_near, 0.01), away)) * amount;
	if (near > 0.0) {
		vec4 wear = read_wear(lay(place, facing, WEAR_METRES).at, away);
		albedo = mix(albedo, bare_metal * 0.7, wear.r * near * 0.35);
		albedo *= 1.0 - 0.14 * near * wear.a;
		roughness = clamp(roughness * mix(1.0, 0.7 + 0.6 * wear.g, near), 0.05, 1.0);
	}
}
