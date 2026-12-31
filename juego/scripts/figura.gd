# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Figura extends Node3D
## Cuerpo articulado con animación procedural (sin esqueleto, barato en móvil).

const ROPAS := {
	"policia": {"camisa": Color(.05, .1, .27), "pantalon": Color(.03, .045, .1)},
	"asesino": {"camisa": Color(.03, .03, .035), "pantalon": Color(.025, .025, .03)},
	"preso": {"camisa": Color(.85, .3, .04), "pantalon": Color(.8, .27, .03)},
	"guardia": {"camisa": Color(.23, .25, .22), "pantalon": Color(.05, .06, .05)},
	"granjero": {"camisa": Color(.45, .12, .08), "pantalon": Color(.1, .16, .3)},
	"traje": {"camisa": Color(.1, .1, .12), "pantalon": Color(.08, .08, .1)},
}
const PIELES := [Color(.78, .55, .42), Color(.6, .39, .27), Color(.36, .21, .14), Color(.85, .64, .5)]
const PELOS := [Color(.05, .03, .02), Color(.2, .1, .05), Color(.45, .3, .12), Color(.35, .34, .33)]

var modelo: Node3D
var sombra: MeshInstance3D
var p := {}
var t := 0.0
var agachado := 0.0
var cargando := false
var trabajando := false


func vestir(ropa: String, semilla := 0) -> Figura:
	if modelo:
		modelo.free()
	var r := RandomNumberGenerator.new()
	r.seed = semilla * 7919 + 3
	var c: Dictionary = ROPAS.get(ropa, {}).duplicate()
	if c.is_empty():
		c = {"camisa": Color.from_hsv(r.randf(), r.randf_range(.1, .55), r.randf_range(.2, .7)), "pantalon": Color.from_hsv(r.randf_range(.55, .7), r.randf_range(.1, .5), r.randf_range(.1, .35))}
	c["piel"] = PIELES[r.randi() % 4] if semilla else PIELES[0]
	c["pelo"] = PELOS[r.randi() % 4] if semilla else PELOS[0]
	modelo = Recursos.modelo("persona", c)
	add_child(modelo)
	for n: Node3D in modelo.find_children("*", "MeshInstance3D", true, false):
		p[String(n.name)] = n
	p["Gorra"].visible = ropa in ["policia", "guardia"]
	p["Capucha"].visible = ropa == "asesino"
	p["Equipo"].visible = ropa in ["policia", "guardia"]
	p["Melena"].visible = semilla % 2 == 1 and ropa in ["civil", "policia", "traje"]
	modelo.scale = Vector3.ONE * (1.0 if semilla == 0 else r.randf_range(.93, 1.05))
	for l in ["I", "D"]:
		p["Brazo" + l].rotation.z = -.07 if l == "I" else .07
	if sombra == null:
		sombra = Recursos.sombra(.95, .95, .6)
		add_child(sombra)
	return self


func tumbar() -> void:
	sombra.visible = false
	rotation.x = -PI / 2
	position.y = 0.16
	p["BrazoI"].rotation.z = -0.7
	p["BrazoD"].rotation.z = 0.4
	p["PiernaD"].rotation.x = 0.3


func animar(dt: float, vel: float) -> void:
	if modelo == null:
		return
	t += dt * (2.2 + vel * 1.55) if vel > 0.1 else dt
	var amp := clampf(vel * 0.16, 0.0, 0.85)
	var s := sin(t * 2.0) * amp
	var a := agachado
	var torso: Node3D = p["Torso"]
	torso.position.y = 0.92 - a * 0.3 + absf(cos(t * 2.0)) * amp * 0.05
	torso.rotation.x = -a * 0.55 - clampf(vel - 4.0, 0.0, 3.0) * 0.06
	p["Cabeza"].rotation.x = a * 0.45
	for l in ["I", "D"]:
		var k := s if l == "I" else -s
		p["Pierna" + l].rotation.x = k + a * 1.35
		p["Pantorrilla" + l].rotation.x = -maxf(0.0, -k) * 1.1 - amp * 0.2 - a * 1.35
		var brazo := -k * 0.9 + a * 0.35
		var ante := 0.25 + amp * 0.9
		if cargando:
			brazo = 1.3
			ante = 0.9
		elif trabajando:
			brazo = 1.0 + sin(t * 9.0 + (PI if l == "I" else 0.0)) * 0.25
			ante = 0.5
		elif vel < 0.1:
			brazo += sin(t * 1.4) * 0.03
		p["Brazo" + l].rotation.x = brazo
		p["Antebrazo" + l].rotation.x = ante
