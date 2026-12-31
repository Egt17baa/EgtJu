class_name RobotSounds
extends Node
## The robot that the player is: its steps, which tell the floor; the weight of what turns around it, and the
## small motors of its hip when it turns and when it stops. They are heard for hours, so all of it stays far
## below what happens around.

## Metres of each step, walking and at full speed.
const STRIDE: Vector2 = Vector2(1.1, 2.3)
const SLOWEST: float = 0.8
## In dB, walking and at full speed.
const STEP_DB: Vector2 = Vector2(-21.0, -14.0)
const WEIGHT_DB: Vector2 = Vector2(-19.0, -13.5)
## What a full load adds to the weight.
const LOAD_DB: float = 2.5
## What is stepped on, by the class of the place: its sound, how high and how much louder.
const FLOORS: Dictionary[StringName, Array] = {
	&"Dock": [&"step_tile", 1.0, 0.0],
	# Loose plates over the hold.
	&"CargoDeck": [&"step_grate", 1.0, 0.0],
	&"Reactor": [&"step_plate", 1.0, 0.0],
	# As thick as what has to land on them.
	&"Hangar": [&"step_plate", 0.78, 0.0],
	&"Yard": [&"step_stone", 1.1, -1.5],
	&"Plaza": [&"step_stone", 1.0, -1.5],
	&"Beach": [&"step_dust", 1.0, -2.5], &"Outside": [&"step_dust", 1.0, -2.5],
}
## Of its hip, in dB: a slow turn and the fastest one. It takes this much, in radians per second and in radians.
const TURN_DB: Vector2 = Vector2(-26.0, -20.0)
const TURN_RATE: Vector2 = Vector2(1.6, 7.0)
const TURN_LEAST: float = 0.5
## Faster than any robot: it was put somewhere else.
const TURN_MOST: float = 14.0
const STOP_DB: float = -20.0
## From this part of its speed, if it kept it for this long.
const STOP_PACE: float = 0.55
const STOP_SECONDS: float = 0.5
## Between two of its motors.
const REST: float = 0.6

var audio: AudioDirector
var player: Player
var vortex: Vortex

var _walked: float = 0.0
var _ran: float = 0.0
var _yaw: float = 0.0
var _turned: float = 0.0
var _is_turning: bool = false
var _rest: float = 0.0


func _process(delta: float) -> void:
	_rest = maxf(_rest - RealTime.of(delta), 0.0)
	var load_ratio: float = vortex.model.load_ratio()
	if delta > 0.0:
		_turn(delta, load_ratio)
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if speed < SLOWEST or not player.is_on_floor() or audio.session.is_over:
		if _ran > STOP_SECONDS and player.is_on_floor() and not audio.session.is_over:
			_whir(&"servo_stop", STOP_DB, load_ratio)
		_ran = 0.0
		# The first one comes soon.
		_walked = STRIDE.x * 0.6
		return
	var pace: float = minf(speed / Player.BASE_SPEED, 1.0)
	# It lasts for as long as it takes to brake, so that whoever slows down first makes no noise.
	_ran = minf(_ran + delta, 2.0 * STOP_SECONDS) if pace >= STOP_PACE else maxf(_ran - 2.0 * delta, 0.0)
	_walked += speed * delta
	# The faster, the longer the steps, and the harder.
	if _walked >= lerpf(STRIDE.x, STRIDE.y, pace):
		_walked = 0.0
		_step(pace, load_ratio)


## How heavy each step is, in dB.
static func weight_db(pace: float, load_ratio: float) -> float:
	return lerpf(WEIGHT_DB.x, WEIGHT_DB.y, pace) + LOAD_DB * minf(load_ratio, 1.0)


func _step(pace: float, load_ratio: float) -> void:
	var ground: Array = FLOORS.get(EnemySounds.kind_of(audio.session.arena), FLOORS[&"Dock"])
	var weight: float = minf(load_ratio, 1.0)
	audio.play(ground[0], player.global_position, lerpf(STEP_DB.x, STEP_DB.y, pace) + (ground[2] as float),
			(ground[1] as float) * lerpf(0.92, 1.08, pace) * (1.0 - 0.1 * weight))
	# What turns around it, on its shoulders.
	audio.play(&"land", player.global_position, weight_db(pace, load_ratio), 1.2 - 0.4 * weight)


## Once for each turn, however long it is.
func _turn(delta: float, load_ratio: float) -> void:
	var yaw: float = player.body_yaw()
	var moved: float = absf(angle_difference(_yaw, yaw))
	var rate: float = moved / delta
	_yaw = yaw
	if rate < TURN_RATE.x or rate > TURN_MOST:
		_turned = 0.0
		_is_turning = false
		return
	_turned += moved
	if _is_turning or _turned < TURN_LEAST or audio.session.is_over:
		return
	_is_turning = true
	_whir(&"servo_turn", lerpf(TURN_DB.x, TURN_DB.y, inverse_lerp(TURN_RATE.x, TURN_RATE.y, minf(rate, TURN_RATE.y))), load_ratio)


## The more it carries, the lower.
func _whir(kind: StringName, volume_db: float, load_ratio: float) -> void:
	if _rest > 0.0:
		return
	_rest = REST
	audio.play(kind, player.global_position + Vector3.UP, volume_db, 1.05 - 0.25 * minf(load_ratio, 1.0))
