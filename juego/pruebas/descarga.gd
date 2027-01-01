# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Baja el modelo como lo haría un jugador: pausa a los dos trozos, reanuda y comprueba la huella.
## Necesita red y 6 GB libres. No va en todas.sh. Uso: descarga.tscn [-- proxy:puerto] [entera]

func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		Cerebro.intermediario = a[0]
	Juego.persistir = false
	var trozos := [0]
	Cerebro.progreso.connect(func(h: int, t: int, _q: String) -> void:
		trozos[0] += 1
		print("  %d de %d MB" % [h >> 20, t >> 20])
		if trozos[0] == 2:
			Cerebro.parar = true)
	var r := await Cerebro.descargar("completa")
	var medida := Cerebro._medida(Cerebro.archivo("completa") + ".parcial")
	print("pausa: ", r, " ", medida)
	var bien := medida == 2 * Cerebro.TROZO and not Cerebro.tiene("completa")
	if bien and "entera" in a:
		r = await Cerebro.descargar("completa")
		print("final: «", r, "»")
		bien = r == "" and Cerebro.tiene("completa")
	Cerebro.borrar("completa")
	print("RESULTADO descarga: ", "bien" if bien and not Cerebro.tiene("completa") else "FALLO")
	get_tree().quit(0 if bien else 1)
