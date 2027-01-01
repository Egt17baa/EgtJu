# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Ruta extends RefCounted
## Destino marcado en el mapa y el camino hasta él: por las calles en la ciudad y por la rejilla fuera de ella.

const LLEGADA := 9.0
var nivel: Ciudad
var destino := Vector3.INF
var nombre := ""
var puntos := PackedVector2Array()
var _grafo := AStar2D.new()
var _t := 0.0
var _directo := false          ## Iba volando o navegando: al bajarse hay que buscar las calles.


func _init(n: Ciudad) -> void:
	nivel = n
	for c in _cruces():
		_grafo.add_point(_id(c), _plano(Ciudad.cruce(c)))
	for c in _cruces():
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var v := Ciudad.vecino(c, d)
			if v != Ciudad.NINGUNO:
				_grafo.connect_points(_id(c), _id(v))


static func _cruces() -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	for i in 20:
		for j in 12:
			if Ciudad.hay_cruce(Vector2i(i, j)):
				r.append(Vector2i(i, j))
	return r


static func _id(c: Vector2i) -> int:
	return c.x * 32 + c.y


static func _plano(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func activa() -> bool:
	return destino != Vector3.INF


func marcar(p: Vector3, que: String) -> void:
	destino = p
	nombre = que
	_t = 0.0
	calcular()


func quitar() -> void:
	destino = Vector3.INF
	nombre = ""
	puntos = PackedVector2Array()


func metros() -> float:
	var s := 0.0
	for i in puntos.size() - 1:
		s += puntos[i].distance_to(puntos[i + 1])
	return s


## Zona por la que se viaja: ciudad (calles), valle, aeropuerto o agua.
static func _zona(p: Vector3) -> String:
	if p.x < Campo.ESTE:
		return "valle"
	if p.z > Aeropuerto.NORTE and p.x < Ciudad.MEDIO + 2.0:
		return "aeropuerto"
	if p.x < Ciudad.MEDIO + 2.0 or (p.x > Costa.PUENTE_B - 2.0 and p.x < Costa.ORILLA and absf(p.z) < Costa.FONDO + 2.0) or Costa.en_puente(p):
		return "calles"
	return "agua"


func calcular() -> void:
	puntos = entre(nivel.jugador.global_position, destino) if activa() else PackedVector2Array()


func entre(a: Vector3, b: Vector3) -> PackedVector2Array:
	var za := _zona(a)
	var zb := _zona(b)
	var en_vuelo := nivel.jugador.coche is Aeronave or nivel.jugador.coche is Barco
	if en_vuelo or za == "agua" or zb == "agua":
		return PackedVector2Array([_plano(a), _plano(b)])
	if za == zb and za != "calles":
		return _a_pie(a, b)
	var r := PackedVector2Array()
	var desde := a
	var hasta := b
	var cola := PackedVector2Array()
	if za != "calles":
		desde = _paso(za)
		r.append_array(_a_pie(a, desde))
	if zb != "calles":
		hasta = _paso(zb)
		cola = _a_pie(hasta, b)
	r.append_array(_por_calles(desde, hasta))
	r.append_array(cola)
	return r


func _paso(z: String) -> Vector3:
	return Vector3(-256, 0, 84) if z == "valle" else Vector3(Aeropuerto.ACCESO_X, 0, 256)


func _a_pie(a: Vector3, b: Vector3) -> PackedVector2Array:
	var r := PackedVector2Array()
	var c := nivel.camino(a, b)
	# la rejilla da un punto cada 2 m: bastan los que cambian de rumbo
	for i in c.size():
		if i == 0 or i == c.size() - 1 or not (c[i] - c[i - 1]).normalized().is_equal_approx((c[i + 1] - c[i]).normalized()):
			r.append(_plano(c[i]))
	if r.is_empty():
		r = PackedVector2Array([_plano(a), _plano(b)])
	return r


## Engancha un punto suelto a la calle más cercana como nodo temporal.
func _enganchar(p: Vector3, id: int) -> Array:
	var costa := Ciudad.costera(p)
	var x0 := 13 if costa else 0
	var x1 := 18 if costa else 9
	var z0 := 2 if costa else 0
	var z1 := 7 if costa else 9
	var o := Ciudad.cruce(Vector2i.ZERO)
	var u := (p.x - o.x) / Ciudad.PASO
	var v := (p.z - o.z) / Ciudad.PASO
	var i := clampi(roundi(u), x0, x1)
	var j := clampi(roundi(v), z0, z1)
	var a: Vector2i
	var b: Vector2i
	var q: Vector2
	if Costa.en_puente(p):
		a = Ciudad.CABEZA_A
		b = Ciudad.CABEZA_B
		q = Vector2(p.x, Costa.PUENTE_Z)
	elif absf(u - i) < absf(v - j):      # calle de norte a sur
		var k := clampi(floori(v), z0, z1 - 1)
		a = Vector2i(i, k)
		b = Vector2i(i, k + 1)
		q = Vector2(o.x + i * Ciudad.PASO, clampf(p.z, o.z + z0 * Ciudad.PASO, o.z + z1 * Ciudad.PASO))
	else:
		var k := clampi(floori(u), x0, x1 - 1)
		a = Vector2i(k, j)
		b = Vector2i(k + 1, j)
		q = Vector2(clampf(p.x, o.x + x0 * Ciudad.PASO, o.x + x1 * Ciudad.PASO), o.z + j * Ciudad.PASO)
	_grafo.add_point(id, q)
	_grafo.connect_points(id, _id(a))
	_grafo.connect_points(id, _id(b))
	return [a, b]


func _por_calles(a: Vector3, b: Vector3) -> PackedVector2Array:
	var ea := _enganchar(a, 9001)
	var eb := _enganchar(b, 9002)
	if ea == eb:
		_grafo.connect_points(9001, 9002)
	var r := PackedVector2Array([_plano(a)])
	r.append_array(_grafo.get_point_path(9001, 9002))
	r.append(_plano(b))
	_grafo.remove_point(9001)
	_grafo.remove_point(9002)
	return r


## Recorta lo ya andado, recalcula si te sales y avisa al llegar.
func seguir(dt: float) -> void:
	if not activa():
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = .4
	var p := _plano(nivel.jugador.global_position)
	if p.distance_to(_plano(destino)) < LLEGADA:
		UI.aviso("Has llegado: %s." % nombre)
		quitar()
		return
	var directo := nivel.jugador.coche is Aeronave or nivel.jugador.coche is Barco
	if puntos.size() < 2 or directo or _directo:
		_directo = directo
		calcular()
		return
	var mejor := 0
	var dist := INF
	var donde := p
	for i in mini(puntos.size() - 1, 12):
		var q := Geometry2D.get_closest_point_to_segment(p, puntos[i], puntos[i + 1])
		if q.distance_to(p) < dist:
			dist = q.distance_to(p)
			mejor = i
			donde = q
	if dist > 24.0:
		calcular()
		return
	puntos = puntos.slice(mejor)
	puntos[0] = donde
