// SPDX-License-Identifier: AGPL-3.0-or-later
// Hojas secas que arrastra el viento.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, shadows_disabled;
#include "clima.gdshaderinc"
varying vec3 tono;
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 loc = VERTEX - o;
	vec3 cam = CAMERA_POSITION_WORLD;
	float h = azar12(o.xz * 9.1);
	float t = TIME * (2.2 + h * 2.0);
	vec3 p = o + vec3(0.9, 0.0, 0.42) * TIME * 5.5;
	p.xz = cam.xz + mod(p.xz - cam.xz, 30.0) - 15.0;
	p.y = 0.12 + pow(h, 3.0) * 4.0 + sin(t) * 0.12 + abs(sin(t * 0.37 + h * 9.0)) * 0.5;
	p.x += sin(t * 0.7) * 0.4;
	float s = sin(t * 2.0 + h * 40.0), c = cos(t * 2.0 + h * 40.0);
	loc.yz = mat2(vec2(c, s), vec2(-s, c)) * loc.yz;
	loc.xy = mat2(vec2(s, c), vec2(-c, s)) * loc.xy;
	VERTEX = p + loc * step(h * 0.62 + 0.38, viento) * smoothstep(15.0, 11.0, distance(p.xz, cam.xz));
	tono = mix(vec3(0.24, 0.13, 0.04), vec3(0.20, 0.21, 0.05), fract(h * 7.0));
}
void fragment(){
	vec2 q = UV * 2.0 - 1.0;
	if (abs(q.x) > (1.0 - q.y * q.y) * 0.62) discard;
	ALBEDO = tono * (1.0 - 0.4 * smoothstep(0.08, 0.0, abs(q.x)));
	ROUGHNESS = 0.7;
}
