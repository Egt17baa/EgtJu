class_name UpgradeIcon
extends Control
## The drawing of each upgrade, with a few lines on a square of 2x2 around the center.


var upgrade: StringName = &"":
	set(value):
		upgrade = value
		queue_redraw()
var color: Color = NeonTheme.CYAN
## How thick the lines are.
var line: float = 4.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var unit: float = minf(size.x, size.y) / 2.0
	draw_set_transform(size / 2.0, 0.0, Vector2.ONE)
	match upgrade:
		&"capacity":
			_circle(Vector2.ZERO, 0.3 * unit, true)
			for i: int in 6:
				_circle(Vector2.from_angle(i * TAU / 6.0) * 0.72 * unit, 0.15 * unit, i % 2 == 0)
		&"wide_magnet":
			_circle(Vector2.ZERO, 0.18 * unit, true)
			for i: int in 3:
				_arc(Vector2.ZERO, (0.42 + 0.25 * i) * unit, -0.75, 0.75)
				_arc(Vector2.ZERO, (0.42 + 0.25 * i) * unit, PI - 0.75, PI + 0.75)
		&"double_launch":
			for x: float in [-0.36, 0.36] as Array[float]:
				_line([Vector2(x, 0.8), Vector2(x, -0.7)], unit)
				_line([Vector2(x - 0.26, -0.4), Vector2(x, -0.75), Vector2(x + 0.26, -0.4)], unit)
		&"blast":
			for i: int in 8:
				var way: Vector2 = Vector2.from_angle(i * TAU / 8.0)
				_line([way * 0.42, way * (0.92 if i % 2 == 0 else 0.7)], unit)
			_circle(Vector2.ZERO, 0.22 * unit, true)
		&"tough_shield":
			_line([Vector2(0, -0.85), Vector2(0.7, -0.55), Vector2(0.62, 0.2), Vector2(0, 0.85),
					Vector2(-0.62, 0.2), Vector2(-0.7, -0.55), Vector2(0, -0.85)], unit)
			_line([Vector2(-0.32, -0.02), Vector2(-0.06, 0.26), Vector2(0.36, -0.3)], unit)
		&"repair":
			_circle(Vector2.ZERO, 0.82 * unit, false)
			_line([Vector2(-0.42, 0), Vector2(0.42, 0)], unit, 2.2)
			_line([Vector2(0, -0.42), Vector2(0, 0.42)], unit, 2.2)
		&"fast_legs":
			for i: int in 3:
				var x: float = -0.62 + 0.45 * i
				_line([Vector2(x, -0.55), Vector2(x + 0.42, 0), Vector2(x, 0.55)], unit)
		&"late_overload":
			_circle(Vector2.ZERO, 0.8 * unit, false)
			_line([Vector2(0, -0.5), Vector2(0, 0), Vector2(0.36, 0.24)], unit)
			_line([Vector2(-0.2, -0.98), Vector2(0.2, -0.98)], unit)


func _circle(at: Vector2, radius: float, is_filled: bool) -> void:
	if is_filled:
		draw_circle(at, radius, color, true, -1.0, true)
	else:
		draw_arc(at, radius, 0.0, TAU, 48, color, line, true)


func _arc(at: Vector2, radius: float, from: float, to: float) -> void:
	draw_arc(at, radius, from, to, 24, color, line, true)


func _line(points: PackedVector2Array, unit: float, thickness: float = 1.0) -> void:
	for i: int in points.size():
		points[i] *= unit
	draw_polyline(points, color, line * thickness, true)
