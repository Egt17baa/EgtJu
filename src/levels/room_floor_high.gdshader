shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The same as room_floor.gdshader, for the high quality.

#define FLOOR
#define RICH
#include "res://src/levels/room.gdshaderinc"
