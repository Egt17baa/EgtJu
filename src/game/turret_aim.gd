class_name TurretAim
extends SkeletonModifier3D
## Turns the cannon of the walker, lets its broken shield hang and closes its arms, over
## whatever its animation is doing.

## The hands, which carry the shields, and the arms that reach for them. To close, for the
## left side: where the hand goes and how much its shield leans out, so that the cannon fits
## between both. The left one stays a little ahead of the other.
const HANDS: Array[StringName] = [&"L-ARMIK", &"R-ARMIK"]
const ARMS: Array[StringName] = [&"L-Arm", &"R-Arm"]
const GUARD_SHIFT: Vector3 = Vector3(-1.14, -0.12, 0.8)
const GUARD_LEAN: float = 0.25
const GUARD_AHEAD: float = 0.16

## From straight ahead of the robot, to its left, and upwards, in radians.
var yaw: float = 0.0
var pitch: float = 0.0
## Moves the cannon back after a shot, in metres.
var recoil: float = 0.0
## Around its own barrels, in radians: for a gun that has several.
var spin: float = 0.0

## Angle at which its right shield hangs.
var loose: float = 0.0
## From 0 to 1: its arms come together in front of its chest.
var guard: float = 0.0

var _turret: int = -1
var _shield: int = -1


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if _turret == -1:
		_turret = skeleton.find_bone(&"Cannon-TrackTurret")
		_shield = skeleton.find_bone(&"R-Shield")
	var pose: Transform3D = skeleton.get_bone_global_pose(_turret)
	var turned: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	skeleton.set_bone_global_pose(_turret,
			Transform3D(turned * pose.basis, pose.origin + turned * Vector3.FORWARD * recoil))
	if spin != 0.0:
		var bone: int = skeleton.find_bone(&"CannonAnimRecoil")
		var gun: Transform3D = skeleton.get_bone_global_pose(bone)
		var ahead: Vector3 = (gun.basis * skeleton.get_bone_global_rest(bone).basis.inverse() * Vector3.BACK).normalized()
		skeleton.set_bone_global_pose(bone, Transform3D(Basis(ahead, spin) * gun.basis, gun.origin))
	if guard > 0.0:
		_close_arms(skeleton)
	if loose != 0.0:
		var hung: Transform3D = skeleton.get_bone_global_pose(_shield)
		skeleton.set_bone_global_pose(_shield, Transform3D(Basis(Vector3.BACK, -loose) * hung.basis, hung.origin))


func _close_arms(skeleton: Skeleton3D) -> void:
	for i: int in HANDS.size():
		var side: float = 1.0 - 2.0 * i
		var bone: int = skeleton.find_bone(HANDS[i])
		var hand: Transform3D = skeleton.get_bone_global_pose(bone)
		var shift: Vector3 = Vector3(GUARD_SHIFT.x * side, GUARD_SHIFT.y, GUARD_SHIFT.z + GUARD_AHEAD * (1 - i))
		var moved: Vector3 = hand.origin + shift * guard
		skeleton.set_bone_global_pose(bone, Transform3D(Basis(Vector3.BACK, -GUARD_LEAN * side * guard) * hand.basis, moved))
		bone = skeleton.find_bone(ARMS[i])
		var arm: Transform3D = skeleton.get_bone_global_pose(bone)
		var turn: Quaternion = Quaternion(arm.origin.direction_to(hand.origin), arm.origin.direction_to(moved))
		skeleton.set_bone_global_pose(bone, Transform3D(Basis(turn) * arm.basis, arm.origin))
