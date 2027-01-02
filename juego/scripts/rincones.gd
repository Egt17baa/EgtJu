# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Rincones
extends Node3D
## Sonidos con sitio: el murmullo de las terrazas, los pájaros o los grillos de los parques y algún perro de madrugada.
## Solo hay tres altavoces, que se mudan al rincón más cercano: cuesta lo mismo con cinco rincones que con cincuenta.

const CALLA := 90.0      # segundos que la gente baja la voz cuando pasa algo grave cerca

var c: Ciudad
var terrazas: Array[Dictionary] = []
var parques: Array[Vector3] = []
var mesa := _altavoz(3.5, 32.0)
var arbol := _altavoz(9.0, 75.0)
var perro := _altavoz(14.0, 110.0)
var susto := 0.0
var reloj := 0.0
var ladrido := 20.0


func _init(ciudad: Ciudad) -> void:
	c = ciudad
	for d: Dictionary in c.puertas:
		if d.get("clase", "") in ["cafeteria", "bar"]:
			terrazas.append(d)
	for b: Vector2i in Ciudad.PARQUE:
		parques.append(Ciudad.centro(b) + Vector3.UP * 4.0)


func _altavoz(cerca: float, lejos: float) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.unit_size = cerca
	v.max_distance = lejos
	v.attenuation_filter_cutoff_hz = 9000.0
	add_child(v)
	return v


## Ha pasado algo grave aquí: las terrazas se callan y luego vuelven poco a poco.
func sobresalto(p: Vector3) -> void:
	if c.jugador and p.distance_to(c.jugador.global_position) < 90.0:
		susto = CALLA


static func mas_cerca(lista: Array[Vector3], p: Vector3) -> Vector3:
	var m := Vector3.INF
	for x in lista:
		if x.distance_squared_to(p) < m.distance_squared_to(p) or m == Vector3.INF:
			m = x
	return m


## Volumen del murmullo: a la hora del café y de las copas hay gente; con lluvia o con miedo, no.
static func gente(hora: float, lluvia: float, asustados: float) -> float:
	hora = fposmod(hora, 24.0)      # la noche cuenta las horas de madrugada como 25, 26…
	var g := 0.0
	if hora >= 7.5 and hora < 22.0:
		g = 1.0 if (hora < 11.5 or (hora > 13.0 and hora < 15.5) or hora > 18.0) else .6
	elif hora >= 22.0 or hora < 1.0:
		g = .5
	return g * (1.0 - .8 * clampf(lluvia, 0.0, 1.0)) * (1.0 - clampf(asustados / CALLA * 1.6, 0.0, 1.0))


func _process(dt: float) -> void:
	susto = maxf(susto - dt, 0.0)
	reloj -= dt
	ladrido -= dt
	if reloj > 0.0 or c.jugador == null:
		return
	reloj = .5
	var p := c.jugador.global_position
	var fuera := c.dentro == null
	var lluvia: float = c.clima.a.lluvia if c.clima else 0.0
	var mesas: Array[Vector3] = []
	for d in terrazas:
		if absf(d.tienda.x - p.x) < 40.0 and absf(d.tienda.z - p.z) < 40.0 and c.abierta(d):
			mesas.append(d.tienda)
	_poner(mesa, mas_cerca(mesas, p), "murmullo", gente(Juego.hora, lluvia, susto) if fuera else 0.0, -3.0)
	var de_noche := Juego.hora > 20.5 or Juego.hora < 6.0
	_poner(arbol, mas_cerca(parques, p), "grillos" if de_noche else "pajaros", (1.0 - .9 * clampf(lluvia, 0.0, 1.0)) if fuera else 0.0, -5.0)
	if ladrido <= 0.0:
		ladrido = randf_range(35.0, 90.0)
		if fuera and (Juego.hora > 22.0 or Juego.hora < 6.0):
			perro.global_position = p + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(35.0, 60.0)
			perro.stream = Sonido.pista("perro")
			perro.pitch_scale = randf_range(.9, 1.1)
			perro.play()


func _poner(v: AudioStreamPlayer3D, donde: Vector3, que: String, cuanto: float, db: float) -> void:
	if cuanto < .03 or donde == Vector3.INF or donde.distance_to(c.jugador.global_position) > v.max_distance:
		if v.playing:
			v.stop()
		return
	v.global_position = donde
	v.volume_db = db + linear_to_db(cuanto)
	var s := Sonido.pista(que, true)
	if v.stream != s or not v.playing:
		v.stream = s
		v.play(randf() * s.get_length())
