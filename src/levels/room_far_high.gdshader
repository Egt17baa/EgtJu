shader_type spatial;
render_mode ambient_light_disabled, specular_schlick_ggx;
/// The same as room.gdshader, for the high quality, for what is blurred from afar.

#define RICH
#define FAR_BLUR
#include "res://src/levels/room.gdshaderinc"
