class_name UpgradeIcon
extends Control
## The piece of each upgrade: painted steel with the light of its family set into it. It is
## drawn on a square of 2x2 around the center. On a card it goes in a socket of its own.

## What it makes better: the vortex, what is thrown or the robot. Only a help to group them:
## the drawing and the name tell each one.
const VORTEX: Color = NeonTheme.VIOLET
const THROW: Color = NeonTheme.CYAN
const ROBOT: Color = NeonTheme.MINT
const COLORS: Dictionary[StringName, Color] = {
	&"capacity": VORTEX, &"wide_magnet": VORTEX, &"late_overload": VORTEX,
	&"double_launch": THROW, &"blast": THROW,
	&"tough_shield": ROBOT, &"repair": ROBOT, &"fast_legs": ROBOT,
}
const STEEL_TOP: Color = Color(0.98, 0.99, 1.0)
const STEEL_BOTTOM: Color = Color(0.5, 0.6, 0.78)
## Of the piece, in its socket.
const SOCKET_PART: float = 0.84

static var _glow: GradientTexture2D

var upgrade: StringName = &"":
	set(value):
		upgrade = value
		color = COLORS.get(value, THROW)
		queue_redraw()
var color: Color = THROW
var has_socket: bool = false

var _unit: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	_unit = minf(size.x, size.y) / 2.0
	if has_socket:
		_draw_socket()
		_unit *= SOCKET_PART
	draw_set_transform(size / 2.0, 0.0, Vector2.ONE)
	match upgrade:
		&"capacity":
			_tube(NeonDraw.circle(Vector2.ZERO, 0.74), true)
			for i: int in 6:
				_ball(Vector2.from_angle(i * TAU / 6.0 + 0.3) * 0.74, 0.17)
			_disc(Vector2.ZERO, 0.36, NeonTheme.INK)
			_tube(NeonDraw.circle(Vector2.ZERO, 0.36), true)
		&"wide_magnet":
			var arch: PackedVector2Array = NeonDraw.arc(Vector2(0.0, 0.2), 0.66, 0.0, PI, 20)
			arch.append_array([Vector2(-0.66, -0.12), Vector2(-0.28, -0.12)])
			arch.append_array(NeonDraw.arc(Vector2(0.0, 0.2), 0.28, PI, 0.0, 14))
			arch.append_array([Vector2(0.28, -0.12), Vector2(0.66, -0.12)])
			_steel(arch)
			for side: float in [-1.0, 1.0] as Array[float]:
				_shape([Vector2(side * 0.28, -0.4), Vector2(side * 0.66, -0.4), Vector2(side * 0.66, -0.16), Vector2(side * 0.28, -0.16)], color)
			_tube(NeonDraw.arc(Vector2(0.0, -0.34), 0.3, -PI + 0.5, -0.5, 12))
			_tube(NeonDraw.arc(Vector2(0.0, -0.34), 0.58, -PI + 0.5, -0.5, 14))
		&"double_launch":
			for x: float in [-0.42, 0.42] as Array[float]:
				_steel([Vector2(x, -0.92), Vector2(x + 0.32, -0.22), Vector2(x + 0.13, -0.3), Vector2(x + 0.13, 0.28),
						Vector2(x - 0.13, 0.28), Vector2(x - 0.13, -0.3), Vector2(x - 0.32, -0.22)])
				_tube([Vector2(x, -0.6), Vector2(x, 0.14)])
				_tube([Vector2(x, 0.46), Vector2(x, 0.92)])
		&"blast":
			for i: int in 8:
				var way: Vector2 = Vector2.from_angle(i * TAU / 8.0 - PI / 2.0)
				var far: float = 0.98 if i % 2 == 0 else 0.8
				_steel([way * far, way.rotated(0.24) * 0.46, way.rotated(-0.24) * 0.46])
			_tube(NeonDraw.circle(Vector2.ZERO, 0.42), true)
			_disc(Vector2.ZERO, 0.24, color.lerp(Color.WHITE, 0.55))
		&"tough_shield":
			_steel([Vector2(0, -0.92), Vector2(0.76, -0.62), Vector2(0.68, 0.2), Vector2(0.4, 0.62), Vector2(0, 0.92),
					Vector2(-0.4, 0.62), Vector2(-0.68, 0.2), Vector2(-0.76, -0.62)])
			_shape([Vector2(0, -0.66), Vector2(0.52, -0.45), Vector2(0.46, 0.14), Vector2(0.27, 0.44), Vector2(0, 0.64),
					Vector2(-0.27, 0.44), Vector2(-0.46, 0.14), Vector2(-0.52, -0.45)], Color(0.09, 0.14, 0.26))
			_tube([Vector2(-0.26, -0.04), Vector2(-0.06, 0.2), Vector2(0.28, -0.26)])
		&"repair":
			_steel([Vector2(-0.22, -0.68), Vector2(0.22, -0.68), Vector2(0.22, -0.22), Vector2(0.68, -0.22),
					Vector2(0.68, 0.22), Vector2(0.22, 0.22), Vector2(0.22, 0.68), Vector2(-0.22, 0.68),
					Vector2(-0.22, 0.22), Vector2(-0.68, 0.22), Vector2(-0.68, -0.22), Vector2(-0.22, -0.22)])
			_tube([Vector2(-0.4, 0.0), Vector2(0.4, 0.0)])
			_tube([Vector2(0.0, -0.4), Vector2(0.0, 0.4)])
			for turn: float in [0.0, PI] as Array[float]:
				_tube(NeonDraw.arc(Vector2.ZERO, 0.92, turn - 1.2, turn + 0.5, 18))
		&"fast_legs":
			for i: int in 3:
				var x: float = -0.92 + 0.56 * i
				_steel([Vector2(x, -0.66), Vector2(x + 0.26, -0.66), Vector2(x + 0.72, 0.0), Vector2(x + 0.26, 0.66),
						Vector2(x, 0.66), Vector2(x + 0.46, 0.0)])
			_tube([Vector2(0.33, -0.56), Vector2(0.72, 0.0), Vector2(0.33, 0.56)])
		&"late_overload":
			_steel([Vector2(-0.18, -1.0), Vector2(0.18, -1.0), Vector2(0.18, -0.7), Vector2(-0.18, -0.7)])
			_disc(Vector2(0.0, 0.1), 0.82, STEEL_BOTTOM.lerp(STEEL_TOP, 0.62))
			_disc(Vector2(0.0, 0.1), 0.64, Color(0.09, 0.14, 0.26))
			_tube(NeonDraw.arc(Vector2(0.0, 0.1), 0.46, -PI / 2.0, 2.4, 22))
			_steel([Vector2(-0.06, 0.18), Vector2(0.0, -0.32), Vector2(0.06, 0.18)])


## A hole in the card, lit from inside.
func _draw_socket() -> void:
	var well: Rect2 = Rect2(Vector2.ZERO, size)
	var shape: PackedVector2Array = NeonDraw.cut_rect(well, 14.0)
	NeonDraw.fill(get_canvas_item(), shape, well, Color(0.01, 0.02, 0.06, 0.85), Color(color.darkened(0.72), 0.85))
	var center: Vector2 = size / 2.0
	draw_texture_rect(_glow_texture(), Rect2(center - Vector2(size.y, size.y / 2.0), Vector2(size.y * 2.0, size.y)), false, Color(color, 0.55))
	for i: int in 4:
		var turn: float = PI / 4.0 + i * PI / 2.0
		draw_arc(center, _unit * 0.93, turn - 0.5, turn + 0.5, 16, Color(color, 0.6), 2.0, true)
	NeonDraw.line(get_canvas_item(), shape, Color(color, 0.35), 1.5, true)


func _steel(points: PackedVector2Array) -> void:
	points = _sized(points)
	var limits: Rect2 = Rect2(Vector2(0.0, -_unit), Vector2(0.0, 2.0 * _unit))
	NeonDraw.line(get_canvas_item(), points, Color(NeonTheme.INK, 0.8), maxf(_unit * 0.09, 2.0), true)
	NeonDraw.fill(get_canvas_item(), points, limits, STEEL_TOP, STEEL_BOTTOM)


func _shape(points: PackedVector2Array, fill: Color) -> void:
	draw_colored_polygon(_sized(points), fill)


func _disc(at: Vector2, radius: float, fill: Color) -> void:
	draw_circle(at * _unit, radius * _unit, fill, true, -1.0, true)


func _ball(at: Vector2, radius: float) -> void:
	_disc(at, radius + 0.05, NeonTheme.INK)
	_disc(at, radius, STEEL_BOTTOM)
	_disc(at - Vector2.ONE * radius * 0.22, radius * 0.68, STEEL_TOP)


func _tube(points: PackedVector2Array, is_closed: bool = false) -> void:
	NeonDraw.tube(get_canvas_item(), _sized(points), color, maxf(_unit * 0.075, 1.8), maxf(_unit * 0.24, 4.0), is_closed)


func _sized(points: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(0.0, Vector2.ONE * _unit, 0.0, Vector2.ZERO) * points


static func _glow_texture() -> GradientTexture2D:
	if _glow == null:
		var gradient: Gradient = Gradient.new()
		gradient.offsets = [0.0, 0.45, 1.0]
		gradient.colors = [Color(1, 1, 1, 1), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0)]
		_glow = GradientTexture2D.new()
		_glow.gradient = gradient
		_glow.width = 128
		_glow.height = 128
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
	return _glow
