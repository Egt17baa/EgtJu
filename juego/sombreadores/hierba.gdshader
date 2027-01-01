// SPDX-License-Identifier: AGPL-3.0-or-later
// Briznas alrededor de la cámara: el mismo puñado de matas da la vuelta al llegar al borde.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "clima.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float lado = 24.0;
uniform float suelo = 0.07;
uniform vec4 calvas[4];               // rectángulos sin hierba: x, z, medio ancho, medio fondo
uniform vec2 verdes[8];               // centros de las manzanas verdes; si usa_verdes es 0, todo es prado
uniform float usa_verdes = 0.0;
uniform sampler2D campo : filter_linear, repeat_disable;   // altura y densidad de hierba del valle
uniform vec4 campo_en = vec4(0.0);     // x y z de la esquina, ancho y fondo; ancho 0 = no hay
varying float alto;
varying vec3 tono;
void vertex(){
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 loc = VERTEX - o;
	vec2 p = cam.xz + mod(o.xz - cam.xz, lado) - lado * 0.5;
	float r = texture(ruido, p / 9.0).r;
	float k = smoothstep(lado * 0.5, lado * 0.30, distance(p, cam.xz)) * smoothstep(0.12, 0.45, r);
	float base = suelo;
	if (usa_verdes > 0.5) {
		float s = 0.0;
		for (int i = 0; i < 8; i++) { vec2 d = abs(p - verdes[i]); s = max(s, step(max(d.x, d.y), 21.2)); }
		if (campo_en.z > 0.0 && p.x < -262.0) {
			vec2 f = texture(campo, (p - campo_en.xy) / campo_en.zw).rg;
			base = f.x;
			s = f.y * 1.5;
		}
		k *= s;
	}
	for (int i = 0; i < 4; i++) { vec2 d = abs(p - calvas[i].xy) - calvas[i].zw; k *= step(0.0, max(d.x, d.y)); }
	k *= step(1.0, en_fosa(p, 1.5));
	alto = UV.y;
	float v = sin(TIME * (1.6 + viento * 2.5) + p.x * 0.8 + p.y * 0.5) * 0.5 + 0.5;
	vec3 q = loc * k * (0.6 + 0.8 * r);
	q.xz += vec2(0.9, 0.42) * alto * alto * k * (0.02 + viento * (0.05 + 0.10 * v));
	VERTEX = vec3(p.x, base, p.y) + q;
	if (k < 0.02) VERTEX = vec3(0.0, -50.0, 0.0);
	tono = mix(vec3(0.075, 0.135, 0.032), vec3(0.17, 0.20, 0.065), texture(ruido, p / 31.0).g * 0.8 + fract(o.x * 7.7) * 0.25);
	NORMAL = normalize(vec3(NORMAL.x * 0.35, 1.0, NORMAL.z * 0.35));
}
void fragment(){
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = tono * mix(0.38, 1.25, alto) * mix(1.0, 0.75, mojado);
	ROUGHNESS = mix(0.75, 0.35, mojado);
	SPECULAR = 0.3;
	BACKLIGHT = tono * 0.7 * alto;
}
