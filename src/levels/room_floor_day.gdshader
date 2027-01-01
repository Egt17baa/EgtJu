shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The same as room_floor.gdshader, for the levels with two lights.

#define DAY
#define FLOOR
#include "res://src/levels/room.gdshaderinc"
