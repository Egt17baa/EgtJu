# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Efectos con reserva de voces y ambiente en bucle.

var voces: Array[AudioStreamPlayer] = []
var ambiente := AudioStreamPlayer.new()
var latido := AudioStreamPlayer.new()
var cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voces.append(v)
	add_child(ambiente)
	add_child(latido)
	latido.stream = pista("latido", true)
	latido.volume_db = -60


func pista(nombre: String, bucle := false) -> AudioStream:
	var clave := nombre + str(bucle)
	if not cache.has(clave):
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


func poner_ambiente(nombre: String, db := -8.0) -> void:
	ambiente.stream = pista(nombre, true)
	ambiente.volume_db = db
	ambiente.play()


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
