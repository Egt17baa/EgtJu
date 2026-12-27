shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The same as room_floor_high.gdshader, for the levels with two lights.

#define DAY
#define FLOOR
#define RICH
#include "res://src/levels/room.gdshaderinc"
