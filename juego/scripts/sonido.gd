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
var _leyendo := false
var orador: Figura                    ## De qué cara sale la voz que suena.
var boca := Vector2.ZERO              ## Cuánto se abre y cuánto se redondea ahora mismo.
var _oido: AudioEffectSpectrumAnalyzerInstance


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
	# las voces van por su propio canal para poder leerles el volumen y mover los labios
	var k := AudioServer.bus_count
	AudioServer.add_bus(k)
	AudioServer.set_bus_name(k, "Voz")
	AudioServer.set_bus_send(k, "Master")
	var e := AudioEffectSpectrumAnalyzer.new()
	e.buffer_length = .1
	e.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
	AudioServer.add_bus_effect(k, e)
	_oido = AudioServer.get_bus_effect_instance(k, 0)
	habla.bus = "Voz"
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
func voz_en(garganta: AudioStreamPlayer3D, quien: String, texto: String, quien_es: Figura = null) -> void:
	var r := ruta_voz(quien, texto)
	if not ResourceLoader.exists(r):
		sin_voz[quien + "|" + texto] = true
	elif voces_activas and not UI.automatico and not habla.playing:
		garganta.stream = load(r)
		garganta.bus = "Voz"
		garganta.play()
		orador = quien_es


func _siguiente_locucion() -> void:
	if cola.is_empty():
		return
	habla.stream = load(cola.pop_front())
	habla.play()


## Lo que improvisa la IA no está grabado: lo lee la voz en español del propio aparato, si la tiene. Nada sale de él.
func leer(texto: String, n: Npc) -> void:
	if not voces_activas or UI.automatico or not Juego.ajuste("voz_ia", true) or not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) or texto.begins_with("("):
		return
	# en Android la lista trae también voces que se generan en un servidor, y lo que se habla aquí no debe salir del aparato
	var v := Array(DisplayServer.tts_get_voices_for_language("es")).filter(func(id: String) -> bool: return not "network" in id.to_lower())
	var fuerza := int(85.0 * float(Juego.ajuste("volumen", 1.0)))
	if v.is_empty() or fuerza <= 0:
		return
	_leyendo = true
	DisplayServer.tts_stop()
	var tono := 1.22 if n.figura.mujer else .84
	DisplayServer.tts_speak(texto, v[(n.voz + 2 * n.timbre) % v.size()], fuerza, tono + .07 * n.voz, 1.05)


func callar() -> void:
	if _leyendo:
		_leyendo = false
		DisplayServer.tts_stop()
	cola.clear()
	habla.stop()
	habla.stream = null


func _process(dt: float) -> void:
	# grave = boca abierta; con más agudos que graves, labios más cerrados
	if is_instance_valid(orador) and _oido:
		var grave := _oido.get_magnitude_for_frequency_range(150.0, 900.0).length()
		var medio := _oido.get_magnitude_for_frequency_range(900.0, 2600.0).length()
		var fuerza := clampf((linear_to_db(maxf(grave + medio, .00001)) + 52.0) / 30.0, 0.0, 1.0)
		if fuerza <= 0.0 and UI.escribiendo() and not habla.playing:      # sin voces, la boca sigue al subtítulo
			fuerza = .5 + .5 * sin(Time.get_ticks_msec() * .019)
			medio = .5 + .5 * sin(Time.get_ticks_msec() * .0071)
			grave = 1.0 - medio
		var claro := clampf(medio / maxf(grave + medio, .00001) * 2.2, 0.0, 1.0)
		boca = Vector2(fuerza * lerpf(.35, .85, claro), fuerza * lerpf(.6, .05, claro))
	else:
		orador = null
		boca = Vector2.ZERO
	# el ambiente baja mientras alguien habla
	ambiente.volume_db = move_toward(ambiente.volume_db, db_ambiente - (9.0 if habla.playing else 0.0), dt * (30.0 if habla.playing or ambiente.volume_db < db_ambiente - 5.0 else 6.0))
