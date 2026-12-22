class_name CameraShake
extends Node
## Shakes the view. Blows add up, up to a limit, and die out quickly in real time.
## Only the picture shakes, never the aim.

const MOST: Vector3 = Vector3(0.022, 0.026, 0.035)
const RECOVERY: float = 1.9
const FREQUENCY: float = 17.0

var rig: CameraRig
## 0 with reduced flashes: whatever is bright would flicker as it moves.
var strength: float = 1.0
## It never dies out below this: a place that trembles all the time.
var least: float = 0.0

## From 0 to 1. The shake is its square, so small blows stay small.
var _trauma: float = 0.0
var _time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 1.0


func _process(delta: float) -> void:
	var real: float = delta / Engine.time_scale
	_time += real * FREQUENCY
	_trauma = maxf(_trauma - RECOVERY * real * maxf(_trauma, 0.3), least)
	rig.camera.rotation = offset()


func add(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func stop() -> void:
	_trauma = 0.0
	rig.camera.rotation = Vector3.ZERO


## The turn of this moment, in radians.
func offset() -> Vector3:
	var wave: Vector3 = Vector3(_noise.get_noise_2d(_time, 0.0), _noise.get_noise_2d(_time, 90.0),
			_noise.get_noise_2d(_time, 180.0))
	return wave * MOST * _trauma * _trauma * strength
