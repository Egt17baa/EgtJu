shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The drone: see Drone and tools/blender/things/drone.py.
#include "res://src/game/plated.gdshaderinc"

/// Its right wing, all that is beyond this joint and over its engine, hangs from it.
const vec2 HINGE = vec2(0.585, 0.105);
/// Angle of its loose wing.
instance uniform float loose = 0.0;

void move(vec3 from, inout vec3 at, inout vec3 normal, inout vec3 tangent) {
	if (loose != 0.0 && from.x > HINGE.x - 0.08 && from.y > -0.004 - 0.6 * max(from.x - 1.2, 0.0) * 3.0) {
		mat2 turn = mat2(vec2(cos(loose), sin(loose)), vec2(-sin(loose), cos(loose)));
		at.xy = HINGE + turn * (at.xy - HINGE);
		normal.xy = turn * normal.xy;
		tangent.xy = turn * tangent.xy;
	}
}

float own_light(float order) {
	return 0.85 + 0.15 * sin(TIME * 5.0);
}
#include "res://src/game/plated_skin.gdshaderinc"
