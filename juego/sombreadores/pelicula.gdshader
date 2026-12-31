// SPDX-License-Identifier: AGPL-3.0-or-later
// Viñeta y grano muy leves; sin leer la pantalla, casi gratis en móvil.
shader_type canvas_item;
float h(vec2 p){ vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment(){
	vec2 q = UV * 2.0 - 1.0;
	float v = smoothstep(0.55, 1.75, dot(q, q)) * 0.34;
	COLOR = vec4(vec3(0.0), v + h(FRAGCOORD.xy + fract(TIME) * 311.0) * 0.035);
}
