class_name BoxOverlap
extends RefCounted
## How far into each other two boxes are, however they are turned.


## In metres, by the way in which they would part the soonest; 0 if they do not touch. Neither of them is scaled.
static func depth(a: Transform3D, a_half: Vector3, b: Transform3D, b_half: Vector3) -> float:
	var gap: Vector3 = b.origin - a.origin
	var least: float = INF
	for axis: Vector3 in _axes(a.basis, b.basis):
		var over: float = _reach(a.basis, a_half, axis) + _reach(b.basis, b_half, axis) - absf(gap.dot(axis))
		if over <= 0.0:
			return 0.0
		least = minf(least, over)
	return least


static func _axes(a: Basis, b: Basis) -> PackedVector3Array:
	var axes: PackedVector3Array = [a.x, a.y, a.z, b.x, b.y, b.z]
	for i: int in 3:
		for j: int in 3:
			var across: Vector3 = a[i].cross(b[j])
			if across.length_squared() > 0.0001:
				axes.append(across.normalized())
	return axes


static func _reach(turned: Basis, half: Vector3, axis: Vector3) -> float:
	return absf(turned.x.dot(axis)) * half.x + absf(turned.y.dot(axis)) * half.y + absf(turned.z.dot(axis)) * half.z
