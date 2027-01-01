# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Raíz del juego: carga el nivel que corresponde a cada fase.

const NIVELES := {
	"titulo": preload("res://scripts/titulo.gd"),
	"dia": preload("res://scripts/dia.gd"),
	"noche": preload("res://scripts/noche.gd"),
	"traicion": preload("res://scripts/escena.gd"),
	"error": preload("res://scripts/escena.gd"),
	"prision": preload("res://scripts/prision.gd"),
	"venganza": preload("res://scripts/venganza.gd"),
	"fin_malo": preload("res://scripts/escena.gd"),
	"granja": preload("res://scripts/granja.gd"),
}
var nivel: Node3D
var _pedidos := 0


func _ready() -> void:
	Juego.fase_cambiada.connect(_cambiar)
	Juego.ir("titulo")


func _cambiar(fase: String) -> void:
	_pedidos += 1
	var yo := _pedidos
	await UI.fundir(1.0)
	if yo != _pedidos:      # han pedido otra fase mientras se fundía: solo vale la última
		return
	if nivel:
		var viejo := nivel
		nivel = null
		viejo.queue_free()
		await viejo.tree_exited
		if yo != _pedidos:
			return
	UI.limpiar()
	Juego.bloqueado = false
	nivel = NIVELES[fase].new()
	nivel.name = "Nivel"
	add_child(nivel)
	UI.fundir(0.0)
