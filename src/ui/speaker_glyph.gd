class_name SpeakerGlyph
extends Control
## A small sign of who speaks, which moves while they do.

const TURN_SPEED: float = 1.6
const CALM_RATE: float = 5.0

var speaker: StringName = &"":
	set(value):
		speaker = value
		queue_redraw()
var is_talking: bool = false

var _time: float = 0.0
## From 0, silent, to 1.
var _voice: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_voice = lerpf(_voice, 1.0 if is_talking else 0.12, 1.0 - exp(-CALM_RATE * delta))
	queue_redraw()


func _draw() -> void:
	var color: Color = NeonTheme.speaker_color(speaker)
	var center: Vector2 = size / 2.0
	var radius: float = minf(size.x, size.y) / 2.0
	match speaker:
		&"eco", &"voice":
			_draw_hole(center, radius, color)
		&"log", &"ibarra", &"berrocal", &"odile", &"lito", &"nela":
			_draw_wave(center, radius, color)
		_:
			_draw_visor(center, radius, color)


## A calm voice with a ring that turns around a dark disc. It is not a coincidence.
func _draw_hole(center: Vector2, radius: float, color: Color) -> void:
	var beat: float = 1.0 + 0.07 * _voice * sin(_time * 13.0)
	for ring: int in 3:
		var reach: float = radius * (0.62 + 0.17 * ring) * beat
		var start: float = _time * TURN_SPEED * (1.0 - 0.25 * ring) + ring * 2.1
		draw_arc(center, reach, start, start + TAU * (0.72 - 0.16 * ring), 40,
				Color(color, 0.95 - 0.28 * ring), 5.0 - ring, true)
	draw_circle(center, radius * 0.42 * beat, Color(0.0, 0.0, 0.0, 0.95))
	draw_arc(center, radius * 0.42 * beat, 0.0, TAU, 40, Color.WHITE, 2.0, true)


## The voice of a recording.
func _draw_wave(center: Vector2, radius: float, color: Color) -> void:
	var bars: int = 9
	for i: int in bars:
		var x: float = lerpf(-0.8, 0.8, float(i) / (bars - 1)) * radius
		var swing: float = absf(sin(_time * 7.0 + i * 1.9) * sin(_time * 4.3 + i * 0.7))
		var height: float = radius * lerpf(0.1, 0.25 + 0.65 * swing, _voice)
		draw_line(center + Vector2(x, -height), center + Vector2(x, height), color, 5.0)


## The visor of a robot: one eye, two for a VEGA, and a crest for the guardian.
func _draw_visor(center: Vector2, radius: float, color: Color) -> void:
	var face: Rect2 = Rect2(center - Vector2(0.78, 0.5) * radius, Vector2(1.56, 1.0) * radius)
	draw_style_box(NeonTheme.panel(color, Color(color, 0.1)), face)
	var glow: float = lerpf(0.55, 1.0, _voice * (0.5 + 0.5 * sin(_time * 21.0)))
	if speaker in [&"vega", &"vega_4"]:
		for side: float in [-1.0, 1.0] as Array[float]:
			draw_circle(center + Vector2(side * 0.33 * radius, 0.0), radius * 0.15, Color(color, glow))
		return
	draw_rect(Rect2(center - Vector2(0.45, 0.09) * radius, Vector2(0.9, 0.18) * radius), Color(color, glow))
	if speaker == &"guardian":
		var top: float = center.y - radius * 0.5
		draw_colored_polygon([Vector2(center.x - radius * 0.5, top - 4.0), Vector2(center.x, top - radius * 0.4),
				Vector2(center.x + radius * 0.5, top - 4.0)], Color(color, 0.85))
