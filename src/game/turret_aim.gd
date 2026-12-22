class_name TurretAim
extends SkeletonModifier3D
## Turns the cannon of the walker over whatever its animation is doing.

## From straight ahead of the robot, to its left, and upwards, in radians.
var yaw: float = 0.0
var pitch: float = 0.0
## Moves the cannon back after a shot, in metres.
var recoil: float = 0.0

var _turret: int = -1


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if _turret == -1:
		_turret = skeleton.find_bone(&"Cannon-TrackTurret")
	var pose: Transform3D = skeleton.get_bone_global_pose(_turret)
	var turned: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	skeleton.set_bone_global_pose(_turret,
			Transform3D(turned * pose.basis, pose.origin + turned * Vector3.FORWARD * recoil))
