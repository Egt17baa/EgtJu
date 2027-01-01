shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The same as room.gdshader, for the low quality.

#define CHEAP
#include "res://src/levels/room.gdshaderinc"
