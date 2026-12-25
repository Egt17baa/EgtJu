shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// A burst of sparks. The mesh is made by SparkMesh: NORMAL is the direction of each
// spark and UV2 two random numbers. Where it is depends only on its age.

#include "res://src/vfx/cover.gdshaderinc"

instance uniform float age = 0.0;
instance uniform float seconds = 0.8;
instance uniform float speed = 12.0;
// Where most of them go, as long as the spread is narrow.
instance uniform vec3 aim = vec3(0.0);
instance uniform vec3 color : source_color = vec3(0.3, 0.8, 1.0);

const float DRAG = 3.2;
const float GRAVITY = 11.0;

varying float heat;

vec3 place(vec3 origin, vec3 velocity, float t) {
	vec3 at = origin + velocity * (1.0 - exp(-DRAG * t)) / DRAG;
	at.y -= 0.5 * GRAVITY * t * t;
	// The floor is at 0. They bounce a little.
	at.y = at.y < 0.03 ? 0.03 + (0.03 - at.y) * 0.3 : at.y;
	return at;
}

void vertex() {
	float life = seconds * (0.35 + 0.65 * UV2.y);
	float t = min(age, life);
	vec3 velocity = normalize(NORMAL + aim) * speed * (0.25 + 0.75 * UV2.x);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 head = (VIEW_MATRIX * vec4(place(origin, velocity, t), 1.0)).xyz;
	vec3 tail = (VIEW_MATRIX * vec4(place(origin, velocity, max(t - 0.03 - 0.04 * UV2.x, 0.0)), 1.0)).xyz;
	vec3 side = cross(head - tail, head);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	heat = 1.0 - t / life;
	float width = (0.013 + 0.0016 * -head.z) * smoothstep(0.0, 0.3, heat);
	VERTEX = mix(tail, head, UV.y) + side * (UV.x - 0.5) * 2.0 * width;
}

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = mix(color, vec3(1.0), heat * across * 0.8 * whitening(color)) * across * UV.y * heat * 4.2;
	ALPHA = cover(ALBEDO, 1.2);
}
