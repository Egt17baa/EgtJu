class_name Haptics
extends Node
## What the hand feels, if the player has asked for it. It only listens. One short pulse at a
## time, and a rest after it: a fight must not be one long buzz. Only a stronger one can cut
## in. The game never needs it: whatever it tells is also seen and heard.

## By how much they matter, from the least to the most.
enum Pulse { FEED, IMPACT, KILL, STRIKE, SHIELD, START, OVERLOAD, HURT }

## Milliseconds and amplitude of each one.
const PULSES: Dictionary[Pulse, Vector2] = {
	Pulse.FEED: Vector2(20, 0.2),
	Pulse.IMPACT: Vector2(22, 0.35),
	Pulse.KILL: Vector2(40, 0.65),
	Pulse.STRIKE: Vector2(45, 0.6),
	Pulse.SHIELD: Vector2(35, 0.6),
	Pulse.START: Vector2(75, 0.8),
	Pulse.OVERLOAD: Vector2(90, 0.85),
	Pulse.HURT: Vector2(80, 1.0),
}
## Between the end of one and the next, in seconds of real time.
const REST: float = 0.18
## Further than this, what bursts on the floor is not felt.
const STRIKE_REACH: float = 13.0
## A machine that breaks next to the player is felt whole, and this far, only half.
const KILL_REACH: float = 24.0
## The weakest that a motor plays.
const LEAST: float = 0.15

var session: GameSession
var player: Player
var vortex: Vortex
## Takes milliseconds and an amplitude from 0 to 1.
var device: Callable = Input.vibrate_handheld
## If there is something in the hand to shake.
var is_handheld: bool = OS.has_feature("mobile")

var _is_away: bool = false
## Of the one that sounds, or that has just ended.
var _last: Pulse = Pulse.IMPACT
var _left: float = 0.0


func _ready() -> void:
	session.player_hurt.connect(_on_player_hurt)
	session.struck.connect(_on_struck)
	session.thudded.connect(_on_thudded)
	session.enemy_killed.connect(_on_enemy_killed)
	session.restarted.connect(func() -> void: _left = 0.0)
	vortex.shielded.connect(func(_at: Vector3) -> void: play(Pulse.SHIELD))
	vortex.overloaded.connect(func(_at: Vector3) -> void: play(Pulse.OVERLOAD))
	vortex.launched.connect(_on_launched)


## A tick for each piece that the generator takes, and one more when it starts.
func listen_to(station: Station) -> void:
	station.fed_piece.connect(func(_at: Vector3, _charge: float) -> void: play(Pulse.FEED))
	station.grid.started.connect(func(_place: StringName) -> void: play(Pulse.START))


func _process(delta: float) -> void:
	_left = maxf(_left - RealTime.of(delta), 0.0)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_is_away = true
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_is_away = false


func play(pulse: Pulse, strength: float = 1.0) -> void:
	if not _is_wanted() or (_left > 0.0 and pulse <= _last):
		return
	var about: Vector2 = PULSES[pulse]
	_last = pulse
	_left = about.x / 1000.0 + REST
	device.call(int(about.x), clampf(about.y * strength, LEAST, 1.0))


## Never in a menu, in a pause nor with the app behind another one.
func _is_wanted() -> bool:
	return is_handheld and Settings.data.vibration and not _is_away \
			and not session.is_waiting and not get_tree().paused


func _on_player_hurt(_amount: float) -> void:
	# The burst has its own.
	if session.hurt_cause != GameSession.HurtCause.OVERLOAD:
		play(Pulse.HURT)


func _on_struck(at: Vector3, radius: float) -> void:
	var nearness: float = 1.0 - maxf(at.distance_to(player.global_position) - radius, 0.0) / STRIKE_REACH
	if nearness > 0.0:
		play(Pulse.STRIKE, nearness * (1.4 if radius > 4.0 else 1.0))


## Something heavy that lands, or the player.
func _on_thudded(at: Vector3, power: float) -> void:
	var nearness: float = 1.0 - at.distance_to(player.global_position) / KILL_REACH
	if nearness > 0.0:
		play(Pulse.STRIKE, nearness * lerpf(0.5, 1.5, power))


func _on_enemy_killed(at: Vector3, _gained: int, last_of_wave: bool) -> void:
	var nearness: float = clampf(1.0 - 0.5 * at.distance_to(player.global_position) / KILL_REACH, 0.3, 1.0)
	play(Pulse.KILL, nearness * (1.3 if last_of_wave else 1.0))


func _on_launched(piece: Debris) -> void:
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


## Only the ones that find somebody.
func _on_impacted(_piece: Debris, target: Node3D, _at: Vector3) -> void:
	if Enemy.of(target) != null:
		play(Pulse.IMPACT)
