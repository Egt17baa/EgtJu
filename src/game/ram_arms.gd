class_name RamArms
extends SkeletonModifier3D
## Keeps the Demoledor in one piece, whatever its animation and TurretAim do: the skeleton is of a smaller robot, whose
## arms could come apart without it being seen. Its fists and its tracks stay over the floor, its rams do not cross, and
## each arm is a cylinder and a bar in the line from the shoulder to the fist, as long as needed. After TurretAim.
## The places are those of tools/blender/things/miniboss.py, that models it, for its left side.

const SIDES: Array[String] = ["L", "R"]
const SHOULDER: Vector3 = Vector3(1.26, 1.03, 0.0)
const FIST: Vector3 = Vector3(1.26, 0.19, 0.67)
## How far from the shoulder the cylinder ends, and the bar begins inside it.
const MOUTH: float = 0.62
const BAR_START: float = 0.28
## What gets to the floor first: of its fists, with the spurs behind them, of the teeth of its rams, and of its tracks.
const FIST_SOLES: Array[Vector3] = [Vector3(1.0, 0.0, 0.12), Vector3(1.52, 0.0, 0.12), Vector3(0.96, 0.02, 0.82), Vector3(1.56, 0.02, 0.82)]
const RAM_SOLES: Array[Vector3] = [Vector3(0.9, 0.03, 1.24), Vector3(1.63, 0.03, 1.24)]
## What gets first to the middle, where the other arm is: of its fists, and of its rams.
const FIST_INSIDES: Array[Vector3] = [Vector3(0.93, 0.0, 0.1), Vector3(0.93, 0.44, 0.1), Vector3(0.93, 0.0, 0.92), Vector3(0.93, 0.44, 0.92)]
const RAM_INSIDES: Array[Vector3] = [Vector3(0.85, 0.3, 0.86), Vector3(0.85, 1.36, 0.86), Vector3(0.85, 0.3, 1.08), Vector3(0.85, 1.36, 1.08),
		Vector3(0.9, 0.03, 1.24), Vector3(1.16, 1.7, 0.86), Vector3(1.16, 1.7, 1.08), Vector3(1.03, 1.6, 0.56), Vector3(0.96, 0.03, 0.9)]
const TRACK_SOLES: Array[Vector3] = [Vector3(0.67, 0.0, -1.72), Vector3(0.67, 0.0, -0.98)]
## How much of the tilt of the feet the tracks keep: they rock, but do not stand on their tips.
const TRACK_ROCK: float = 0.18


## The bar goes with this bone: the only one along whose length it can grow, that is its Y.
static func bar_bone(side: String) -> StringName:
	return StringName(side + "-PistonArm2b")


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	for i: int in SIDES.size():
		var mirror: Vector3 = Vector3(1.0 - 2.0 * i, 1.0, 1.0)
		_lay_track(skeleton, skeleton.find_bone(SIDES[i] + "-RearFoot"), mirror)
		_place_fist(skeleton, SIDES[i], mirror)
		_stretch_arm(skeleton, SIDES[i], mirror)


func _lay_track(skeleton: Skeleton3D, bone: int, mirror: Vector3) -> void:
	var rest: Transform3D = skeleton.get_bone_global_rest(bone)
	var moved: Transform3D = skeleton.get_bone_global_pose(bone) * rest.affine_inverse()
	var ahead: Vector3 = Vector3(moved.basis.z.x, 0.0, moved.basis.z.z).normalized()
	var flat: Basis = Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead)
	var turned: Basis = Basis(flat.get_rotation_quaternion().slerp(moved.basis.get_rotation_quaternion(), TRACK_ROCK))
	var laid: Transform3D = Transform3D(turned, moved * rest.origin - turned * rest.origin)
	laid.origin.y += _sunk(laid, TRACK_SOLES, mirror)
	skeleton.set_bone_global_pose(bone, laid * rest)


## With its ram, that the same bone holds. Over the floor, and on its own side: when it guards its core they close until
## they meet, as they are twice as wide as what TurretAim was made for.
func _place_fist(skeleton: Skeleton3D, side: String, mirror: Vector3) -> void:
	var hand: Transform3D = _moved(skeleton, side + "-Hand")
	var ram: Transform3D = _moved(skeleton, side + "-Shield")
	var sunk: float = maxf(_sunk(hand, FIST_SOLES, mirror), _sunk(ram, RAM_SOLES, mirror))
	var across: float = maxf(_across(hand, FIST_INSIDES, mirror), _across(ram, RAM_INSIDES, mirror))
	if sunk > 0.0 or across > 0.0:
		var bone: int = skeleton.find_bone(side + "-ARMIK")
		skeleton.set_bone_global_pose(bone, skeleton.get_bone_global_pose(bone).translated(Vector3(across * mirror.x, sunk, 0.0)))


## How a bone has moved whatever goes with it.
func _moved(skeleton: Skeleton3D, title: String) -> Transform3D:
	var bone: int = skeleton.find_bone(title)
	return skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()


func _sunk(moved: Transform3D, soles: Array[Vector3], mirror: Vector3) -> float:
	var lowest: float = 0.0
	for sole: Vector3 in soles:
		lowest = minf(lowest, (moved * (sole * mirror)).y)
	return -lowest


func _across(moved: Transform3D, insides: Array[Vector3], mirror: Vector3) -> float:
	var least: float = 0.0
	for inside: Vector3 in insides:
		least = minf(least, (moved * (inside * mirror)).x * mirror.x)
	return -least


func _stretch_arm(skeleton: Skeleton3D, side: String, mirror: Vector3) -> void:
	var fist: Vector3 = _moved(skeleton, side + "-Hand") * (FIST * mirror)
	var arm: int = skeleton.find_bone(side + "-Arm")
	var arm_rest: Transform3D = skeleton.get_bone_global_rest(arm)
	var held: Transform3D = _moved(skeleton, side + "-Arm")
	var shoulder: Vector3 = held * (SHOULDER * mirror)
	var way: Vector3 = shoulder.direction_to(fist)
	var turned: Basis = Basis(Quaternion((held.basis * ((FIST - SHOULDER) * mirror)).normalized(), way)) * held.basis
	skeleton.set_bone_global_pose(arm, Transform3D(turned, shoulder - turned * (SHOULDER * mirror)) * arm_rest)
	var bar: int = skeleton.find_bone(bar_bone(side))
	var bar_rest: Transform3D = skeleton.get_bone_global_rest(bar)
	var along: Basis = turned * bar_rest.basis
	along = Basis(Quaternion(-along.y.normalized(), way)) * along
	along.y *= (shoulder.distance_to(fist) - BAR_START) / (SHOULDER.distance_to(FIST) - BAR_START)
	skeleton.set_bone_global_pose(bar, Transform3D(along, fist - along * (bar_rest.affine_inverse() * (FIST * mirror))))
