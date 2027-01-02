// SPDX-License-Identifier: AGPL-3.0-or-later
// Lluvia, agua en el suelo y viento, comunes a todos los materiales. Los valores los pone scripts/clima.gd.
// La técnica de charcos y ondas parte de Overcast (Alan Fischer, licencia MIT; ver CREDITOS.md).
global uniform float es_noche;
global uniform float mojado;     // 0 seco, 1 empapado
global uniform float lluvia;     // lo que cae ahora
global uniform float viento;     // 0 calma, 1 temporal
global uniform float racha;      // viento acumulado: TIME * viento daría un salto enorme al cambiar el tiempo

global uniform vec4 fosa;        // hueco que se está cavando: centro x, z y medios lados
global uniform float fosa_giro;

// Menos de 1 dentro del hueco; [param margen] lo agranda.
float en_fosa(vec2 xz, float margen){
	vec2 d = xz - fosa.xy;
	float c = cos(fosa_giro); float s = sin(fosa_giro);
	d = abs(vec2(c * d.x - s * d.y, s * d.x + c * d.y)) / (fosa.zw * margen);
	d *= d; d *= d;
	return d.x + d.y;
}

float azar12(vec2 p){ vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

// Pendiente que dejan las gotas en el agua quieta: anillos que se abren y mueren.
vec2 ondas(vec2 xz, float t0){
	vec2 s = vec2(0.0);
	for (int c = 0; c < 2; c++) {
		float f = float(c);
		vec2 q = xz * 3.0 + f * vec2(0.37, 0.61);
		vec2 celda = floor(q);
		float t = t0 / 0.7 + azar12(celda + f * 17.31);
		float edad = fract(t);
		vec2 k = celda + vec2(mod(floor(t), 997.0) * 0.731, f * 5.17);
		if (azar12(k) > lluvia) continue;
		vec2 d = fract(q) - (0.35 + 0.3 * vec2(azar12(k + 3.1), azar12(k + 7.7)));
		float r = length(d);
		float x = (r - edad * 0.32) * 40.0;
		s += d / max(r, 0.001) * cos(x) * exp(-x * x * 0.3) * (1.0 - edad) * (1.0 - edad);
	}
	return s;
}

// Balanceo de un árbol entero: nada en la base, más cuanto más alto. Entrada y salida en el mundo.
vec3 balanceo(vec3 w, float t){
	float h = clamp(w.y / 7.0, 0.0, 1.3);
	float a = sin(t * 0.9 + racha + w.x * 0.07 + w.z * 0.05) * 0.5 + 0.5;
	return vec3(0.9, 0.0, 0.42) * h * h * viento * (0.12 + 0.34 * a);
}
