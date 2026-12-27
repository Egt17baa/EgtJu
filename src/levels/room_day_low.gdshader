shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The same as room_low.gdshader, for the levels with two lights.

#define DAY
#define CHEAP
#include "res://src/levels/room.gdshaderinc"
