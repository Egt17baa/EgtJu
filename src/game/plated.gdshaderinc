// The skin of the enemies whose small detail is in textures that tools/blender bakes: the drone, the hunter,
// the sniper and the escort. Here is what each of them can ask about; what is drawn is in plated_skin.gdshaderinc, that
// goes after what only one of them does. Their lights are not in the textures (see UV2 in machine.gdshaderinc), but what falls
// of them on what is around is: the alpha of albedo_map.
#include "res://src/game/machine.gdshaderinc"
#include "res://src/game/robot.gdshaderinc"

/// The orders of the lights. Under the first, those of what it attacks with: how far of it each one is.
const float WEAPON = 1.25;
const float EYES = 2.0;
/// From here on, what each one has of its own.
const float OWN = 3.0;
/// Of a light of the weapon that waits.
const float ASLEEP = 0.05;
/// Of its own paint, from near.
const float PAINT_LIGHT = 0.1;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform vec3 calm_color : source_color = vec3(1.0);
uniform vec3 alert_color : source_color = vec3(1.0, 0.09, 0.01);
/// What tells it from the room from afar.
uniform vec3 rim_color : source_color = vec3(0.75, 0.86, 1.0);
/// And how much its own paint shines from there. A red one that shines looks like a warning.
uniform float paint_far = 0.45;

/// Of what its lights light around them, for those whose albedo_map tells it.
uniform float spill = 0.0;

/// From 0 to 1: it is about to attack.
instance uniform float alert = 0.0;
/// From 0 to 1: how far the warning has got.
instance uniform float charge = 0.0;
/// It has just been hit.
instance uniform float flash = 0.0;
/// Of its lights: 0 is off.
instance uniform float power = 1.0;

/// Of a light of the weapon: they light up one after the other.
float loaded(float order) {
	return mix(ASLEEP, 1.6, max(1.0 - smoothstep(charge - 0.03, charge + 0.03, order + 0.03), 0.0));
}
