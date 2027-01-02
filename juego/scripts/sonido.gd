# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Efectos con reserva de voces y ambiente en bucle.

var voces: Array[AudioStreamPlayer] = []
var ambiente := AudioStreamPlayer.new()
var latido := AudioStreamPlayer.new()
var agua := AudioStreamPlayer.new()
var aire := AudioStreamPlayer.new()
var habla := AudioStreamPlayer.new()
var cola: Array[String] = []          ## Locuciones que faltan por sonar.
var sin_voz := {}                     ## Frases sin locución (lo revisan las pruebas).
var voces_activas := true
var db_ambiente := -8.0
var cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voces.append(v)
	add_child(ambiente)
	add_child(latido)
	add_child(habla)
	add_child(agua)
	add_child(aire)
	habla.finished.connect(_siguiente_locucion)
	voces_activas = Juego.ajuste("voces", true)
	latido.stream = pista("latido", true)
	latido.volume_db = -60


func pista(nombre: String, bucle := false) -> AudioStream:
	var clave := nombre + str(bucle)
	if not cache.has(clave):
		var ogg := "res://sonidos/%s.ogg" % nombre
		if ResourceLoader.exists(ogg):
			var o: AudioStreamOggVorbis = load(ogg).duplicate()
			o.loop = bucle
			cache[clave] = o
			return o
		var s: AudioStreamWAV = load("res://sonidos/%s.wav" % nombre).duplicate()
		if bucle:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		cache[clave] = s
	return cache[clave]


func tocar(nombre: String, db := 0.0, tono := 1.0) -> void:
	for v in voces:
		if not v.playing:
			v.stream = pista(nombre)
			v.volume_db = db
			v.pitch_scale = tono
			v.play()
			return


## Cuánto bulle la calle según el barrio y la hora: cambia el volumen y el brillo del rumor de fondo, sin más pistas.
const BULLICIO := {
	"Gran Vía": 2.5, "La Torre": 1.5, "Ensanche Norte": 1.0, "Paseo del Mar": 1.0, "Las Letras": 0.0, "La Marina": 0.0, "Malasombra": -1.0, "Puerto Gris": -1.5, "Almacenes": -2.0,
	"El Faro": -3.0, "Colina Sur": -4.0, "El Pinar": -6.0,
}


static func bullicio(barrio: String, hora: float) -> float:
	var h := 0.0
	if hora >= 21.0:
		h = lerpf(1.0, -6.0, clampf((hora - 22.0) / 4.0, 0.0, 1.0))      # de madrugada se apaga
	elif hora < 9.5 or (hora > 17.5 and hora < 20.0):
		h = 1.5                                                         # entrada y salida del trabajo
	elif hora > 14.0 and hora < 16.5:
		h = -2.0                                                        # la siesta
	return BULLICIO.get(barrio, -5.0) + h


func lugar(barrio: String, hora: float) -> void:
	var x := bullicio(barrio, hora)
	db_ambiente = -8.0 + x
	ambiente.pitch_scale = clampf(1.0 + x * .008, .93, 1.03)


func poner_ambiente(nombre: String, db := -8.0) -> void:
	ambiente.stream = pista(nombre, true)
	db_ambiente = db
	ambiente.pitch_scale = 1.0
	ambiente.volume_db = db
	ambiente.play()


## Bucles de lluvia y viento según lo que haga fuera.
func clima(lluvia: float, viento: float) -> void:
	for par: Array in [[agua, "lluvia", lluvia, -7.0], [aire, "viento", maxf(viento - .3, 0.0) / .7, -8.0]]:
		var v: AudioStreamPlayer = par[0]
		if par[2] < .02:
			if v.playing:
				v.stop()
			continue
		v.volume_db = par[3] + linear_to_db(par[2])
		if not v.playing:
			v.stream = pista(par[1], true)
			v.play()


## 0 = tranquilo, 1 = a punto de que te descubran.
func tension(x: float) -> void:
	if x < 0.05:
		if latido.playing:
			latido.stop()
		return
	latido.volume_db = lerpf(-22.0, 0.0, x)
	latido.pitch_scale = lerpf(0.9, 1.6, x)
	if not latido.playing:
		latido.play()


## Archivo de la locución de una frase. La clave es la misma que calcula herramientas/guion_voces.py.
func ruta_voz(quien: String, texto: String) -> String:
	return "res://voces/%s.ogg" % (quien + "|" + texto).md5_text().substr(0, 10)


## Encadena las locuciones de esas frases. Si falta alguna, se queda solo el subtítulo.
func hablar(quien: String, textos: Array) -> void:
	callar()
	for t: String in textos:
		var r := ruta_voz(quien, t)
		if ResourceLoader.exists(r):
			cola.append(r)
		else:
			sin_voz[quien + "|" + t] = true
	if voces_activas and not UI.automatico:
		_siguiente_locucion()


## Frase suelta que sale de la boca de un personaje de la calle.
func voz_en(boca: AudioStreamPlayer3D, quien: String, texto: String) -> void:
	var r := ruta_voz(quien, texto)
	if not ResourceLoader.exists(r):
		sin_voz[quien + "|" + texto] = true
	elif voces_activas and not UI.automatico and not habla.playing:
		boca.stream = load(r)
		boca.play()


func _siguiente_locucion() -> void:
	if cola.is_empty():
		return
	habla.stream = load(cola.pop_front())
	habla.play()


func callar() -> void:
	cola.clear()
	habla.stop()
	habla.stream = null


func _process(dt: float) -> void:
	# el ambiente baja mientras alguien habla
	ambiente.volume_db = move_toward(ambiente.volume_db, db_ambiente - (9.0 if habla.playing else 0.0), dt * (30.0 if habla.playing or ambiente.volume_db < db_ambiente - 5.0 else 6.0))
