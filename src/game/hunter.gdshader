shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The hunter: see Hunter and tools/blender/things/hunter.py.
#include "res://src/game/plated.gdshaderinc"

void move(vec3 from, inout vec3 at, inout vec3 normal, inout vec3 tangent) {
}

/// Its exhausts roar with the warning: it is about to run.
float own_light(float order) {
	return 0.8 + 0.12 * sin(TIME * 7.0) + 0.9 * charge;
}
#include "res://src/game/plated_skin.gdshaderinc"
