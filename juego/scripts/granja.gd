# SPDX-License-Identifier: AGPL-3.0-or-later
extends Nivel
## Ruta buena: lejos de todo, cultivando patatas.

const REFLEXIONES := [
	"(Andrés Lobo. No recuerdo su cara. Recuerdo la mía en el escaparate.)",
	"(Decía que era por ella. Mi hermana lloraba cuando alguien pisaba un caracol.)",
	"(Cada uno tenía a alguien que le esperaba despierto. Yo lo sabía. Lo apuntaba en el expediente.)",
	"(Un policía que no creía en la ley. Un verdugo que se creía juez. No fui bueno en nada.)",
	"(Marcos me escribió a la cárcel. Una línea: «¿Alguna vez fuiste de verdad?». Aún no sé contestarle.)",
	"(Nadie va a perdonarme aquí. No he venido a eso. He venido a no hacer daño.)"]
var plantas: Array[Node3D] = []


func _ready() -> void:
	ocaso = true
	ambientar(false, 0.0012)
	sol.light_color = Color(1, .8, .55)
	entorno.fog_light_color = Color(.85, .72, .55)
	preparar(46, 46)
	Sonido.poner_ambiente("ambiente_campo", -4.0)
	caja(Vector3(0, -.1, 0), Vector3(420, .2, 420), Recursos.suelo("hierba", Color(.14, .19, .06), {"girar": 1.0, "roto": .12, "brillo_mojado": 0.0}, "tierra"))
	var casa := Recursos.modelo("casa")
	casa.position = Vector3(-10, 0, 9)
	add_child(casa)
	obstaculo(casa.position, 10, 8, 3.2)
	var gr := Recursos.modelo("granero")
	gr.position = Vector3(13, 0, 14)
	add_child(gr)
	obstaculo(gr.position, 9, 12, 5)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var arboles: Array[Transform3D] = []
	for k in 130:
		var a := r.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * r.randf_range(38, 100)
		arboles.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * r.randf_range(.7, 1.3)), p))
	Recursos.repetir(self, "arbol", arboles)
	var tierra := Recursos.tex(Color(.2, .13, .08), "tierra", 1.5, 1.0)
	for k in 6:
		caja(Vector3(-6 + k * 2.4, .06, -9), Vector3(1.1, .16, 12), tierra)
	Clima.crear(self, "despejado").fijo = true
	clima.sembrar([], 0.0, [Vector4(0, -9, 7.2, 6.6), Vector4(-10, 9, 5, 4), Vector4(13, 14, 4.5, 6)])
	jugador = Jugador.crear(self, "granjero", Vector3(-8, 0, 1))
	UI.mostrar_hud(self)
	_vida.call_deferred()


func _vida() -> void:
	await tick
	await UI.conversar([["", "Ocho meses después. A muchos kilómetros de cualquier comisaría."], ["Tú", "(El dueño anterior dejó un saco de patatas de siembra. No sé nada de patatas.)"]])
	var sitios: Array[Vector3] = []
	for k in 6:
		sitios.append(Vector3(-6 + k * 2.4, 0, -5 - (k % 3) * 3.5))
	for k in 6:
		var q := poner_punto(Punto.crear("Plantar", 1.9, 3.4, Color(.5, 1, .4)).hacer("plantar"), sitios[k])
		fijar_objetivo("Planta las patatas (%d/6)" % (k + 1), q)
		await q.usado
		q.queue_free()
		var n := Recursos.modelo("planta")
		n.position = sitios[k] + Vector3(0, .12, 0)
		n.scale = Vector3.ONE * .25
		add_child(n)
		plantas.append(n)
		await UI.decir("Tú", REFLEXIONES[k])
	await UI.fundir(1.0, 1.2)
	await UI.decir("", "Pasa la primavera. Llueve. Por primera vez en años, duermes de noche.")
	for n in plantas:
		n.scale = Vector3.ONE * 1.15
	UI.fundir(0.0, 1.2)
	for k in 6:
		var q := poner_punto(Punto.crear("Cosechar", 1.9, 2.2, Color(.5, 1, .4)).hacer("cosechar"), sitios[k])
		fijar_objetivo("Recoge la cosecha (%d/6)" % (k + 1), q)
		await q.usado
		q.queue_free()
		var p := Recursos.modelo("patata")
		p.position = sitios[k] + Vector3(0, .14, 0)
		p.scale = Vector3.ONE * 1.6
		add_child(p)
		plantas[k].queue_free()
		Sonido.tocar("exito", -14.0, .8)
	var c := poner_punto(Punto.crear("Sentarse a mirar el campo", 2.5), Vector3(-10, 0, 3.2))
	fijar_objetivo("Vuelve a casa", c)
	await c.usado
	await UI.conversar([
		["Tú", "(Son patatas pequeñas y feas. Son lo primero que he hecho crecer.)"],
		["", "No es redención. Los muertos siguen muertos y tú sigues debiéndoles una vida entera. Pero mañana hay que regar, y nadie más tendrá que tenerte miedo."],
		["", "FINAL BUENO: TIERRA"]])
	Juego.terminar()
