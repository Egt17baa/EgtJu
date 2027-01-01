# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Objetos
## Lo que el protagonista lleva encima: qué es cada cosa, para qué sirve y qué pasa al usarla.

const TIPOS := {
	"herramienta": ["Herramientas", Color(.16, .42, .72)], "arma": ["Armas", Color(.66, .16, .16)], "cura": ["Curas", Color(.16, .52, .33)],
	"comida": ["Comida y bebida", Color(.72, .44, .12)], "noche": ["Equipo de noche", Color(.36, .26, .58)], "llaves": ["Tus vehículos", Color(.14, .48, .52)],
}
## nombre, tipo, para qué sirve, verbo del botón
const QUE := {
	"prismaticos": ["Prismáticos", "herramienta", "Acercan la vista y dicen qué es y a qué distancia está lo que miras. Andar o volver a usarlos los guarda.", "Mirar lejos"],
	"linterna": ["Linterna", "herramienta", "Alumbra lo que tienes delante. De noche también te delata: te ven desde más lejos.", "Encender o apagar"],
	"cuchillo": ["Cuchillo", "arma", "En una pelea, tus golpes hacen el doble de daño. Si alguien te lo ve en la mano, se asusta y llama a la policía.", "Empuñar o guardar"],
	"botiquin": ["Botiquín", "cura", "Te cura del todo. Se gasta al usarlo.", "Curarte"],
	"bocadillo": ["Bocadillo", "comida", "Te recupera media salud. Se gasta al comerlo.", "Comer"],
	"cafe": ["Café para llevar", "comida", "Durante minuto y medio corres sin cansarte. Se gasta al beberlo.", "Beber"],
	"ropa": ["Ropa oscura", "noche", "Esta noche te ven desde menos lejos. Te la pones sola al salir a cazar.", ""],
	"inhibidor": ["Inhibidor", "noche", "Esta noche las cámaras alcanzan menos. Se enciende solo al salir a cazar.", ""],
	"limpieza": ["Lejía y guantes", "noche", "Esta noche no dejas restos en la escena. Se usa sola al salir a cazar.", ""],
	"lancha": ["Lancha", "llaves", "Rápida y ruidosa. Está amarrada en el pantalán de Nueva Almudena.", "Ver en el mapa"],
	"velero": ["Velero", "llaves", "Silencioso: depende del viento. Está amarrado en el pantalán de Nueva Almudena.", "Ver en el mapa"],
	"yate": ["Yate", "llaves", "Grande y cómodo. Está amarrado en el pantalán de Nueva Almudena.", "Ver en el mapa"],
	"avioneta": ["Avioneta", "llaves", "Necesita pista para despegar. Está aparcada en el aeroclub.", "Ver en el mapa"],
	"helicoptero": ["Helicóptero", "llaves", "Sube en vertical y se posa en las azoteas. Está en el helipuerto del aeropuerto.", "Ver en el mapa"],
}
const DE_INICIO := {"prismaticos": 1, "linterna": 1, "cuchillo": 1}
const RAPIDOS := ["herramienta", "arma", "cura", "comida"]        ## Tipos que caben en el acceso rápido.
const TOPE := 5
## Lo que se vende: comercio -> [id, precio]
const TIENDAS := {"cafeteria": [["cafe", 3]], "super": [["bocadillo", 6], ["botiquin", 18]]}


static var _iconos := {}


## Se guardan: lo que se dibuja a mano tiene que seguir vivo hasta que se pinta el fotograma.
static func icono(id: String) -> Texture2D:
	if not _iconos.has(id):
		_iconos[id] = load("res://iconos/%s.svg" % id)
	return _iconos[id]


static func color(id: String) -> Color:
	return TIPOS[QUE[id][1]][1]


## Todo lo que tiene ahora: [id, cuántos], ordenado por tipo.
static func lista(n: Nivel) -> Array:
	var r := []
	for id: String in QUE:
		var k := int(Juego.objetos.get(id, 0))
		if id in Juego.mochila or (n is Noche and id in (n as Noche).extra) or id in Juego.barcos or id in Juego.aeronaves:
			k = 1
		if k > 0:
			r.append([id, k])
	return r


static func dar(id: String) -> bool:
	if int(Juego.objetos.get(id, 0)) >= TOPE:
		return false
	Juego.objetos[id] = int(Juego.objetos.get(id, 0)) + 1
	return true


static func _gastar(id: String) -> void:
	Juego.objetos[id] = int(Juego.objetos.get(id, 0)) - 1
	if Juego.objetos[id] <= 0:
		Juego.objetos.erase(id)


## Devuelve si ha servido de algo.
static func usar(id: String, j: Jugador) -> bool:
	if int(Juego.objetos.get(id, 0)) <= 0:
		UI.aviso("No te queda: %s." % (QUE[id][0] as String).to_lower() if QUE.has(id) else "No llevas nada a mano.")
		return false
	if j.coche and id in ["prismaticos", "linterna", "cuchillo"]:
		UI.aviso("Aquí dentro no puedes usarlo.")
		return false
	if j.cae or j.trabajo or j.carga or j.nada:
		UI.aviso("Ahora tienes las manos ocupadas.")
		return false
	match id:
		"prismaticos":
			j.mirar_lejos(not j.mira)
		"linterna":
			j.alumbrar(not j.linterna)
		"cuchillo":
			j.empunar(not j.cuchillo)
		"botiquin":
			if j.salud >= .99:
				UI.aviso("No estás herido.")
				return false
			j.salud = 1.0
			_gastar(id)
			UI.aviso("Como nuevo.")
		"bocadillo":
			if j.salud >= .99:
				UI.aviso("No tienes hambre.")
				return false
			j.salud = minf(1.0, j.salud + .5)
			_gastar(id)
			UI.aviso("Mejor.")
		"cafe":
			j.aguante = 1.0
			j.brio = 90.0
			_gastar(id)
			UI.aviso("Café solo. Durante un rato no te cansas.")
	return true
