# SPDX-License-Identifier: AGPL-3.0-or-later
class_name CamaraSeg extends Node3D
## Cámara de vigilancia que barre una zona.

var nivel: Nivel
var alcance := 13.0
var angulo := 0.42
var amplitud := 0.9
var velocidad := 0.7
var alerta := 0.0
var grabado := false
var cabezal: Node3D
var cono := Cono.new()
var t := 0.0


static func crear(n: Nivel, pos: Vector3, giro: float, alc: float) -> CamaraSeg:
	var c := CamaraSeg.new()
	c.nivel = n
	c.position = pos
	c.rotation.y = giro
	c.alcance = alc
	c.t = pos.x + pos.z
	var m := Recursos.modelo("camara")
	c.add_child(m)
	c.cabezal = m.find_child("Cabezal", true, false)
	c.add_child(c.cono)
	c.add_to_group("camaras")
	n.add_child(c)
	return c


func _physics_process(dt: float) -> void:
	if Juego.bloqueado or nivel.jugador == null:
		return
	t += dt
	cabezal.rotation = Vector3(-0.35, sin(t * velocidad) * amplitud, 0)
	var f := -cabezal.global_basis.z
	f.y = 0.0
	f = f.normalized()
	var d := global_position.distance_to(nivel.jugador.global_position)
	var ve := 0.0
	if d < alcance + 1.0 and not grabado:
		ve = nivel.visibilidad(global_position + Vector3.UP * 3.8, f, alcance, angulo)
	alerta = minf(alerta + dt * 1.4, 1.0) if ve > 0.0 else maxf(alerta - dt * 0.4, 0.0)
	if alerta >= 1.0 and not grabado:
		nivel.grabado_por(self)
	cono.visible = d < 45.0 and not grabado
	if cono.visible:
		cono.actualizar(dt, global_position, f, alcance * nivel.vision_clima(), angulo, alerta)
