# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Recursos
## Modelos y materiales compartidos. Comparte materiales para reducir cambios de estado en la GPU.

static var _escenas := {}
static var _mats := {}
static var _colores := {}


## Material del modelo -> [textura, tinte sobre la foto, rugosidad extra]
const TEX := {
	"ladrillo": ["ladrillo", Color(1, 1, 1)], "ladrillo2": ["ladrillo2", Color(.95, .95, .95)], "yeso": ["revoco", Color(1.05, .97, .84)], "caliza": ["revoco", Color(.95, .86, .7)],
	"torre": ["hormigon", Color(.7, .74, .82)], "hormigon": ["hormigon", Color(1.05, 1.05, 1.1)], "bajo": ["hormigon", Color(.62, .62, .66)], "piedra": ["revoco", Color(.86, .82, .75)],
	"techo": ["azotea", Color(1.1, 1.1, 1.1)], "teja": ["teja", Color(.8, .75, .75)], "madera": ["madera", Color(.8, .72, .66)], "tronco": ["corteza", Color(.7, .7, .72)],
	"hoja": ["hierba", Color(.3, .5, .15)], "hoja2": ["hierba", Color(.4, .6, .2)], "contenedor": ["azotea", Color(.25, .75, .45)], "granero": ["chapa", Color(1.3, 1.1, 1)],
	"tierra": ["tierra", Color(1.2, 1, .85)], "toldo": ["revoco", Color(.38, .05, .05)], "aparato": ["azotea", Color(2.0, 2.0, 2.0)],
	"lona": ["revoco", Color(1.1, 1.05, .9)], "antideslizante": ["azotea", Color(1.9, 1.9, 1.8)],
}
const MUROS := ["ladrillo", "ladrillo2", "yeso", "caliza", "torre", "hormigon"]
## Color medio de cada foto y metros reales que cubre.
const MEDIAS := {
	"asfalto": [.524, .508, .495, 4.04], "losa": [.5, .456, .402, 1.8], "ladrillo": [.417, .327, .295, 1.0], "ladrillo2": [.529, .425, .338, 1.5],
	"revoco": [.67, .638, .626, 2.0], "hormigon": [.552, .524, .438, 2.71], "hierba": [.592, .515, .35, 2.0], "tierra": [.302, .267, .216, 1.3],
	"corteza": [.372, .337, .25, 1.0], "teja": [.57, .313, .168, 2.5], "madera": [.473, .346, .223, 1.5], "chapa": [.416, .148, .09, 2.0], "azotea": [.337, .339, .33, 3.0], "asfalto2": [0.292, 0.226, 0.171, 2.2],
	"roca": [.486, .324, .194, 4.5], "hojarasca": [.568, .529, .366, 2.0], "cantos": [.484, .409, .319, 2.0], "arena": [.648, .586, .436, 1.5], "tarima": [.502, .375, .259, 1.7], "baldosa": [.476, .437, .42, 3.0],
}


## Ventanas: marco horneado de un escaneo y habitación falsa con profundidad detrás del cristal.
static func _ventana() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
uniform float noche = 0.0;
uniform sampler2D marcos : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap;
varying flat vec2 dato;
varying flat float base;
varying vec3 pw;
float h(float x){ return fract(sin(x * 91.7) * 4375.85); }
vec2 tam(int c){
	if (c == 1) return vec2(1.12, 2.3);
	if (c == 2) return vec2(2.62, 2.3);
	if (c == 4) return vec2(2.9, 3.0);
	if (c == 5) return vec2(5.4, 2.7);
	if (c == 6) return vec2(1.5, 1.6);
	return vec2(2.1, 2.3);
}
void vertex(){
	dato = UV2;
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	base = floor(dot(MODEL_MATRIX[3].xyz, vec3(1.37, 0.0, 2.91)));
}
void fragment(){
	int celda = int(floor(dato.x));
	float id = floor(dato.y);
	float r = h(id + base * 0.731);
	float r2 = h(id * 1.7 + base);
	bool tienda = celda == 5;
	vec2 t = tam(celda);
	if (tienda && r < 0.16) celda = 7;                       // cierre echado
	vec2 q = clamp(UV, 0.004, 0.996);
	vec2 a = (vec2(float(celda % 4), float(celda / 4)) + q) * vec2(0.25, 0.5);
	vec4 m = texture(marcos, a);
	float vidrio = 1.0 - m.a;
	// color de la carpintería: cada edificio, el suyo
	float k = h(base * 0.37);
	vec3 tinte = celda > 3 ? vec3(1.0) : (k < 0.4 ? vec3(7.5, 7.2, 6.6) : (k < 0.6 ? vec3(2.2, 1.3, 0.8) : (k < 0.75 ? vec3(0.9, 1.6, 1.3) : vec3(1.0))));
	// habitación: rayo contra una caja
	vec3 N = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 R = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 der = normalize(cross(vec3(0.0, 1.0, 0.0), N));
	vec3 d = vec3(dot(R, der), R.y, max(-dot(R, N), 0.02));
	vec3 p = vec3((UV.x - 0.5) * t.x, (0.5 - UV.y) * t.y, 0.0);
	float mx = tienda ? 3.4 : max(t.x * 0.5 + 0.7 * r2, 1.5);
	float su = tienda ? -1.45 : -1.45;
	float te = tienda ? 1.55 : 1.4;
	float fo = tienda ? 6.0 : 3.6 + r2;
	vec3 inv = 1.0 / (d + vec3(0.00001));
	float tx = ((d.x > 0.0 ? mx : -mx) - p.x) * inv.x;
	float ty = ((d.y > 0.0 ? te : su) - p.y) * inv.y;
	float tz = fo * inv.z;
	float tt = min(tx, min(ty, tz));
	vec3 g = p + d * tt;
	vec3 pared = mix(vec3(0.62, 0.55, 0.45), mix(vec3(0.40, 0.48, 0.52), vec3(0.60, 0.42, 0.36), h(id * 3.1)), h(id * 2.3 + 1.0));
	vec3 col;
	if (tt == ty) col = d.y > 0.0 ? vec3(0.72) : mix(vec3(0.22, 0.13, 0.08), vec3(0.28, 0.27, 0.26), step(0.5, r2)) * (0.85 + 0.15 * step(0.08, fract(g.x * 4.0)));
	else if (tt == tz) {
		col = pared;
		vec2 c = abs(vec2(g.x - (r2 - 0.5) * 2.0, g.y - 0.35)) - vec2(0.45, 0.32);     // cuadro
		float cu = max(c.x, c.y);
		if (cu < 0.0 && !tienda) col = cu > -0.05 ? vec3(0.08, 0.06, 0.05) : vec3(h(id), h(id + 3.0), h(id + 5.0)) * 0.5;
		if (abs(g.x + (r2 - 0.5) * 3.0) < 0.45 && g.y < 0.65 && !tienda) col = vec3(0.30, 0.22, 0.15);   // puerta
	} else col = pared * 0.8;
	// muebles o estanterías en planos intermedios
	float plano = tienda ? 1.6 : 2.3;
	vec3 e = p + d * (plano * inv.z);
	if (plano * inv.z < tt) {
		if (tienda) {
			float col1 = floor(e.x * 1.1 + r * 5.0);
			float alto = 0.1 + 0.55 * h(col1 + id);
			float fila = floor((e.y + 1.45) * 3.2);
			if (e.y < alto && fract(e.x * 1.1 + r * 5.0) < 0.82) {
				float ob = h(floor(e.x * 9.0) + fila * 17.0 + id);
				col = fract((e.y + 1.45) * 3.2) < 0.12 ? vec3(0.35) : mix(vec3(0.55, 0.18, 0.12), mix(vec3(0.75, 0.68, 0.5), vec3(0.15, 0.3, 0.45), h(ob * 7.0)), ob) * (0.6 + 0.5 * h(ob * 3.0));
				g = e;
			}
		} else {
			float w = abs(e.x - (r - 0.5) * 1.6);
			if ((w < 0.85 && e.y < -0.75) || (w < 0.95 && w > 0.75 && e.y < -0.6)) { col = mix(vec3(0.28, 0.12, 0.10), vec3(0.16, 0.22, 0.28), r2); g = e; }
			else if (abs(e.x + (r - 0.5) * 2.4) < 0.16 && e.y > -0.35 && e.y < -0.05) { col = vec3(2.4, 1.9, 1.2); g = e; }    // lámpara
		}
	}
	float lj = length(g - vec3(0.0, te - 0.3, tienda ? 2.5 : 1.7));
	vec3 calor = mix(vec3(1.0, 0.70, 0.40), vec3(0.85, 0.93, 1.0), tienda ? step(0.45, r2) : step(0.86, r));
	float enc = tienda ? step(0.3, r) : step(celda == 4 ? 0.52 : 0.6, r);
	vec3 dentro = col * calor * (1.5 / (0.5 + lj * lj * 0.55) + 0.12);
	// visillos y persianas pegados al cristal
	if (!tienda) {
		float ab = celda == 4 ? 0.62 : mix(0.14, 0.5, r2);
		float x = abs(UV.x - 0.5);
		float tela = smoothstep(ab, ab + 0.02, x);
		float pers = celda == 4 ? step(1.0 - UV.y, 1.0) * step(1.0 - h(id * 5.3) * 0.7, 1.0 - UV.y) * step(0.45, h(id * 9.1)) : 0.0;
		float plie = 0.72 + 0.28 * sin(UV.x * 90.0 + r * 9.0);
		dentro = mix(dentro, vec3(0.62, 0.56, 0.47) * calor * plie * (0.35 + 0.65 * (1.0 - UV.y)), tela * 0.92);
		dentro = mix(dentro, vec3(0.5) * calor * (0.6 + 0.4 * step(0.25, fract(UV.y * 34.0))), pers * 0.9);
	}
	float lum = mix(tienda ? 0.16 + 0.34 * enc : 0.10, enc * (tienda ? 1.7 : 0.55 + 0.75 * r2) + 0.012, noche);
	ALBEDO = m.rgb * tinte * m.a;
	float lejos = smoothstep(35.0, 130.0, -VERTEX.z);      // de lejos el relieve solo centellea
	NORMAL_MAP = texture(relieve, a).rgb;
	NORMAL_MAP_DEPTH = 1.0 - lejos;
	// la fachada de enfrente tapa el cielo en el reflejo
	vec3 Q = reflect(R, N);
	float qn = max(dot(Q, N), 0.04);
	float alto = pw.y + Q.y / qn * 21.0;
	float largo = dot(pw, der) + dot(Q, der) / qn * 21.0;
	float casa = floor(largo / 15.0) + floor(dot(pw, N) / 28.0) * 7.0;
	float cima = 13.0 + 24.0 * h(casa);
	float tapa = smoothstep(cima + 0.8, cima - 0.8, alto);
	vec3 pared2 = mix(vec3(0.34, 0.25, 0.19), vec3(0.40, 0.38, 0.35), h(casa + 4.0)) * mix(0.55, 1.0, clamp(alto / cima, 0.0, 1.0));
	vec2 hv = abs(fract(vec2(largo / 3.0, alto / 3.4)) - 0.5);
	pared2 *= mix(1.0, 0.28, step(hv.x, 0.24) * step(hv.y, 0.30) * (1.0 - lejos));
	float fres = 0.11 + 0.89 * pow(1.0 - clamp(dot(-R, N), 0.0, 1.0), 5.0);
	ROUGHNESS = mix(0.6, 0.04 + 0.12 * lejos, vidrio);
	SPECULAR = mix(0.4, mix(0.9, 0.12, tapa), vidrio);
	EMISSION = (dentro * lum * (1.0 - fres * 0.8) + pared2 * tapa * fres * 0.62 * (1.0 - noche)) * vidrio;
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("marcos", load("res://texturas/ventanas_c.png"))
	m.set_shader_parameter("relieve", load("res://texturas/ventanas_n.png"))
	return m


## Coche: volumen curvo con el detalle proyectado desde cuatro planos (lateral, planta, frente y zaga).
static func carroceria(c: Color, policia := false) -> ShaderMaterial:
	var k := ["carroceria", c, policia]
	if _colores.has(k):
		return _colores[k]
	if not _mats.has("_coche"):
		var s := Shader.new()
		s.code = """
shader_type spatial;
uniform vec3 pintura : source_color;
uniform float policia = 0.0;
uniform sampler2D plano : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detalle : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D luces : hint_default_black, filter_linear_mipmap;
global uniform float es_noche;
varying vec3 p;
varying vec3 n;
varying float roto;
instance uniform vec4 golpe0 = vec4(0.0);      // dónde ha recibido cada golpe y cuánto se ha hundido (metros)
instance uniform vec4 golpe1 = vec4(0.0);
instance uniform vec4 golpe2 = vec4(0.0);
instance uniform vec4 golpe3 = vec4(0.0);
vec3 hundir(vec3 v, vec4 g, inout float r){
	if (g.w < 0.001) return vec3(0.0);
	vec3 d = (v - g.xyz) * vec3(0.85, 0.75, 0.85);
	float f = exp(-dot(d, d) / (0.13 + g.w * 0.55));
	float frente = step(1.3, abs(g.z));
	// la chapa cede hacia dentro, con pliegues anchos, y el capó se levanta por detrás del golpe
	vec3 dentro = normalize(vec3(-g.x * mix(1.1, 0.25, frente), -0.10, -g.z * frente * 0.5 - 0.0001));
	float pliegue = 0.72 + 0.28 * sin(v.x * 7.0 + g.x * 5.0) * cos(v.y * 8.0 + v.z * 6.0);
	float lz = (abs(v.z) - 1.45) / 0.22; float lx = (v.x - g.x * 0.5) / 0.6;      // sin pow(): con base negativa da NaN
	float lomo = exp(-lz * lz - lx * lx) * frente * step(0.0, v.z * g.z) * smoothstep(0.70, 0.95, v.y);
	r += smoothstep(0.22, 0.95, f) * smoothstep(0.02, 0.16, g.w);
	return dentro * g.w * 1.35 * f * pliegue + vec3(0.0, lomo * g.w * 0.38, 0.0);
}
void vertex(){
	p = vec3(VERTEX.x, -VERTEX.z, VERTEX.y); n = vec3(NORMAL.x, -NORMAL.z, NORMAL.y);
	roto = 0.0;
	VERTEX += hundir(VERTEX, golpe0, roto) + hundir(VERTEX, golpe1, roto) + hundir(VERTEX, golpe2, roto) + hundir(VERTEX, golpe3, roto);
}
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void fragment(){
	//TAPA
	vec3 a = abs(normalize(n));
	const float ESC = 445.0 / 2048.0;
	vec2 uv; vec3 tu; vec3 tv;
	vec3 px = dFdx(p); vec3 py = dFdy(p);      // gradientes continuos entre proyecciones
	vec2 gx = vec2(length(px)) * ESC; vec2 gy = vec2(length(py)) * ESC;
	bool lado = false;
	if (p.y > 1.7 && n.y > 0.55 && a.y > a.z * 0.8) { uv = vec2(0.93 - p.x, 1530.0 / 445.0 + 1.1 - p.z); tu = vec3(-1.0, 0.0, 0.0); tv = vec3(0.0, 1.0, 0.0); }
	else if (p.y < -1.95 && n.y < -0.55 && a.y > a.z) { uv = vec2(p.x + 3.13, 1530.0 / 445.0 + 1.1 - p.z); tu = vec3(1.0, 0.0, 0.0); tv = vec3(0.0, 1.0, 0.0); }
	else if (a.z > (p.z > 1.0 ? 0.74 : 0.62) && p.z > 0.5) { uv = vec2(p.y + 2.3, 700.0 / 445.0 + 0.93 - p.x); tu = vec3(0.0, 0.0, -1.0); tv = vec3(1.0, 0.0, 0.0); }
	else { uv = vec2(p.y + 2.3, 1.55 - p.z); tu = vec3(0.0, 0.0, -1.0); tv = vec3(0.0, 1.0, 0.0); lado = true; }
	uv *= ESC;
	bool espejo = abs(p.x) > 0.93 && p.z > 0.9;
	vec4 c = espejo ? vec4(0.0, 0.0, 0.0, 1.0) : textureGrad(plano, uv, gx * vec2(1.0, 0.0), gy * vec2(0.0, 1.0));
	vec3 d = espejo ? vec3(0.5, 0.5, 0.27) : textureGrad(detalle, uv, gx * vec2(1.0, 0.0), gy * vec2(0.0, 1.0)).rgb;
	float l = espejo ? 0.0 : texture(luces, uv).r;
	vec3 base = pintura;
	if (policia > 0.5 && lado) {
		float b = smoothstep(0.52, 0.523, p.z) * (1.0 - smoothstep(0.76, 0.763, p.z));
		vec3 franja = vec3(0.01, 0.035, 0.22);
		vec2 t = vec2(sign(n.x) * (p.y - 0.18) * 0.62, -(p.z - 0.64) * 0.62);
		if (abs(t.x) < 0.42 && abs(t.y) < 0.09) franja = mix(franja, vec3(0.9), texture(plano, vec2(0.5, 655.0 / 2048.0) + t * ESC).r);
		base = mix(base, franja, b);
	}
	ALBEDO = mix(c.rgb, base, c.a);
	METALLIC = mix(0.0, 0.25, c.a) + (1.0 - c.a) * step(0.5, c.g) * step(c.r, 0.8) * 0.8;
	ROUGHNESS = mix(d.b, 0.32, c.a);
	SPECULAR = 0.6;
	CLEARCOAT = c.a;
	CLEARCOAT_ROUGHNESS = 0.03;
	vec2 g = (d.rg - 0.5) * 1.8;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tu * g.x + tv * g.y, 0.0)).xyz);
	if (roto > 0.02) {
		float r = min(roto, 1.0);
		// arañazos hasta la imprimación y el metal, cristales astillados y faros muertos
		vec3 z1 = texture(ruido, vec2(p.y * 0.16 + p.x * 0.10, p.z * 1.9 + p.x * 0.4)).rgb;
		vec3 z2 = texture(ruido, vec2(p.y + p.x * 0.7, p.z) * 1.3).rgb;
		float raya = z1.r * 0.55 + z2.g * 0.45;
		float pela = smoothstep(0.80 - r * 0.34, 0.84 - r * 0.34, raya) * c.a;
		vec3 chapa = mix(vec3(0.05, 0.048, 0.046), vec3(0.15, 0.145, 0.14), smoothstep(0.45, 0.6, z2.b));
		ALBEDO = mix(ALBEDO * mix(1.0, 0.55, r * smoothstep(0.35, 0.7, z2.r)), chapa, pela * 0.9);
		ROUGHNESS = mix(ROUGHNESS, 0.58, max(pela, r * 0.45));
		CLEARCOAT = c.a * (1.0 - r);
		if (c.a < 0.5 && p.z > 0.55) {
			float g1 = 1.0 - smoothstep(0.004, 0.018, abs(texture(ruido, vec2(p.y + p.x, p.z) * 0.9).r - 0.5));
			float g2 = 1.0 - smoothstep(0.004, 0.022, abs(texture(ruido, vec2(p.z, p.y - p.x) * 1.6 + 0.3).g - 0.5));
			float grieta = max(g1, g2) * smoothstep(0.1, 0.4, r);
			ALBEDO = mix(ALBEDO, vec3(0.50, 0.55, 0.57), grieta * 0.8);
			ROUGHNESS = mix(ROUGHNESS, 0.5, grieta);
		}
		vec3 plana = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = normalize(mix(NORMAL, plana * sign(dot(plana, NORMAL) + 0.0001), min(r * 1.2, 0.7)));
		l *= 1.0 - smoothstep(0.15, 0.5, r);
	}
	EMISSION = c.rgb * l * mix(0.05, c.g > 0.4 ? 5.0 : 2.2, es_noche);
	AO = mix(0.35, 1.0, smoothstep(0.15, 0.5, p.z));
	AO_LIGHT_AFFECT = 0.3;
}"""
		_mats["_coche"] = s
	var m := ShaderMaterial.new()
	m.shader = _mats["_coche"]
	m.set_shader_parameter("pintura", c)
	m.set_shader_parameter("policia", 1.0 if policia else 0.0)
	m.set_shader_parameter("plano", load("res://texturas/coche_c.png"))
	m.set_shader_parameter("detalle", load("res://texturas/coche_d.png"))
	m.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	m.set_shader_parameter("luces", load("res://texturas/coche_l.png"))
	_colores[k] = m
	return m


static func _foto(ruta: String, metros: float, rug: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(ruta + "_c.jpg")
	if ResourceLoader.exists(ruta + "_n.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(ruta + "_n.jpg")
	m.uv1_scale = Vector3.ONE / metros
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rug
	if not ResourceLoader.exists(ruta + "_r.jpg"):
		m.roughness = rug * .7
		return m
	var orm: Texture2D = load(ruta + "_r.jpg")
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = .4
	return m


## Fotografía repetida a su tamaño real; [param c] es el color medio que debe tener.
static func tex(c: Color, nombre: String, _metros := 0.0, rug := 1.0) -> StandardMaterial3D:
	var k := [c, nombre, rug]
	if not _colores.has(k):
		var d: Array = MEDIAS[nombre]
		var m := _foto("res://texturas/" + nombre, d[3], rug)
		m.albedo_color = Color(c.r / d[0], c.g / d[1], c.b / d[2])
		_colores[k] = m
	return _colores[k]


## Suelo con desgaste y agua (sombreadores/suelo.gdshader). [param segunda]: foto que asoma en las zonas rotas.
static func suelo(nombre: String, c: Color, opciones := {}, segunda := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Clima.sombreador("suelo")
	m.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	for k in 2:
		var n := nombre if k == 0 or segunda == "" else segunda
		var d: Array = MEDIAS[n]
		var s := "" if k == 0 else "2"
		m.set_shader_parameter("foto" + s, load("res://texturas/%s_c.jpg" % n))
		m.set_shader_parameter("relieve" + s, load("res://texturas/%s_n.jpg" % n))
		m.set_shader_parameter("metros" + s, d[3])
		var e: float = opciones.get("contraste", 1.0) if k == 0 else 1.0
		var t := Color(.115, .095, .07) if n == "tierra" else c
		m.set_shader_parameter("tinte" + s, Vector3(t.r / pow(d[0], e), t.g / pow(d[1], e), t.b / pow(d[2], e)))
	m.set_shader_parameter("datos", load("res://texturas/%s_r.jpg" % nombre))
	for k: String in opciones:
		m.set_shader_parameter(k, opciones[k])
	return m


static func _del_modelo(nombre: String, base: Material) -> Material:
	if nombre == "ventana":
		return _ventana()
	if nombre == "carroceria":
		return carroceria(Color(.3, .3, .32))
	if nombre.begins_with("ph_") and not ResourceLoader.exists("res://texturas/" + nombre + "_c.jpg"):      # vidrio de botellas y lámparas
		if "globe" in nombre or "lamp" in nombre:
			return brillo(Color(1, .86, .66), 1.6)
		var v := color(Color(.16, .03, .03) if "red" in nombre else Color(.07, .1, .05), .08)
		v.metallic = .3
		return v
	if nombre.begins_with("ph_"):
		return _foto("res://texturas/" + nombre, 1.0, 1.0)
	if nombre == "follaje":
		var f := ShaderMaterial.new()
		f.shader = Clima.sombreador("follaje")
		f.set_shader_parameter("foto", load("res://texturas/follaje_c.png"))
		return f
	if nombre == "tronco":
		var f := ShaderMaterial.new()
		f.shader = Clima.sombreador("tronco")
		f.set_shader_parameter("foto", load("res://texturas/tronco_c.jpg"))
		f.set_shader_parameter("relieve", load("res://texturas/tronco_n.jpg"))
		return f
	if nombre in MUROS or nombre in ["bajo", "piedra"]:
		var f := ShaderMaterial.new()
		f.shader = Clima.sombreador("muro")
		var d: Array = TEX[nombre]
		for k: Array in [["foto", "c"], ["relieve", "n"], ["datos", "r"]]:
			f.set_shader_parameter(k[0], load("res://texturas/%s_%s.jpg" % [d[0], k[1]]))
		f.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
		f.set_shader_parameter("tinte", Vector3(d[1].r, d[1].g, d[1].b))
		f.set_shader_parameter("metros", MEDIAS[d[0]][3])
		return f
	var c: Color = base.albedo_color if base is StandardMaterial3D else Color.WHITE
	var m: StandardMaterial3D
	if TEX.has(nombre):
		var d: Array = TEX[nombre]
		m = _foto("res://texturas/" + d[0], MEDIAS[d[0]][3], 1.0)
		m.albedo_color = d[1]
		m.vertex_color_use_as_albedo = nombre in MUROS
	else:
		m = base.duplicate()
		if nombre == "acero":      # inoxidable de la prisión
			m.metallic = .55
			m.roughness = .33
			m.albedo_color = c * .55
		if nombre in ["metal", "cristal", "reja"]:
			m.metallic = 0.4
			m.albedo_color = c * .4
			m.roughness = {"cristal": .06, "metal": .35, "reja": .5}[nombre]
	return m


static func material(nombre: String, base: Material) -> Material:
	if not _mats.has(nombre):
		_mats[nombre] = _del_modelo(nombre, base)
	return _mats[nombre]


static func pintura(c: Color) -> StandardMaterial3D:
	var k := ["pintura", c]
	if not _colores.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.35
		m.roughness = 0.28
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = 0.03
		_colores[k] = m
	return _colores[k]


## Mancha oscura de contacto: ancla personajes y coches al suelo sin coste de sombras.
static func sombra(ancho: float, largo: float, fuerza := 0.6) -> MeshInstance3D:
	if not _mats.has("_sombra"):
		var s := Shader.new()
		s.code = "shader_type spatial; render_mode unshaded, depth_draw_never, shadows_disabled; uniform float f = 0.6; void fragment(){ vec2 q = (UV - 0.5) * 2.0; float d = pow(pow(abs(q.x), 3.0) + pow(abs(q.y), 3.0), 0.333); ALBEDO = vec3(0.0); ALPHA = (1.0 - smoothstep(0.35, 1.0, d)) * f; }"
		var m := ShaderMaterial.new()
		m.shader = s
		_mats["_sombra"] = m
	var q := PlaneMesh.new()
	q.size = Vector2(ancho, largo)
	q.material = _mats["_sombra"]
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position.y = 0.03
	mi.visibility_range_end = 60.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Luz de los faros pintada en el suelo; vale para todo el tráfico sin luces dinámicas.
static func haz_faros() -> MeshInstance3D:
	if not _mats.has("_haz"):
		var s := Shader.new()
		s.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled; void fragment(){ float y = 1.0 - UV.y; float x = abs(UV.x - 0.5) * 2.0; float a = (1.0 - smoothstep(0.0, 0.3 + y * 0.7, x)) * smoothstep(0.0, 0.3, y) * pow(1.0 - y, 1.1); ALBEDO = vec3(1.0, 0.9, 0.68); ALPHA = a * 0.14; }"
		var m := ShaderMaterial.new()
		m.shader = s
		_mats["_haz"] = m
	var q := PlaneMesh.new()
	q.size = Vector2(7, 15)
	q.material = _mats["_haz"]
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, .1, -9.6)
	mi.visibility_range_end = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Caja con coordenadas de textura en metros.
static func malla_caja(t: Vector3, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var u := Vector3.RIGHT if n.x == 0.0 else Vector3.BACK * -signf(n.x)
		if n == Vector3.FORWARD:
			u = Vector3.LEFT
		var v := n.cross(u)
		var tu := absf(u.dot(t)) / 2.0
		var tv := absf(v.dot(t)) / 2.0
		var o := n * absf(n.dot(t)) / 2.0
		for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_normal(n)
			st.set_uv(Vector2(q.x * tu, -q.y * tv))
			st.add_vertex(o + u * q.x * tu + v * q.y * tv)
	st.generate_tangents()
	st.set_material(mat)
	return st.commit()


## Variante de la carrocería sin la tapa del maletero ([param tapa] falso) o solo con ella.
static func carroceria_abierta(base: ShaderMaterial, tapa: bool) -> ShaderMaterial:
	var k := "_coche_tapa" if tapa else "_coche_sin_tapa"
	if not _mats.has(k):
		var s := Shader.new()
		s.code = (_mats["_coche"] as Shader).code.replace("//TAPA", "if (%s(p.y < -1.45 && p.z > 0.80 && abs(p.x) < 0.72)) discard;" % ("!" if tapa else ""))
		if tapa:
			s.code = s.code.replace("shader_type spatial;", "shader_type spatial; render_mode cull_disabled;")
		_mats[k] = s
	var m: ShaderMaterial = base.duplicate()
	m.shader = _mats[k]
	return m


## Lunas que dejan ver el interior: un punto sí y otro no, que en pantalla parece cristal tintado y no cuesta transparencias.
static func carroceria_lunas(base: ShaderMaterial) -> ShaderMaterial:
	if not _mats.has("_coche_lunas"):
		var s := Shader.new()
		s.code = (_mats["_coche"] as Shader).code.replace("shader_type spatial;", "shader_type spatial; render_mode cull_disabled;").replace("	float l = espejo ?", "	if (!espejo && c.a < 0.5 && p.z > 0.88 && p.z < 1.40 && abs(p.y) < 1.75 && dot(c.rgb, vec3(0.33)) < 0.09 && (!FRONT_FACING || mod(floor(FRAGCOORD.x), 2.0) + mod(floor(FRAGCOORD.y), 2.0) > 0.5)) discard;\n	float l = espejo ?").replace("	AO = mix(", "	if (!FRONT_FACING) { ALBEDO = vec3(0.03); METALLIC = 0.0; ROUGHNESS = 0.9; EMISSION = vec3(0.0); CLEARCOAT = 0.0; }\n	AO = mix(")
		_mats["_coche_lunas"] = s
	var m: ShaderMaterial = base.duplicate()
	m.shader = _mats["_coche_lunas"]
	return m


static func luna() -> StandardMaterial3D:
	if not _mats.has("_luna"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(.05, .08, .1, .28)
		m.roughness = .05
		m.metallic_specular = .8
		_mats["_luna"] = m
	return _mats["_luna"]


static func caja_suelta(t: Vector3, c: Color, rug := .8) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malla_caja(t, color(c, rug))
	return m


static var _mancha: GradientTexture2D


static func mancha() -> GradientTexture2D:
	if _mancha == null:
		_mancha = GradientTexture2D.new()
		_mancha.fill = GradientTexture2D.FILL_RADIAL
		_mancha.fill_from = Vector2(.5, .5)
		_mancha.fill_to = Vector2(.5, .02)
		_mancha.gradient = Gradient.new()
		_mancha.gradient.set_color(0, Color(1, 1, 1, 1))
		_mancha.gradient.set_color(1, Color(1, 1, 1, 0))
	return _mancha


static func cono() -> Node3D:
	var n := Node3D.new()
	for k: Array in [[.02, .17, .62, .34, Color(.75, .16, .02)], [.075, .11, .12, .40, Color(.8, .8, .78)], [.2, .2, .04, .02, Color(.05, .05, .05)]]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = k[0]
		c.bottom_radius = k[1]
		c.height = k[2]
		c.radial_segments = 14
		c.material = color(k[4], .5)
		m.mesh = c
		m.position.y = k[3]
		n.add_child(m)
	return n


static func color(c: Color, rug := 0.85) -> StandardMaterial3D:
	var k := [c, rug]
	if not _colores.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rug
		_colores[k] = m
	return _colores[k]


static func brillo(c: Color, fuerza := 1.0, alfa := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * fuerza, c.g * fuerza, c.b * fuerza, alfa)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alfa < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Reparte las copias en trozos grandes para que la GPU descarte lo que no se ve.
static func repetir_trozos(padre: Node3D, nombre: String, sitios: Array[Transform3D], lado := 168.0, alcance := 0.0) -> void:
	var g := {}
	for s in sitios:
		var k := Vector2i(floori((s.origin.x + 252.0) / lado), floori((s.origin.z + 252.0) / lado))
		if not g.has(k):
			g[k] = [] as Array[Transform3D]
		g[k].append(s)
	for k in g:
		repetir(padre, nombre, g[k], [] as Array[Color], "", alcance)


static func modelo(nombre: String, colores := {}) -> Node3D:
	if not _escenas.has(nombre):
		_escenas[nombre] = load("res://modelos/%s.glb" % nombre)
	var n: Node3D = _escenas[nombre].instantiate()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if nombre == "coche" or nombre == "persona":
			m.visibility_range_end = 110.0
			m.visibility_range_end_margin = 8.0
		for i in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(i)
			var nom := base.resource_name
			m.set_surface_override_material(i, _color_de(nom, colores[nom]) if colores.has(nom) else material(nom, base))
	return n


static func _color_de(nom: String, c: Color) -> Material:
	return pintura(c) if nom == "pintura" else carroceria(c, c.a < .5) if nom == "carroceria" else (tex(c, TEX[nom][0]) if TEX.has(nom) else color(c))


## Dibuja muchas copias de un modelo en una sola llamada por superficie.
static func repetir(padre: Node3D, nombre: String, sitios: Array[Transform3D], tintes: Array[Color] = [], parte := "", alcance := 0.0) -> void:
	if sitios.is_empty():
		return
	var n := modelo(nombre)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if parte and String(m.name) != parte:
			continue
		var malla: ArrayMesh = m.mesh.duplicate()
		for i in malla.get_surface_count():
			malla.surface_set_material(i, m.get_surface_override_material(i))
		var mi := multiplicar(padre, malla, sitios, m.transform, tintes)
		if alcance > 0.0:
			mi.visibility_range_end = alcance
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.free()


static func multiplicar(padre: Node3D, malla: Mesh, sitios: Array[Transform3D], local := Transform3D.IDENTITY, tintes: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tintes.is_empty()
	mm.mesh = malla
	mm.instance_count = sitios.size()
	for i in sitios.size():
		mm.set_instance_transform(i, sitios[i] * local)
		if not tintes.is_empty():
			mm.set_instance_color(i, tintes[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	padre.add_child(mi)
	return mi


## Planta de jardinera: ramilletes cruzados con el mismo follaje que los árboles.
static func mata() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for k in 9:
		var g := r.randf() * PI
		var o := Vector3(r.randf_range(-.46, .46), .62, r.randf_range(-.07, .07))
		var u := Vector3(cos(g), 0, sin(g)) * r.randf_range(.26, .36)
		var h := r.randf_range(.5, .72)
		for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(.5 + v.x * .5, v.y * .5))
			st.set_normal(Vector3(u.x * (v.x - .5), .7, u.z * (v.x - .5)).normalized())
			var s := lerpf(.95, .5, v.y)
			st.set_color(Color(s, s, s))
			st.add_vertex(o + u * (v.x * 2.0 - 1.0) + Vector3(0, (.5 - v.y) * h, 0))
	st.set_material(material("follaje", null))
	return st.commit()


## Enciende o apaga ventanas, farolas y faros.
static func poner_noche(si: bool) -> void:
	modelo("edificio_a").free()
	modelo("farola").free()
	modelo("coche").free()
	modelo("semaforo").free()
	modelo("edificio_e").free()
	modelo("parada").free()
	RenderingServer.global_shader_parameter_set("es_noche", 1.0 if si else 0.0)
	(_mats["ventana"] as ShaderMaterial).set_shader_parameter("noche", 1.0 if si else 0.0)
	for k in ["luz", "faro", "piloto", "ambar", "neon", "rojo", "azul"]:
		if not _mats.has(k):
			continue
		var m: StandardMaterial3D = _mats[k]
		m.emission_enabled = si or k in ["ambar", "luz"]
		m.emission = m.albedo_color
		m.emission_energy_multiplier = {"luz": 3.0, "faro": 4.0, "piloto": 2.5, "ambar": 2.0, "neon": 3.0}.get(k, 0.6) * (1.0 if si else 0.4)
