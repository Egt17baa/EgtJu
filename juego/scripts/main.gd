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


func _ready() -> void:
	Juego.fase_cambiada.connect(_cambiar)
	Juego.ir("titulo")


func _cambiar(fase: String) -> void:
	await UI.fundir(1.0)
	if nivel:
		nivel.queue_free()
		await nivel.tree_exited
	UI.limpiar()
	Juego.bloqueado = false
	nivel = NIVELES[fase].new()
	nivel.name = "Nivel"
	add_child(nivel)
	UI.fundir(0.0)
