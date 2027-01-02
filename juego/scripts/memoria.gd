# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Memoria
## Memoria que queda libre de verdad y qué modelo de IA cabe en ella.

const MARGEN := .7              ## Con esta parte de lo que pide un modelo, funciona: el sistema relee del archivo lo que no cabe.

static var forzada := -1        ## Solo pruebas: bytes libres.


## Bytes que se pueden ocupar sin que el sistema cierre nada; 0 si no se sabe.
static func libre() -> int:
	if forzada >= 0:
		return forzada
	# Godot da «free» y el intercambio; en Android y Linux la cifra buena es MemAvailable
	var f := FileAccess.open("/proc/meminfo", FileAccess.READ)
	if f:
		for k in 8:
			var n := leer(f.get_line())
			if n > 0:
				return n
	return maxi(0, OS.get_memory_info().available)


## Bytes de una línea «MemAvailable:  123 kB»; 0 si es otra.
static func leer(linea: String) -> int:
	return linea.get_slice(":", 1).strip_edges().to_int() * 1024 if linea.begins_with("MemAvailable:") else 0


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
