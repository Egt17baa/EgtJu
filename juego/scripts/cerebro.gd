# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## IA de conversación que corre dentro del propio aparato. Es opcional: sin modelo, los vecinos usan sus frases escritas.
## El motor es NobodyWho (llama.cpp); el modelo se descarga solo si el jugador lo pide y, después, nada sale del aparato.
## Se llama por nombre de clase para que el juego funcione igual si la extensión no está.

signal progreso(hecho: int, total: int, texto: String)

const REGISTRO := "https://registry-1.docker.io/v2/%s/blobs/sha256:%s"
const PERMISO := "https://auth.docker.io/token?service=registry.docker.io&scope=repository:%s:pull"
## Nombre, tamaño, huella, origen y licencia. Son los archivos oficiales que Docker publica en su catálogo de modelos.
const MODELOS := {
	"completa": {"nombre": "Gemma 4 E2B (Google)", "bytes": 2620370976, "sha": "e531007218dfab990486a5de7676a6932d6ea8dea233d1f698d7c21cf8a16889", "repo": "ai/gemma4", "licencia": "Apache-2.0"},
	"ligera": {"nombre": "Qwen3 1.7B (Alibaba)", "bytes": 1107409472, "sha": "b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897", "repo": "ai/qwen3", "licencia": "Apache-2.0"},
}
const TROZO := 67108864
const CARPETA := "user://ia"

var descargando := ""
var parar := false
var ultimo := ""                ## Cómo acabó la última descarga.
var ruta_forzada := ""          ## Solo pruebas.
var _modelo: Object
var _charla: Object
var _usado := ""
var _reloj := 0.0


func hay_motor() -> bool:
	return ClassDB.class_exists("NobodyWhoChat")


func archivo(m: String) -> String:
	return "%s/%s.gguf" % [CARPETA, m]


func tiene(m: String) -> bool:
	return FileAccess.file_exists(archivo(m))


func elegido() -> String:
	if ruta_forzada != "":
		return "completa"
	var m: String = Juego.ajuste("ia", "")
	return m if MODELOS.has(m) and tiene(m) else ""


## ¿Pueden hablar libremente los vecinos?
func lista() -> bool:
	return hay_motor() and elegido() != ""


func _pedir(url: String, cabeceras: PackedStringArray, destino := "", sin_seguir := false) -> Array:
	var h := HTTPRequest.new()
	h.use_threads = true
	h.timeout = 120.0
	if sin_seguir:
		h.max_redirects = 0
	if destino != "":
		h.download_file = destino
	add_child(h)
	var r: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	if h.request(url, cabeceras) == OK:
		r = await h.request_completed
	h.queue_free()
	return r


## Dirección temporal del archivo: el catálogo da un permiso anónimo y redirige a su almacén.
func _direccion(m: Dictionary) -> String:
	var r := await _pedir(PERMISO % m.repo, PackedStringArray())
	if r[1] != 200:
		return ""
	var j: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not j is Dictionary or not j.has("token"):
		return ""
	r = await _pedir(REGISTRO % [m.repo, m.sha], PackedStringArray(["Authorization: Bearer " + str(j.token), "Range: bytes=0-0"]), "", true)
	for c: String in r[2]:
		if c.to_lower().begins_with("location:"):
			var u := c.substr(9).strip_edges()
			return u if u.begins_with("https://") else ""
	return ""


## Baja el modelo por trozos, reanuda donde se quedó y comprueba su huella antes de darlo por bueno.
func descargar(clave: String) -> String:
	if descargando != "":
		return "Ya hay una descarga en marcha."
	descargando = clave
	parar = false
	ultimo = await _descargar(clave)
	var e := ultimo
	descargando = ""
	return e


func _descargar(clave: String) -> String:
	var m: Dictionary = MODELOS[clave]
	DirAccess.make_dir_recursive_absolute(CARPETA)
	var parcial := archivo(clave) + ".parcial"
	var trozo := archivo(clave) + ".trozo"
	var total: int = m.bytes
	if not FileAccess.file_exists(parcial):
		FileAccess.open(parcial, FileAccess.WRITE).close()
	var hecho := _medida(parcial)
	if hecho > total:
		DirAccess.remove_absolute(parcial)
		return "La descarga estaba dañada. Vuelve a empezarla."
	var libre := DirAccess.open(CARPETA).get_space_left()
	if libre > 0 and libre < total - hecho + 300000000:
		return "No hay espacio: hacen falta %.1f GB libres." % ((total - hecho) / 1e9 + .3)
	var url := ""
	var fallos := 0
	while hecho < total:
		if parar:
			return "Pausada. Seguirá donde se quedó."
		if url == "":
			url = await _direccion(m)
		var hasta := mini(hecho + TROZO, total) - 1
		var bien := false
		if url != "":
			var r := await _pedir(url, PackedStringArray(["Range: bytes=%d-%d" % [hecho, hasta]]), trozo)
			bien = r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 206 and _medida(trozo) == hasta - hecho + 1
		if not bien:
			fallos += 1
			url = ""
			if fallos > 5:
				return "Se ha cortado la conexión. Seguirá donde se quedó."
			await get_tree().create_timer(2.0 * fallos).timeout
			continue
		fallos = 0
		var f := FileAccess.open(parcial, FileAccess.READ_WRITE)
		f.seek_end()
		var t := FileAccess.open(trozo, FileAccess.READ)
		while t.get_position() < t.get_length():
			f.store_buffer(t.get_buffer(4194304))
		t.close()
		var mal := f.get_error() != OK
		f.close()
		if mal:
			return "No se pudo escribir en el almacenamiento."
		hecho = hasta + 1
		progreso.emit(hecho, total, "Descargando")
	if FileAccess.file_exists(trozo):
		DirAccess.remove_absolute(trozo)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	var g := FileAccess.open(parcial, FileAccess.READ)
	var n := 0
	while g.get_position() < g.get_length():
		h.update(g.get_buffer(8388608))
		n += 1
		if n % 6 == 0:
			progreso.emit(g.get_position(), total, "Comprobando")
			await get_tree().process_frame
	g.close()
	if h.finish().hex_encode() != m.sha:
		DirAccess.remove_absolute(parcial)
		return "El archivo no coincide con el original y se ha borrado."
	DirAccess.rename_absolute(parcial, archivo(clave))
	Juego.guardar_ajuste("ia", clave)
	return ""


func _medida(r: String) -> int:
	var f := FileAccess.open(r, FileAccess.READ)
	return f.get_length() if f else 0


func borrar(clave: String) -> void:
	descansar()
	for x: String in [archivo(clave), archivo(clave) + ".parcial", archivo(clave) + ".trozo"]:
		if FileAccess.file_exists(x):
			DirAccess.remove_absolute(x)
	if Juego.ajuste("ia", "") == clave:
		Juego.guardar_ajuste("ia", "")


## Suelta la memoria del modelo.
func descansar() -> void:
	_charla = null
	_modelo = null
	_usado = ""


func _process(dt: float) -> void:
	# tras unos minutos sin hablar con nadie, libera la memoria
	if _modelo:
		_reloj += dt
		if _reloj > 240.0 and not Juego.bloqueado:
			descansar()


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_PAUSED or que == NOTIFICATION_OS_MEMORY_WARNING:
		if not Juego.bloqueado:
			descansar()


func preparar() -> bool:
	_reloj = 0.0
	var cual := elegido()
	if not lista():
		return false
	if _modelo and _usado == cual:
		return true
	descansar()
	var r := ruta_forzada if ruta_forzada != "" else ProjectSettings.globalize_path(archivo(cual))
	# en la CPU: la gráfica ya está ocupada dibujando la ciudad
	_modelo = await ClassDB.class_call_static("NobodyWhoModel", "create", r, {"use_gpu": false})
	_usado = cual
	return _modelo != null


const OFICIOS := ["camarera", "pescadero", "profesora", "taxista", "enfermera", "jubilado", "estudiante de Derecho", "albañil", "librera", "repartidor", "abogada", "músico callejero"]
const OFICIOS_M := ["camarera", "profesora", "enfermera", "librera", "abogada", "pescadera", "taxista", "estudiante de Derecho", "jubilada", "panadera"]
const OFICIOS_H := ["pescadero", "taxista", "jubilado", "albañil", "repartidor", "músico callejero", "camarero", "profesor", "estudiante de Derecho", "mecánico"]
const NOMBRES_M := ["Carmen", "Lucía", "Pilar", "Noelia", "Rosa", "Inés", "Amparo", "Sara", "Begoña", "Marta"]
const NOMBRES_H := ["Julián", "Paco", "Rubén", "Emilio", "Dani", "Anselmo", "Sergio", "Tomás", "Iker", "Manolo"]
const SECRETOS := ["le debes dinero a tu hermano", "una noche viste a alguien cargar un bulto en un coche y no lo contaste", "en el fondo admiras al Justiciero", "duermes con la luz encendida desde los crímenes", "quieres irte a vivir a Puerto Claro",
	"no soportas a la policía desde que te multaron", "conocías a una de las víctimas y no te caía bien", "has mentido a tu familia sobre tu trabajo"]
const GENIO := {"miedoso": "nervioso y asustadizo; hablas bajo y quieres irte", "curioso": "cotilla y hablador; preguntas tú también", "valiente": "directo, orgulloso y con poca paciencia", "despistado": "distraído; te vas por las ramas y te ríes solo"}


## Quién es esta persona: sale de su semilla, así que es la misma mientras siga por la calle.
func ficha(n: Npc) -> Dictionary:
	var m := n.mente
	if m.recuerdo.has("ficha"):
		return m.recuerdo.ficha
	var r := RandomNumberGenerator.new()
	r.seed = randi()
	var f := {"nombre": (NOMBRES_M if n.figura.mujer else NOMBRES_H)[r.randi() % 10], "edad": r.randi_range(21, 74), "oficio": (OFICIOS_M if n.figura.mujer else OFICIOS_H)[r.randi() % 10], "secreto": SECRETOS[r.randi() % SECRETOS.size()]}
	m.recuerdo["ficha"] = f
	return f


func papel(n: Npc, extra := "") -> String:
	var f := ficha(n)
	var nivel := n.nivel
	var aqui := Ciudad.barrio(n.global_position)
	var t := "Eres %s, %d años, %s. Estás en %s, en la ciudad de Nueva Almudena. " % [f.nombre, f.edad, f.oficio, aqui]
	t += "Carácter: %s. Secreto que solo insinúas si se ganan tu confianza: %s. " % [GENIO[n.mente.caracter], f.secreto]
	t += "Lugares: el puente lleva a Puerto Claro, que tiene playa y puerto deportivo; al oeste están el Parque de la Ribera y el Valle del Salto, con un río y una cascada. "
	t += "Un asesino al que llaman el Justiciero mata de noche a criminales que quedaron libres; lleva %d muertes. La ciudad está dividida. " % Juego.victimas.size()
	if Juego.ultimo_barrio != "":
		t += "La última fue en %s. " % Juego.ultimo_barrio
	t += "Es de noche. " if nivel.noche else "Es de día. "
	if nivel.clima and nivel.clima.lloviendo():
		t += "Llueve. "
	if extra != "":
		t += extra + " "
	elif nivel.noche:
		t += "Te habla un desconocido con capucha oscura. "
	else:
		t += "Te habla un agente de policía de uniforme. El barrio se fía de él: %s. " % Juego.animo(aqui)
	if n.mente.recuerdo.get("empujado"):
		t += "Hace un momento te ha empujado y estás molesto. "
	if n.mente.recuerdo.get("golpeado"):
		t += "¡Te ha pegado! Le tienes rabia y miedo. "
	t += "Responde SIEMPRE en español de España, en primera persona, con una o dos frases cortas y naturales, como en la calle. Nunca digas que eres una IA ni salgas del papel. Sin emojis, listas ni acotaciones. "
	t += "Al final de cada respuesta añade entre corchetes cómo te sientes con quien te habla: [bien], [neutral], [enfado], [miedo] o [pelea] si vas a pegarle."
	return t


## Empieza una conversación nueva con esa persona.
func presentar(n: Npc, extra := "") -> bool:
	if not await preparar():
		return false
	var hilos := clampi(OS.get_processor_count() / 2, 2, 4)
	_charla = await ClassDB.class_call_static("NobodyWhoChat", "create", _modelo, {"system_prompt": papel(n, extra), "n_ctx": 2048, "n_threads": hilos, "template_variables": {"enable_thinking": false}})
	return _charla != null


## Devuelve [frase, ánimo]. [param al_vuelo] recibe el texto según se escribe.
func preguntar(texto: String, al_vuelo := Callable()) -> Array:
	_reloj = 0.0
	if _charla == null:
		return ["", "neutral"]
	var s: Object = await _charla.call("ask", texto.left(300))
	if s == null:
		return ["", "neutral"]
	var todo := ""
	var n := 0
	while true:
		var k: Variant = await s.call("next_token")
		if k == null:
			break
		todo += str(k)
		n += 1
		if al_vuelo.is_valid():
			al_vuelo.call(limpiar(todo)[0])
		if n > 110:
			_charla.call("stop_generation")
			break
	return limpiar(todo)


## Separa la frase de la etiqueta de ánimo.
static func limpiar(t: String) -> Array:
	var animo := "neutral"
	var i := t.rfind("[")
	if i >= 0:
		var e := t.substr(i + 1).to_lower()
		for a: String in ["bien", "enfado", "miedo", "pelea", "neutral"]:
			if e.begins_with(a):
				animo = a
		t = t.left(i)
	t = t.replace("*", "").replace("\"", "").strip_edges()
	return [t, animo]


func _exit_tree() -> void:
	parar = true
	descansar()
