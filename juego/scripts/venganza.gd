# SPDX-License-Identifier: AGPL-3.0-or-later
extends Ciudad
## Ruta mala: fugitivo en la ciudad. Robar para comer y tachar cuatro nombres.

const FRASES := ["¿Tú? Estabas dentro. Estabas...", "Yo solo te puse las esposas.", "Puedo hacer que esto desaparezca. Dime una cifra."]
var actual: Npc
var disfraz := 0.0
var cayendo := false


func _ready() -> void:
	construir(true, "tormenta")
	segundos_despiste = 9.0
	jugador = Jugador.crear(self, "asesino", centro(BOSQUE) + Vector3(0, 0, -19))
	poblar(16, 8)
	UI.mostrar_hud(self)
	_historia.call_deferred()


func _historia() -> void:
	await tick
	if Juego.traidores_muertos == 0:
		await UI.conversar([["Radio", "...fugado esta madrugada. Exagente de policía. Armado y extremadamente peligroso. No se acerquen."], ["Tú", "(Necesito un coche, dinero y ropa. En ese orden. Las tiendas de la ciudad no me van a echar de menos nada.)"]])
	for k in 4:
		var b := manzana_a(jugador.global_position, 1 + k, 3 + k)
		var t := centro(b) + Vector3(5.5, 0, -17.0)
		var q := poner_punto(Punto.crear("Robar en la tienda", 2.4, 4.0, Color(.3, .8, 1)).en_pared("palanca", t, Vector3(0, 0, -1)), t + Vector3(0, 0, -.7))
		q.ilegal = true
		q.usado.connect(func() -> void:
			q.queue_free()
			disfraz = 90.0
			UI.aviso("Dinero y ropa nueva: durante 90 segundos te reconocen peor."))
	while Juego.traidores_muertos < Juego.TRAIDORES.size():
		await _traidor(Juego.traidores_muertos)
		Juego.traidores_muertos += 1
		Juego.guardar()
	Juego.ir("fin_malo")


func _traidor(k: int) -> void:
	var m := manzana_a(jugador.global_position, 2, 4) if k < 3 else COMISARIA
	var r := acera(m)
	actual = Npc.crear(self, "policia", r[2], 0 if k == 3 else 400 + k % 2)
	actual.ruta = r
	actual.i_ruta = 3
	actual.vel = 1.3
	actual.pausa_ruta = 4.0
	actual.vigilar(11.0, 0.6, 1.0)
	actual.vel_carrera = 5.2
	var escolta: Array[Npc] = []
	for g in 3 + k:
		var n := patrulla(m if g < 2 else Vector2i(clampi(m.x + azar.randi_range(-1, 1), 0, 8), clampi(m.y + azar.randi_range(-1, 1), 0, 8)), g * 3)
		n.vigilar(14.0 + k, 0.58, 1.1)
		n.vel_carrera = 5.5
		escolta.append(n)
	var q := Punto.crear("Atacar por la espalda", 1.9, 0.0, Color.TRANSPARENT)
	q.prioridad = 1
	actual.add_child(q)
	q.condicion = func() -> bool: return actual.frente().dot((jugador.global_position - actual.global_position).normalized()) < 0.25
	fijar_objetivo("Encuentra a: %s (%d/4)" % [Juego.TRAIDORES[k], k + 1], actual)
	UI.aviso("%s patrulla en %s" % [Juego.TRAIDORES[k], barrio(actual.global_position)])
	await q.usado
	q.queue_free()
	if k < 3:
		await UI.decir(Juego.TRAIDORES[k], FRASES[k])
	else:
		await UI.conversar([["Marcos", "Sabía que serías tú. Dejé la puerta abierta, ¿sabes? Estoy cansado."], ["Marcos", "No te llamé asesino en el juicio. Dije que eras mi amigo. Las dos cosas eran verdad."], ["Tú", "(...)", []]])
	Juego.bloqueado = true   # nadie te captura durante el fundido
	await UI.fundir(1.0, 0.15)
	Sonido.tocar("golpe")
	actual.morir()
	await tick
	Juego.bloqueado = false
	UI.fundir(0.0, 0.6)
	UI.aviso("Tachado: " + Juego.TRAIDORES[k])
	for n in escolta:
		if n.global_position.distance_to(jugador.global_position) < 40.0:
			n.investigar(jugador.global_position)


func _process(dt: float) -> void:
	super(dt)
	if not Juego.bloqueado:
		disfraz = maxf(0.0, disfraz - dt)


func es_sospechoso(n: Npc) -> bool:
	if jugador.coche:
		return absf(jugador.coche.rapidez) > 14.0
	return disfraz <= 0.0 or jugador.ilegal or n.global_position.distance_to(jugador.global_position) < 4.5


func alertado(n: Npc) -> void:
	if n.persigue:
		return
	n.persigue = true
	n.sin_ver = 0.0
	UI.aviso("¡Es el fugitivo! Piérdelos de vista.", true)


func pillado(_por: Node3D) -> void:
	if cayendo:
		return
	cayendo = true
	jugador.dejar_trabajo()
	Sonido.tocar("alerta")
	await UI.decir("", "Te acorralan. Escapas herido por las alcantarillas y vuelves al pinar. Los nombres tachados siguen tachados.")
	Juego.ir("venganza")
