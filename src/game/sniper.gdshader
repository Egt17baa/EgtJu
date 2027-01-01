shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The sniper: see Sniper and tools/blender/things/sniper.py.
#include "res://src/game/plated.gdshaderinc"

void move(vec3 from, inout vec3 at, inout vec3 normal, inout vec3 tangent) {
}

/// The iris of its only eye opens as it takes aim.
float own_light(float order) {
	return 0.9 + 0.7 * charge;
}
#include "res://src/game/plated_skin.gdshaderinc"
