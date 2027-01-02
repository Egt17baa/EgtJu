# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Estado global de la partida, reglas de la doble vida y guardado.

signal fase_cambiada(fase: String)
signal ajuste_guardado(nombre: String, valor: Variant)

const ARCHIVO := "user://partida.json"
const AJUSTES := "user://ajustes.cfg"
const NOCHES_MAX := 6        ## Tras esta noche el error es inevitable.
const LIMITE_PRUEBAS := 100
const PESO_PISTA := 10
const BLANDAS := ["testigos", "coartada", "compras"]      ## Lo que se olvida si te portas bien.
const CATEGORIAS := {
	"camaras": "Cámaras de seguridad", "cuerpo": "Restos y cuerpos", "testigos": "Testigos",
	"compras": "Compras sospechosas", "coartada": "Coartadas falsas", "patron": "Patrón de los crímenes",
}
const FINALES := {"malo": "venganza", "bueno": "granja"}
const TRAIDORES := ["Sargento Rivas", "Inspectora Duarte", "Comisario Salcedo", "Marcos"]

var fase := "titulo"
var fase_guardada := "dia"     ## A la que vuelve «Continuar»; puede ir por delante de la visible.
var dia := 1
var vidas := 3
var dinero := 80
var victimas: Array = []       ## Índices de expedientes ya usados.
var pruebas := {}              ## Categoría -> puntos en el expediente policial.
var pistas: Array = []         ## Pistas de anoche que aún se pueden borrar de día.
var ruta := ""                 ## "malo" o "bueno": primero según cómo te atrapan; al escapar de prisión lo decide quien juega.
var zona_prision := 0
var traidores_muertos := 0
var ultimo_barrio := ""
var confianza := {}            ## Barrio -> de -3 a 5: lo que se fían de ti los vecinos.
var soplos: Array = []         ## Expedientes de los que un vecino te ha contado algo.
var habitos := {}              ## Dónde te deshaces de los cuerpos: la policía lo estudia.
var historias := {}            ## En qué punto está cada persona que te busca (ver director.gd).
var servicios: Array = []      ## Servicios de día ya hechos, para no repetir.
var mochila: Array = []       ## Comprado de día para usarlo esta noche.
var barcos: Array = []        ## Tipos de barco en propiedad.
var objetos := {}              ## Lo que lleva encima: id -> cuántos.
var a_mano := "prismaticos"    ## Objeto del acceso rápido.
var aeronaves: Array = []     ## Avioneta o helicóptero en propiedad.
var semilla := 1                ## De ella sale el padrón de vecinos de esta partida.
var hechos: Array = []          ## Lo que ha pasado en la ciudad: lo lleva [Cronica].
var vecinos := {}               ## Número de vecino -> lo que recuerda de ti.
var lios := 0                   ## Cuántas veces has dado que hablar; quien quiera saber si algo ha ido limpio, compara antes y después.
var aflojado := 0               ## Horas de buena conducta ya premiadas hoy.
const PREMIOS_AL_DIA := 4
var limpio := 0.0               ## Horas de servicio seguidas sin líos.
var enfriado := -99999          ## Cuándo bajó por última vez la investigación (ms).
var hora := 8.0                 ## De 8 a 20 de día; de 21 a 29 (las cinco) de noche.
var servicio_forzado := ""      ## Solo pruebas.

var bloqueado := false         ## Diálogos y menús congelan el mundo.
var correr_fijo := false       ## En táctil, un toque basta para seguir corriendo.
var mover := Vector2.ZERO      ## Joystick táctil.
var girar := Vector2.ZERO      ## Arrastre de cámara acumulado.
var sensibilidad := 1.0
var persistir := true
var vitrina := false            ## Se está jugando «Un día en Gran Vía» suelto: tampoco guarda.
var balance: Array = []        ## Lo que enseña el menú al acabar ese día.
var repaso := false            ## Se está jugando un final suelto: no se guarda nada. Se apaga en la portada, al continuar y al empezar otra.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_preparar_raton.call_deferred()
	sensibilidad = clampf(ajuste("sensibilidad", 1.0), .3, 2.5)
	var t := {
		"adelante": [KEY_W, KEY_UP], "atras": [KEY_S, KEY_DOWN], "izquierda": [KEY_A, KEY_LEFT], "derecha": [KEY_D, KEY_RIGHT],
		"accion": [KEY_E], "coche": [KEY_F], "agachar": [KEY_C, KEY_CTRL], "correr": [KEY_SHIFT], "ritmo": [KEY_X, KEY_CAPSLOCK], "golpear": [KEY_Q], "pausa": [KEY_ESCAPE], "subir": [KEY_SPACE], "descender": [KEY_C, KEY_CTRL], "mapa": [KEY_ENTER, KEY_KP_ENTER, KEY_M], "objetos": [KEY_I], "radio": [KEY_T], "usar": [KEY_R],
	}
	var mando := {"accion": JOY_BUTTON_X, "coche": JOY_BUTTON_Y, "agachar": JOY_BUTTON_B, "correr": JOY_BUTTON_LEFT_SHOULDER, "ritmo": JOY_BUTTON_LEFT_STICK, "golpear": JOY_BUTTON_RIGHT_SHOULDER, "subir": JOY_BUTTON_A, "descender": JOY_BUTTON_B, "mapa": JOY_BUTTON_BACK, "usar": JOY_BUTTON_DPAD_UP, "radio": JOY_BUTTON_DPAD_LEFT, "pausa": JOY_BUTTON_START}
	var ejes := {"adelante": [JOY_AXIS_LEFT_Y, -1.0], "atras": [JOY_AXIS_LEFT_Y, 1.0], "izquierda": [JOY_AXIS_LEFT_X, -1.0], "derecha": [JOY_AXIS_LEFT_X, 1.0]}
	for a in t:
		InputMap.add_action(a, 0.2)
		for k in t[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if mando.has(a):
			var b := InputEventJoypadButton.new()
			b.button_index = mando[a]
			InputMap.action_add_event(a, b)
		if ejes.has(a):
			var j := InputEventJoypadMotion.new()
			j.axis = ejes[a][0]
			j.axis_value = ejes[a][1]
			InputMap.action_add_event(a, j)


func _preparar_raton() -> void:
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.device = 0      # el clic que Android fabrica a partir de un dedo lleva otro número y no cuenta
	InputMap.action_add_event("golpear", clic)


func nueva() -> void:
	vitrina = false
	repaso = false
	_de_cero()
	ir("dia")


func _de_cero() -> void:
	semilla = randi() % 1000000 + 1
	hechos = []
	vecinos = {}
	historias = {}
	dia = 1
	vidas = 3
	dinero = 80
	victimas = []
	pruebas = {}
	pistas = []
	ruta = ""
	zona_prision = 0
	traidores_muertos = 0
	servicios = []
	confianza = {}
	soplos = []
	habitos = {}
	mochila = []
	aeronaves = []
	objetos = Objetos.DE_INICIO.duplicate()
	a_mano = "prismaticos"
	barcos = []
	ultimo_barrio = ""


## Un día entero en Gran Vía, aparte de la partida guardada.
func ir_a_granvia() -> void:
	_de_cero()
	repaso = true
	vitrina = true
	dia = 3
	victimas = [0]
	servicios = ["patrulla"]
	hechos = [{"t": "crimen", "b": "Malasombra", "d": 2, "n": true, "q": Noche.EXPEDIENTES[0][0], "s": "", "p": true}]
	ir("dia")


func ir(nueva_fase: String) -> void:
	if vitrina and not (fase == "titulo" and nueva_fase == "dia" or fase == "dia" and nueva_fase == "noche"):
		balance = GranVia.balance()
		vitrina = false
		nueva_fase = "titulo"
	fase = nueva_fase
	if fase in ["dia", "noche"]:
		hora = 8.0 if fase == "dia" else 21.0
		limpio = 0.0
		aflojado = 0
	if fase != "titulo":
		comprometer(fase)
	fase_cambiada.emit(fase)


## Pasa el tiempo, sin salirse del turno.
func pasar(horas: float) -> void:
	var antes := hora
	hora = minf(hora + horas, 19.95 if fase == "dia" else 28.95)
	_portarse_bien(hora - antes)


## Horas de servicio sin meterte en líos: a partir de la primera, la investigación afloja.
func _portarse_bien(horas: float) -> void:
	if fase != "dia":
		return
	var antes := int(limpio)
	limpio += horas
	for k in int(limpio) - antes:
		if aflojado < PREMIOS_AL_DIA:      # quedarse quieto todo el día no lo borra todo
			aflojado += 1
			enfriar(1, .04)


func reloj() -> String:
	return "%02d:%02d" % [int(hora) % 24, int(fposmod(hora, 1.0) * 60.0) / 5 * 5]


## Guarda ya el resultado, antes de cualquier diálogo: cerrar la app no deshace una captura.
func comprometer(f: String) -> void:
	fase_guardada = f
	guardar()


## Quita puntos de la categoría más grave (robo en la sala de pruebas).
func rebajar_pruebas(puntos: int) -> String:
	var k := prueba_principal()
	for o: String in pruebas:
		if int(pruebas[o]) > int(pruebas.get(k, 0)):
			k = o
	pruebas[k] = maxi(0, int(pruebas.get(k, 0)) - puntos)
	return k


func total_pruebas() -> int:
	var s := 0
	for k in pruebas:
		s += int(pruebas[k])
	return mini(s, LIMITE_PRUEBAS)


## La investigación se enfría con buena conducta. Solo lo que es de palabra: lo que has hecho de noche y los cuerpos quedan.
## Devuelve cuánto ha bajado.
func enfriar(minimo: int, parte: float) -> int:
	var blandas := 0
	for k: String in BLANDAS:
		blandas += int(pruebas.get(k, 0))
	var queda := mini(maxi(minimo, roundi(blandas * parte)), blandas)
	var total := queda
	for k: String in BLANDAS:
		var q := mini(queda, int(pruebas.get(k, 0)))
		if q > 0:
			pruebas[k] = int(pruebas[k]) - q
			queda -= q
	if total > 0:
		enfriado = Time.get_ticks_msec()
	return total


func sumar_prueba(cat: String, puntos: int) -> void:
	lios += 1
	limpio = 0.0
	pruebas[cat] = int(pruebas.get(cat, 0)) + puntos


## Categoría que acaba condenando al jugador en la ruta del error.
func prueba_principal() -> String:
	var mejor := "patron"
	for k in pruebas:
		if k != "patron" and int(pruebas[k]) > (0 if mejor == "patron" else int(pruebas[mejor])):
			mejor = k
	return mejor


func fiarse(barrio: String, cuanto: int) -> void:
	confianza[barrio] = clampi(int(confianza.get(barrio, 0)) + cuanto, -3, 5)


func animo(barrio: String) -> String:
	var c: int = confianza.get(barrio, 0)
	return "te evitan" if c < 0 else ("no te conocen" if c == 0 else ("te saludan" if c < 3 else "se fían de ti"))


## Sitio que repites al deshacerte de los cuerpos, o vacío.
func costumbre() -> String:
	var k := ""
	for s: String in ["puerto", "pinar", "obra"]:
		if int(habitos.get(s, 0)) >= 2 and int(habitos[s]) > int(habitos.get(k, 1)):
			k = s
	return k


func agregar_pista(cat: String) -> void:
	for p in pistas:
		if p == cat:
			return
	pistas.append(cat)


## Resta una vida. Devuelve true si era la última (empieza la ruta mala).
func perder_vida() -> bool:
	vidas = maxi(vidas - 1, 0)
	if vidas == 0:
		ruta = "malo"
		zona_prision = 0
		comprometer("traicion")
		return true
	return false


## Cierre del día: lo que no se borró pasa al expediente. Devuelve y guarda la fase siguiente.
func cerrar_dia() -> String:
	for p in pistas:
		sumar_prueba(p, PESO_PISTA)
	pistas = []
	if total_pruebas() >= LIMITE_PRUEBAS:
		_preparar_error()
	else:
		comprometer("noche")
	return fase_guardada


## Cierre de la noche: cada crimen acerca la investigación, salga bien o mal.
func cerrar_noche(hubo_crimen: bool) -> String:
	if hubo_crimen:
		sumar_prueba("patron", 5 + dia * 2)
	dia += 1
	if dia > NOCHES_MAX or total_pruebas() >= LIMITE_PRUEBAS:
		_preparar_error()
	else:
		comprometer("dia")
	return fase_guardada


func _preparar_error() -> void:
	ruta = "bueno"
	zona_prision = 0
	comprometer("error")


func guardar() -> void:
	if not persistir or repaso:
		return
	# se escribe aparte y se renombra: si Android mata la app a medias, queda la copia anterior
	var f := FileAccess.open(ARCHIVO + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar la partida")
		return
	f.store_string(JSON.stringify({
		"version": 1, "fase": fase_guardada, "dia": dia, "vidas": vidas, "dinero": dinero, "victimas": victimas, "pruebas": pruebas,
		"pistas": pistas, "ruta": ruta, "zona_prision": zona_prision, "traidores_muertos": traidores_muertos, "ultimo_barrio": ultimo_barrio, "servicios": servicios,
		"confianza": confianza, "soplos": soplos, "habitos": habitos, "mochila": mochila, "barcos": barcos, "aeronaves": aeronaves, "objetos": objetos, "a_mano": a_mano,
		"semilla": semilla, "hechos": hechos, "vecinos": Padron.resumen(), "historias": historias,
	}))
	f.close()
	DirAccess.rename_absolute(ARCHIVO + ".tmp", ARCHIVO)


## Al llegar a un final ya no hay nada que continuar. Si falta el otro, se ofrece.
func terminar() -> void:
	var visto := ruta if FINALES.has(ruta) else ("malo" if fase == "fin_malo" else "bueno")
	if persistir:
		if not final_visto(visto):
			guardar_ajuste("final_" + visto, true)
		if not repaso and FileAccess.file_exists(ARCHIVO):
			DirAccess.remove_absolute(ARCHIVO)
	var otro := "bueno" if visto == "malo" else "malo"
	if not final_visto(otro):
		if await UI.elegir("¿Y si hubieras tomado el otro camino?", ["Volver al menú", "Ver el final " + otro], "También está en el menú principal, en «Finales».") == 1:
			ir_a_final(otro)
			return
	ruta = ""
	ir("titulo")


func final_visto(que: String) -> bool:
	return persistir and ajuste("final_" + que, false) == true


## Juega un final suelto: sea cual sea la partida guardada, ni la carga ni la toca.
func ir_a_final(que: String) -> void:
	if fase == "titulo":
		_de_cero()
	repaso = true
	ruta = que
	traidores_muertos = 0
	ir(FINALES[que])


func hay_partida() -> bool:
	return not _leer().is_empty()


## Lo que enseña el menú de la partida guardada. Vacío si no hay.
func resumen() -> Dictionary:
	var d := _leer()
	if d.is_empty():
		return {}
	var s := 0
	if d.get("pruebas") is Dictionary:
		for k in d.pruebas:
			s += int(d.pruebas[k]) if CATEGORIAS.has(k) else 0
	return {"fase": d.fase, "dia": clampi(int(d.get("dia", 1)), 1, NOCHES_MAX + 1), "vidas": clampi(int(d.get("vidas", 3)), 0, 3), "pruebas": mini(s, LIMITE_PRUEBAS), "dinero": maxi(int(d.get("dinero", 0)), 0)}


func _leer() -> Dictionary:
	if not persistir:      # las pruebas en paralelo no ven la partida de otra
		return {}
	if not FileAccess.file_exists(ARCHIVO):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARCHIVO))
	if d is Dictionary and d.get("version") == 1 and d.get("fase") in ["dia", "noche", "traicion", "error", "prision", "venganza", "fin_malo", "granja"]:
		return d
	return {}


func continuar() -> bool:
	if not continuar_datos():
		return false
	ir(fase_guardada)
	return true


## Número leído de un archivo; lo que no lo sea vale [param si_no], en vez de tirar todo lo que viene detrás.
static func num(v: Variant, si_no := 0) -> int:
	return int(v) if v is float or v is int or v is bool or v is String and v.is_valid_float() else si_no


## Carga la partida guardada sin entrar en ella.
func continuar_datos() -> bool:
	var d := _leer()
	if d.is_empty():
		return false
	dia = clampi(num(d.get("dia"), 1), 1, NOCHES_MAX + 1)
	vidas = clampi(num(d.get("vidas"), 3), 0, 3)
	dinero = maxi(num(d.get("dinero"), 0), 0)
	victimas = []
	if d.get("victimas") is Array:
		for v in d.victimas:
			if v is float or v is int:
				victimas.append(int(v))
	pruebas = {}
	if d.get("pruebas") is Dictionary:
		for k in d.pruebas:
			if CATEGORIAS.has(k):
				pruebas[k] = num(d.pruebas[k])
	pistas = []
	if d.get("pistas") is Array:
		for p in d.pistas:
			if CATEGORIAS.has(p):
				pistas.append(p)
	ruta = str(d.get("ruta", ""))
	zona_prision = clampi(num(d.get("zona_prision"), 0), 0, 2)
	traidores_muertos = clampi(num(d.get("traidores_muertos"), 0), 0, TRAIDORES.size())
	servicios = []
	if d.get("servicios") is Array:
		for x in d.servicios:
			servicios.append(str(x))
	ultimo_barrio = str(d.get("ultimo_barrio", ""))
	soplos = []
	if d.get("soplos") is Array:
		for x in d.soplos:
			soplos.append(num(x, -1))
	confianza = {}
	if d.get("confianza") is Dictionary:
		for k in d.confianza:
			confianza[str(k)] = clampi(num(d.confianza[k]), -3, 5)
	semilla = clampi(num(d.get("semilla"), randi() % 1000000 + 1), 1, 1000000)      # las de antes de la 0.8 no la traen
	hechos = Cronica.cargar(d.get("hechos"))
	vecinos = Padron.cargar(d.get("vecinos"))
	historias = Director.cargar(d.get("historias"))
	habitos = {}
	if d.get("habitos") is Dictionary:
		for k in d.habitos:
			if str(k) in ["puerto", "pinar", "obra"]:
				habitos[str(k)] = clampi(num(d.habitos[k]), 0, 99)
	mochila = []
	if d.get("mochila") is Array:
		for x in d.mochila:
			if str(x) in ["ropa", "inhibidor", "limpieza"]:
				mochila.append(str(x))
	objetos = Objetos.DE_INICIO.duplicate()      # las partidas anteriores a la 0.7 no los traen
	if d.get("objetos") is Dictionary:
		objetos = {}
		for k in d.objetos:
			var id := str(k)
			if Objetos.QUE.has(id) and Objetos.QUE[id][1] in Objetos.RAPIDOS and num(d.objetos[k]) > 0:
				objetos[id] = mini(num(d.objetos[k]), Objetos.TOPE)
	a_mano = str(d.get("a_mano", "prismaticos"))
	if not Objetos.QUE.has(a_mano):
		a_mano = "prismaticos"
	aeronaves = []
	if d.get("aeronaves") is Array:
		for x in d.aeronaves:
			if str(x) in Aeropuerto.PRECIOS and str(x) not in aeronaves:
				aeronaves.append(str(x))
	barcos = []
	if d.get("barcos") is Array:
		for x in d.barcos:
			if str(x) in Barco.TIPOS and str(x) not in barcos:
				barcos.append(str(x))
	fase_guardada = d.fase
	repaso = false
	vitrina = false
	return true


func ajuste(nombre: String, por_defecto: Variant) -> Variant:
	var c := ConfigFile.new()
	c.load(AJUSTES)
	var v: Variant = c.get_value("juego", nombre, por_defecto)
	return v if typeof(v) == typeof(por_defecto) else por_defecto


func guardar_ajuste(nombre: String, valor: Variant) -> void:
	var c := ConfigFile.new()
	c.load(AJUSTES)
	c.set_value("juego", nombre, valor)
	if c.save(AJUSTES + ".tmp") == OK:      # como la partida: se escribe aparte y se renombra
		DirAccess.rename_absolute(AJUSTES + ".tmp", AJUSTES)
	ajuste_guardado.emit(nombre, valor)
