shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// What burns inside the Demoledor: a ball of fire, whiter in its middle and with darker crusts that drift over it, slowly.
// See Miniboss.
#include "res://src/game/robot.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.72, 0.18);
uniform vec3 crust : source_color = vec3(0.95, 0.3, 0.03);
uniform float energy = 1.5;

varying vec3 at;

void vertex() {
	at = normalize(VERTEX);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 drift = vec3(0.0, TIME * 0.35, TIME * 0.2);
	float cells = clouds(at * 4.0 + drift) * 0.65 + clouds(at * 9.0 - drift * 1.6) * 0.35;
	float hot = smoothstep(0.3, 0.62, cells);
	vec3 fire = mix(crust, color, hot);
	fire = mix(fire, vec3(1.0, 0.95, 0.78), hot * smoothstep(0.55, 1.0, facing) * 0.8);
	ALBEDO = fire * energy * mix(0.55, 1.0, facing);
}
