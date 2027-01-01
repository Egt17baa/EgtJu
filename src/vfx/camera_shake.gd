class_name CameraShake
extends Node
## Shakes the view. Blows add up, up to a limit, and die out quickly in real time.
## Only the picture shakes, never the aim.

const MOST: Vector3 = Vector3(0.013, 0.015, 0.018)
const RECOVERY: float = 1.9
## Each swing makes every hard edge of the picture flicker once: there are three a second, which is what a flash may do.
const FREQUENCY: float = 3.0
## Of a blow that the player takes: how far the view turns towards where it came from, in
## radians, and in how long it does and comes back.
const KICK: float = 0.03
const KICK_RISE: float = 0.06
const KICK_SECONDS: float = 0.34

var rig: CameraRig
## 0 with reduced flashes: whatever is bright would flicker as it moves.
var strength: float = 1.0
## It never dies out below this: a place that trembles all the time.
var least: float = 0.0

## From 0 to 1. The shake is its square, so small blows stay small.
var _trauma: float = 0.0
var _time: float = 0.0
var _kick: Vector3 = Vector3.ZERO
var _kick_time: float = KICK_SECONDS
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 1.0
	# Alone: the finer ones that come on top by default made it buzz, over ten times a second.
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE


func _process(delta: float) -> void:
	var real: float = RealTime.of(delta)
	_time += real * FREQUENCY
	_trauma = maxf(_trauma - RECOVERY * real * maxf(_trauma, 0.3), least)
	_kick_time = minf(_kick_time + real, KICK_SECONDS)
	rig.camera.rotation = offset()


func add(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


## A blow that came from that direction, in world space.
func kick(from: Vector3, power: float = 1.0) -> void:
	var seen: Vector3 = from.normalized() * rig.camera.get_parent_node_3d().global_basis
	# Up a bit, always; to its side, and leaning to it.
	_kick = Vector3(0.45, -seen.x, -0.6 * seen.x) * KICK * power
	_kick_time = 0.0


func stop() -> void:
	_trauma = 0.0
	_kick_time = KICK_SECONDS
	rig.camera.rotation = Vector3.ZERO


## The turn of this moment, in radians.
func offset() -> Vector3:
	var wave: Vector3 = Vector3(_noise.get_noise_2d(_time, 0.0), _noise.get_noise_2d(_time, 90.0),
			_noise.get_noise_2d(_time, 180.0))
	var kicked: float = smoothstep(0.0, KICK_RISE, _kick_time) * (1.0 - smoothstep(KICK_RISE, KICK_SECONDS, _kick_time))
	return (wave * MOST * _trauma * _trauma + _kick * kicked) * strength
