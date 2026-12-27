class_name Credits
extends Menu
## Who made what is in the game, and under which license. The addresses are only text:
## the game never opens a browser nor uses the network. It scrolls by itself until
## someone moves it.

signal closed

const WIDTH: float = 940.0
const SCROLL_SPEED: float = 34.0
const KEY_SCROLL_SPEED: float = 700.0
## Before it starts to move, and before it starts again.
const REST_SECONDS: float = 3.0

## Titles, and what goes under them.
const SECTIONS: Array[Array] = [
	["Vórtice", "Un juego libre bajo la licencia GNU AGPL-3.0.\nPuedes usarlo, estudiarlo, cambiarlo y compartirlo."],
	["Personaje, robots, reactor, objetos y sonidos", "«Third Person Shooter Demo» de Godot Engine\n"
			+ "© 2018 Juan Linietsky y Fernando Miguel Calabró\n"
			+ "Licencia Creative Commons Atribución 3.0 (CC-BY 3.0)\n"
			+ "https://creativecommons.org/licenses/by/3.0/legalcode\n"
			+ "Origen: https://github.com/godotengine/tps-demo\n"
			+ "Modificado: piezas sueltas, texturas reducidas, iluminación nueva y sonidos recortados.\n"
			+ "Los demás sonidos se han hecho para Vórtice, con código."],
	["Música", "Christian Fernando Perucchi, © 2018\n"
			+ "De la misma demostración, con licencia CC-BY 3.0\n"
			+ "https://creativecommons.org/licenses/by/3.0/legalcode\n"
			+ "Origen: https://github.com/godotengine/tps-demo\n"
			+ "Modificada: fragmentos repetidos, filtros y capas añadidas."],
	["Materiales", "Obra derivada: muchos de los materiales originales de Substance Painter "
			+ "de esa demostración fueron cedidos amablemente por GameTextures.com\n"
			+ "https://gametextures.com"],
	["Paredes, suelos y puertas", "Modular SciFi MegaKit, de Quaternius\n"
			+ "Licencia CC0 1.0, dominio público\n"
			+ "https://creativecommons.org/publicdomain/zero/1.0/\n"
			+ "Origen: https://quaternius.com/packs/modularscifimegakit.html"],
	["Bidones, armarios, tuberías, rocas y demás objetos", "Modelos de Poly Haven, con licencia CC0 1.0, dominio público\n"
			+ "Gracias a Mateusz Sadek, Michał Wiśniewski, Galo Benivegna, Jorge Camacho, Serhii Khromov, "
			+ "Ulan Cabanilla, James Ray Cock, Riley Queen, Greg Zaal, Rico Cilliers, Jenelle van Heerden y Dario Barresi\n"
			+ "https://creativecommons.org/publicdomain/zero/1.0/\n"
			+ "Origen: https://polyhaven.com"],
	["Arañazos, suciedad y desgaste", "Superficies de ambientCG, de Lennart Demes, con licencia CC0 1.0, dominio público\n"
			+ "https://creativecommons.org/publicdomain/zero/1.0/\n"
			+ "Origen: https://ambientcg.com"],
	["Letra", "Chakra Petch, de Cadson Demak\n"
			+ "© 2018, los autores del proyecto Chakra Petch\n"
			+ "Licencia SIL Open Font License 1.1\n"
			+ "https://openfontlicense.org\n"
			+ "Origen: https://github.com/google/fonts"],
	["Motor", "Godot Engine, licencia MIT\n"
			+ "© 2014-presente, los colaboradores de Godot Engine\n"
			+ "© 2007-2014, Juan Linietsky y Ariel Manzur\n"
			+ "https://godotengine.org/license"],
]

var _scroll: ScrollContainer = ScrollContainer.new()
var _content: VBoxContainer = VBoxContainer.new()
var _heading: Label
var _message: Label
var _button: NeonButton
var _rest_time: float = 0.0
## Where it is, with decimals.
var _position: float = 0.0


func _ready() -> void:
	super()
	closes_with_b = true
	_scroll.custom_minimum_size = Vector2(WIDTH, 500)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_content)
	_heading = _add_line(NeonTheme.title("", 52, NeonTheme.TEXT))
	_message = _add_line(NeonTheme.label("", 27, NeonTheme.AMBER))
	for section: Array in SECTIONS:
		_add_gap(26.0)
		_add_line(NeonTheme.title(section[0], 26, NeonTheme.CYAN))
		_add_line(NeonTheme.label(section[1], 24, NeonTheme.TEXT))
	_add_gap(30.0)
	_add_line(NeonTheme.label("Los avisos completos y las licencias de todos los componentes "
			+ "están en THIRD_PARTY_LICENSES.txt, dentro del paquete del juego.", 22, NeonTheme.DIM_TEXT))
	_add_gap(40.0)
	_button = add_button("Volver", go_back, NeonButton.PRIMARY)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if absf(_scroll.scroll_vertical - _position) > 1.5:
		# A finger, the wheel or the bar moved it.
		_position = _scroll.scroll_vertical
		_rest_time = REST_SECONDS
	var keys: float = Input.get_axis(&"ui_up", &"ui_down")
	if keys != 0.0:
		_rest_time = REST_SECONDS
	_rest_time -= delta
	var speed: float = keys * KEY_SCROLL_SPEED
	if _rest_time <= 0.0:
		speed = SCROLL_SPEED
	var most: float = _content.size.y - _scroll.size.y
	_position = clampf(_position + speed * delta, 0.0, maxf(most, 0.0))
	_scroll.scroll_vertical = roundi(_position)


## The menu below has already darkened the game, but this is a lot to read.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NeonTheme.INK, 0.45))


## From the menu. At the end of the story it says something else.
func open() -> void:
	present("Créditos", "")


func present(heading: String, message: String, button: String = "Volver") -> void:
	_heading.text = heading.to_upper()
	_message.text = message
	_message.visible = not message.is_empty()
	_button.text = button
	_position = 0.0
	_scroll.scroll_vertical = 0
	_rest_time = REST_SECONDS
	super.open()


func go_back() -> void:
	close()
	closed.emit()


func _add_line(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)
	return label


func _add_gap(height: float) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(gap)
