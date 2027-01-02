# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Memoria
## Memoria que queda libre de verdad y qué modelo de IA cabe en ella.

const MARGEN := .7              ## Con esta parte de lo que pide un modelo, funciona: el sistema relee del archivo lo que no cabe.

static var forzada := -1        ## Solo pruebas: bytes libres.


static var _via := 0            ## La forma de leer que ha funcionado.


## Bytes que se pueden ocupar sin que el sistema cierre nada; 0 si no se sabe.
static func libre() -> int:
	if forzada >= 0:
		return forzada
	# Godot da «free» y el intercambio; en Android y Linux la cifra buena es MemAvailable
	var n := leer(_meminfo(), "MemAvailable")
	return n if n > 0 else maxi(0, OS.get_memory_info().available)


## Bytes que tiene el aparato; 0 si no se sabe.
static func total() -> int:
	var n := leer(_meminfo(), "MemTotal")
	return n if n > 0 else maxi(0, OS.get_memory_info().physical)


## En Android, Godot no deja abrir rutas del sistema (get_memory_info tampoco puede): se llega subiendo desde user://,
## que se abre sin pasar por ese filtro, y si no, con «cat».
static func _meminfo() -> String:
	if OS.get_name() not in ["Android", "Linux"]:
		return ""
	for k in 3:
		var t := ""
		var via := (_via + k) % 3
		if via < 2:
			var f := FileAccess.open(["/proc/meminfo", "user://" + "../".repeat(12) + "proc/meminfo"][via], FileAccess.READ)
			if f:
				for linea in 8:
					t += f.get_line() + "\n"
		else:
			var r := []
			OS.execute("cat", ["/proc/meminfo"], r)
			t = "".join(r)
		if leer(t, "MemTotal") > 0:
			_via = via
			return t
	return ""


## Bytes de la línea «MemAvailable:  123 kB» de [param texto]; 0 si no está.
static func leer(texto: String, campo: String) -> int:
	for l in texto.split("\n"):
		if l.begins_with(campo + ":"):
			return l.get_slice(":", 1).strip_edges().to_int() * 1024
	return 0


## El primero de [param orden] que cabe con holgura; si no hay, el que quepa justo y pida menos; si no, "".
static func elegir(orden: Array, modelos: Dictionary, hay: int) -> String:
	if orden.is_empty():
		return ""
	if hay <= 0:      # no se sabe: manda el orden
		return orden[0]
	for m: String in orden:
		if hay >= int(modelos[m].memoria):
			return m
	var menor: String = orden[0]
	for m: String in orden:
		if modelos[m].memoria < modelos[menor].memoria:
			menor = m
	return menor if hay >= int(modelos[menor].memoria * MARGEN) else ""
