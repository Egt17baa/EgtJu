shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The escort: see Escort and tools/blender/things/escort.py.
#include "res://src/game/plated.gdshaderinc"

/// From here on, the lenses that throw its dome; under it, what feeds them.
const float LENSES = 4.0;

void move(vec3 from, inout vec3 at, inout vec3 normal, inout vec3 tangent) {
}

float own_light(float order) {
	return order > LENSES ? 1.0 + 0.2 * sin(TIME * 2.4) : 0.8 + 0.2 * sin(TIME * 2.4 - 1.2);
}
#include "res://src/game/plated_skin.gdshaderinc"
