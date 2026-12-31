# SPDX-License-Identifier: AGPL-3.0-or-later
extends Ciudad
## Menú principal sobre la ciudad de noche.

var cam := Camera3D.new()
var t := 0.0


func _ready() -> void:
	construir(true, true)
	add_child(cam)
	cam.far = 400
	cam.fov = 60
	cam.make_current()
	for k in luces.size():
		luces[k].global_position = farolas[(4 * 9 + 5) * 4 + k]
	_menu.call_deferred()


func _process(dt: float) -> void:
	super(dt)
	t += dt * 0.03
	cam.position = Vector3(28, 9.0 + sin(t * 2.0) * 2.0, 100 - fmod(t * 20.0, 90.0))
	cam.look_at(Vector3(28 + sin(t) * 9.0, 13, cam.position.z - 40))


func _menu() -> void:
	if UI.automatico:
		return
	while true:
		var hay := Juego.hay_partida()
		var ops := ["Continuar", "Nueva partida", "Cómo se juega", "Salir"] if hay else ["Nueva partida", "Cómo se juega", "Salir"]
		var r: String = ops[await UI.elegir("DOBLE TURNO", ops, "De día persigues criminales. De noche, eres uno.\nFicción para adultos. Contiene violencia.")]
		match r:
			"Continuar":
				if Juego.continuar():
					return
			"Nueva partida":
				if hay and await UI.elegir("Se borrará la partida guardada", ["Volver", "Empezar de cero"]) == 0:
					continue
				Juego.nueva()
				return
			"Cómo se juega":
				await UI.conversar([
					["De día", "Elige un servicio: persecuciones, atracos, seguimientos, urgencias... Después, borra las pistas que dejaste anoche antes de que las encuentren tus compañeros. Que nadie te vea hacerlo."],
					["De noche", "Elige objetivo, y lee su ficha: cada uno tiene rutina, escoltas o manías distintas. Acércate por la espalda. Luego deshazte del cuerpo en el puerto, la obra o el pinar, y vuelve a casa."],
					["Vigilancia", "Los conos del suelo muestran lo que ven policías y cámaras. Agachado te ven desde menos lejos. Correr hace ruido."],
					["Trucos", "Desde una cabina puedes dar un aviso falso y alejar a los policías. Y si la investigación aprieta, de vuelta a casa puedes colarte por detrás de la comisaría y hacer desaparecer pruebas."],
					["Tres vidas", "Si te atrapan pierdes una, sea de día o de noche. Lo que descuides se acumula en la investigación policial."]])
			"Salir":
				get_tree().quit()
				return
