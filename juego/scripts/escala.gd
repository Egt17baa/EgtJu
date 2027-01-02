# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Escala
extends RefCounted
## Resolución 3D y fotogramas en el móvil: baja la resolución si no se llega y la recupera poco a poco.
## Cada cambio de resolución obliga a rehacer las imágenes de trabajo y puede notarse: se cambia poco, y lo que no ha servido se reintenta cada vez más tarde.
## Solo decide; quien la usa aplica [member escala] y [method limite].

const MINIMA := .5
const VENTANA := 1.5            ## Segundos que dura cada medida.
const TIRON := .25              ## Un fotograma más largo es una carga, no falta de potencia.

var pedidos := 60               ## Fotogramas elegidos en Ajustes.
var pantalla := 60.0            ## Refresco de la pantalla.
var tope := 1.0                 ## La de la calidad elegida.
var escala := 1.0
var a_60 := false               ## A más de 60 manda el procesador: fijos a 60 van mejor y calientan menos.
var _tiempo := 0.0
var _fotogramas := 0
var _espera := 4.0
var _bajadas := 0
var _antes := 999.0
var _desde := 1.0
var _reintento := 0.0
var _plazo := 300.0
var _reposo := 0.0              ## Tras ver que bajar no sirve, tiempo sin volver a intentarlo.
var _descanso := 30.0           ## Lo que durará el próximo reposo.
var _techo := 1.0               ## Resolución de la que no se pasa mientras dure [member _calma].
var _calma := 0.0
var _castigo := 120.0
var _subida := 999.0            ## Segundos desde la última subida.


func elegir_fps(n: int) -> void:
	pedidos = n
	a_60 = false
	_plazo = 300.0
	_empezar()


func elegir_tope(t: float) -> void:
	tope = t
	escala = t
	_empezar()


## Ajustes nuevos: lo aprendido con los de antes no vale.
func _empezar() -> void:
	_reposo = 0.0
	_descanso = 30.0
	_calma = 0.0
	_castigo = 120.0
	_subida = 999.0
	_olvidar()


func _olvidar() -> void:
	_tiempo = 0.0
	_fotogramas = 0
	_bajadas = 0
	_antes = 999.0


func _fijar_60() -> void:
	a_60 = true
	_reintento = _plazo
	escala = tope
	_olvidar()


## Con menos resolución no va más rápido: se recupera la imagen y no se insiste en un rato.
func _rendirse() -> void:
	_olvidar()
	escala = _desde
	_espera = 30.0
	_reposo = _descanso
	_descanso = minf(_descanso * 4.0, 480.0)


func meta() -> float:
	return 60.0 if a_60 else minf(pedidos, pantalla if pantalla > 30.0 else 60.0)


## Tope de fotogramas que hay que poner. En menús y pausa no hacen falta más de 60.
func limite(jugando := true) -> int:
	return 60 if a_60 or not jugando else pedidos


## Cuenta un fotograma. Devuelve si ha cambiado algo.
func medir(dt: float) -> bool:
	if dt > TIRON:
		_olvidar()
		return false
	if a_60:
		_reintento -= dt
		if _reintento <= 0.0:      # quizá ya se ha enfriado o hay menos gente: se vuelve a probar, cada vez más tarde
			a_60 = false
			_plazo = minf(_plazo * 2.0, 1200.0)
			_olvidar()
			return true
	_tiempo += dt
	_fotogramas += 1
	if _tiempo < VENTANA:
		return false
	var fps := _fotogramas / _tiempo
	_tiempo = 0.0
	_fotogramas = 0
	_subida += VENTANA
	_calma = maxf(_calma - VENTANA, 0.0)
	var m := meta()
	if fps < m * .85 and _reposo <= 0.0:
		if escala <= MINIMA:      # ya no hay de dónde bajar
			if m <= 60.0:
				if _bajadas == 0 or fps >= _antes * 1.05:
					return false
				_rendirse()
				return true
			_fijar_60()
			return true
		if _bajadas == 0:
			_desde = escala
		# si bajar no da más fotogramas, el límite no es la resolución: se recupera
		_bajadas = _bajadas + 1 if fps < _antes * 1.05 else 0
		_antes = fps
		if _bajadas >= (2 if m > 60.0 else 4):
			_bajadas = 0
			_antes = 999.0
			if m > 60.0:
				_fijar_60()
			else:
				_rendirse()
			return true
		escala = maxf(MINIMA, escala - (.12 if fps < m * .67 else .06))
		_espera = 20.0
		if _subida < 30.0:      # se acababa de subir y no aguanta: ese es el techo por ahora
			_techo = escala
			_calma = _castigo
			_castigo = minf(_castigo * 2.0, 960.0)
			_subida = 999.0
		return true
	_reposo = maxf(_reposo - VENTANA, 0.0)
	if fps > m * .95 and escala < (minf(tope, _techo) if _calma > 0.0 else tope):
		_bajadas = 0
		_antes = 999.0
		_espera -= VENTANA
		if _espera <= 0.0:
			_espera = 20.0
			_subida = 0.0
			escala = minf(tope, escala + .1)
			return true
	return false
