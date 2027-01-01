class_name Assist
extends RefCounted
## What the game does for someone who plays with one hand: it turns the camera, absorbs
## and, if they want, launches. It only fills in the PlayerIntent of an input source, so the
## rules are the same for everyone. Launching by itself works with both hands too.

## Of the capacity, the load at which it stops absorbing, and the one at which it goes on.
## Well below the overload: a full vortex is slow, and has no room for what is on its way.
const FULL: float = 0.7
const NOT_FULL: float = 0.55
## A piece this much further than the vortex captures may come in on this tick.
const CAPTURE_MARGIN: float = 0.6
## It goes on, or waits, at least this long: the glove must not flicker.
const ABSORB_LEAST: float = 0.35
## After launching, it lets go this long before it absorbs again.
const ABSORB_REST: float = 0.35

## How fast the camera turns, in radians per second: half a turn takes under two seconds.
const MOST_TURN: float = 1.9
## With nobody around there is no hurry.
const MOST_WALK_TURN: float = 1.3
const TURN_ACCELERATION: float = 8.0
## Part of the error corrected in a second, and the error that it does not mind.
const TURN_GAIN: float = 4.5
const TURN_SLACK: float = deg_to_rad(1.2)
## Standing still, the view does not set off for less than this.
const START_SLACK: float = deg_to_rad(3.0)
## In the comfort mode: the same, slower and softer, and it sets off sooner.
const CALM_TURN: float = 1.4
const CALM_WALK_TURN: float = 0.8
const CALM_ACCELERATION: float = 4.5
const CALM_GAIN: float = 3.0
const CALM_TURN_AHEAD: float = 3.2
## How soon it learns how fast a target goes around the player.
const LEAD_RATE: float = 6.0
## Of the player to the target, over the floor. Closer than this, the camera is beside it and
## no way of turning shows it, so it stays as it is. Coming out, it starts from rest.
const CLOSE: float = 2.0
## Nobody wants the view to follow a single step.
const WALK_SECONDS: float = 0.3

## What makes an enemy matter: being about to shoot, close, in sight, and not behind.
const CHARGING_WORTH: float = 2.5
const NEAR_WORTH: float = 2.0
const NEAR_DISTANCE: float = 30.0
const HIDDEN_WORTH: float = -2.5
const FRIENDLY_WORTH: float = -8.0
const BEHIND_WORTH: float = -1.0
## Under the dome of an escort, as seen from here, a launch is lost.
const COVERED_WORTH: float = -2.0
## The view changes to another enemy only for this much more, after this long, and does not
## go back to the one that it left until later: so it never swings between two of them.
const SWITCH_WORTH: float = 1.5
const SWITCH_SECONDS: float = 1.2
const LEFT_SECONDS: float = 5.0
## Whoever came from out of sight will be able to attack in less than this: it is time to turn.
const TURN_AHEAD: float = 2.4
## Whoever charges this close to the crosshair is already seen.
const SEEN_ANGLE: float = deg_to_rad(40.0)

## The view is still swinging towards a target beyond this error.
const SWING_ANGLE: float = deg_to_rad(30.0)
## How fast the way of walking goes back to being that of the camera.
const DRIFT_DECAY: float = 1.2
## The thumb trembles: a smaller change of direction than this is not one.
const THUMB_SLACK: float = deg_to_rad(12.0)

## Launching by itself, as a person would: they need to see the target, and to press.
const REACTION_SECONDS: float = 0.3
const LAUNCH_SECONDS: float = 0.22
## Of the capacity. It does not start with less, unless there is no more to be had for this
## long, and it never throws the last piece, which stops a shot.
const LAUNCH_LOAD: float = 0.3
const LAUNCH_PATIENCE: float = 2.0

var player: Player
var vortex: Vortex
var session: GameSession
## Optional: of the endless mode.
var station: Station
var is_one_handed: bool = false
var auto_launch: bool = false
var is_calm: bool = false
## The training has not got to the glove yet.
var keeps_glove_closed: bool = false

var _time: float = 0.0
var _target: Enemy
var _target_time: float = 0.0
## The last one that it left, by its id, and until when it does not go back to it.
var _left: int = 0
var _left_until: float = 0.0
## Radians per second, to the left and up.
var _rate: Vector2 = Vector2.ZERO
## How fast the target goes around the player.
var _lead: Vector2 = Vector2.ZERO
var _last_wanted: Vector2 = Vector2.ZERO
var _is_followed: bool = false
var _is_swinging: bool = false
var _is_turning: bool = false

## From the camera to what "ahead" means for the thumb. See _steer().
var _drift: float = 0.0
var _is_walking: bool = false
var _thumb: float = 0.0
var _walk_time: float = 0.0

var _absorb_time: float = 0.0
var _is_absorbing: bool = false
var _is_resting_full: bool = false
var _rest: float = 0.0

var _sight_time: float = 0.0
var _launch_wait: float = 0.0
var _is_launching: bool = false
var _last_load: float = 0.0
var _load_time: float = 0.0


## Fills in what the player does not do. Call it once per tick, with what they do.
func help(intent: PlayerIntent, delta: float) -> void:
	_time += delta
	if is_one_handed:
		_choose_target(delta)
		_steer(intent, delta)
		_plan_turn(intent, delta)
	if auto_launch and _is_time_to_launch(delta):
		intent.launch = true
	if is_one_handed:
		intent.absorb = _is_time_to_absorb(intent.launch, delta)


## The turn for this frame, as in PlayerIntent.look.
func turn(delta: float) -> Vector2:
	return Vector2(-_rate.x, _rate.y) * delta


## What was going on is over: a pause, or another place.
func reset() -> void:
	_target = null
	_left = 0
	_rate = Vector2.ZERO
	_is_followed = false
	_is_swinging = false
	_is_turning = false
	_drift = 0.0
	_is_walking = false
	_walk_time = 0.0
	_absorb_time = 0.0
	_is_absorbing = false
	_is_resting_full = false
	_rest = 0.0
	_sight_time = 0.0
	_launch_wait = 0.0
	_is_launching = false


## Yaw and pitch, as those of the player, to look from a point at another.
static func angles_to(from: Vector3, to: Vector3) -> Vector2:
	var way: Vector3 = to - from
	return Vector2(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## The guardian is not worth a launch while nothing of it can be hurt.
static func is_guarded(in_session: GameSession) -> bool:
	return in_session != null and in_session.guardian in in_session.enemies \
			and not in_session.guardian.is_exposed()


## What hangs over it, if anything does, is worth more than the enemy itself.
func _aim_node(enemy: Enemy) -> Node3D:
	var hanging: HangingLoad = session.hanging_over(enemy) if vortex.model.load_mass() > 0.0 else null
	return hanging.aim_node() if hanging != null else enemy.aim_node()


func is_in_a_fight() -> bool:
	return is_one_handed and _target != null and _target.is_hostile


## The only place that says whether an enemy may be launched at without being told to. The
## camera cares about the ones that are not hostile only when there is nobody else.
func is_valid_target(enemy: Enemy) -> bool:
	return enemy != null and enemy.is_hostile and not (enemy is Guardian and is_guarded(session))


static func is_full(model: VortexModel) -> bool:
	return model.load_mass() >= model.capacity * FULL


# ---- The camera

## The one that matters the most, without changing its mind too often.
func _choose_target(delta: float) -> void:
	_target_time += delta
	if not is_instance_valid(_target) or _target not in session.enemies:
		_target = null
	var best: Enemy = null
	var most: float = -INF
	for enemy: Enemy in session.enemies:
		var worth: float = _worth(enemy)
		if worth > most:
			most = worth
			best = enemy
	if best == null or best == _target:
		return
	if _target != null:
		if _target_time < SWITCH_SECONDS or most < _worth(_target) + SWITCH_WORTH:
			return
		_left = _target.get_instance_id()
		_left_until = _time + LEFT_SECONDS
	_target = best
	_target_time = 0.0
	_is_followed = false


func _worth(enemy: Enemy) -> float:
	var from: Vector3 = CameraRig.aim_origin(player)
	var at: Vector3 = enemy.aim_node().global_position
	var angle: float = player.aim_direction().angle_to(at - from)
	var worth: float = NEAR_WORTH * maxf(1.0 - from.distance_to(at) / NEAR_DISTANCE, 0.0) + BEHIND_WORTH * angle / PI
	if not enemy.sees_player:
		worth += HIDDEN_WORTH
	if Escort.cover_of(session.enemies, enemy, from) != null:
		worth += COVERED_WORTH
	if not enemy.is_hostile:
		worth += FRIENDLY_WORTH
	elif enemy.grace > 0.0 and enemy.grace < (CALM_TURN_AHEAD if is_calm else TURN_AHEAD) and angle > SEEN_ANGLE:
		worth += CHARGING_WORTH
	elif enemy.is_charging() and (_target == null or enemy == _target or angle > SEEN_ANGLE):
		worth += CHARGING_WORTH
	if enemy.get_instance_id() == _left and _time < _left_until:
		worth -= CHARGING_WORTH + NEAR_WORTH
	return worth


## Decides how fast to turn until the next tick: to the target or, without one, to the point
## of interest or to where they walk.
func _plan_turn(intent: PlayerIntent, delta: float) -> void:
	# What this tick will do with the turn so far.
	var now: Vector2 = Vector2(player.look_yaw - intent.look.x, player.look_pitch + intent.look.y)
	var wanted: Vector2 = now
	var most: float = (CALM_TURN if is_calm else MOST_TURN) if _target != null else (CALM_WALK_TURN if is_calm else MOST_WALK_TURN)
	var is_close: bool = false
	if _target != null or session.point_of_interest.is_finite():
		var at: Vector3 = _aim_node(_target).global_position if _target != null else session.point_of_interest
		wanted = angles_to(CameraRig.aim_origin(player), at)
		wanted.y = clampf(wanted.y, Player.MIN_PITCH, Player.MAX_PITCH)
		var distance: float = Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
		is_close = distance < CLOSE
		if is_close:
			wanted.x = now.x
	elif _walk_time >= WALK_SECONDS:
		wanted = Vector2(now.x + intent.move.angle() - PI / 2.0, Player.START_PITCH)
	var error: Vector2 = Vector2(angle_difference(now.x, wanted.x), wanted.y - now.y)
	_is_swinging = absf(error.x) > SWING_ANGLE
	if _target == null or not _is_followed:
		_lead = Vector2.ZERO
	else:
		var speed: Vector2 = Vector2(angle_difference(_last_wanted.x, wanted.x), wanted.y - _last_wanted.y) / delta
		_lead = _lead.lerp(speed.limit_length(most), 1.0 - exp(-LEAD_RATE * delta))
	_is_followed = _target != null and not is_close
	_last_wanted = wanted
	_is_turning = error.length() > (TURN_SLACK if _is_turning else START_SLACK)
	var goal: Vector2 = Vector2.ZERO
	for axis: int in 2:
		goal[axis] = signf(error[axis]) * maxf(absf(error[axis]) - TURN_SLACK, 0.0) * (CALM_GAIN if is_calm else TURN_GAIN) + _lead[axis]
	if not _is_turning:
		goal = Vector2.ZERO
	_rate = _rate.move_toward(goal.limit_length(most), (CALM_ACCELERATION if is_calm else TURN_ACCELERATION) * delta)


## Walking is relative to the camera, but here the camera turns by itself: if nothing else
## was done, whoever holds the thumb still, to one side, would walk in circles. So what the
## camera turns while the thumb is still does not turn the way they walk: that difference
## is the drift. Moving the thumb towards where they are really going uses it up first, so
## the way of walking never jumps; and lifting it, or fighting, brings back the camera's.
func _steer(intent: PlayerIntent, delta: float) -> void:
	if intent.move == Vector2.ZERO:
		_drift = 0.0
		_is_walking = false
		_walk_time = 0.0
		return
	var thumb: float = intent.move.angle()
	if not _is_walking:
		_is_walking = true
		_thumb = thumb
	var moved: float = angle_difference(_thumb, thumb)
	moved = signf(moved) * maxf(absf(moved) - THUMB_SLACK, 0.0)
	_thumb = wrapf(_thumb + moved, -PI, PI)
	_walk_time += delta
	if (_target == null and not session.point_of_interest.is_finite()) or _is_swinging:
		_drift = wrapf(_drift + intent.look.x, -PI, PI)
	else:
		_drift = move_toward(_drift, 0.0, DRIFT_DECAY * delta)
	if moved * _drift > 0.0:
		_drift = move_toward(_drift, 0.0, absf(moved))
	intent.move = intent.move.rotated(_drift)


# ---- The glove

func _is_time_to_absorb(is_launching: bool, delta: float) -> bool:
	_absorb_time += delta
	_rest = ABSORB_REST if is_launching and vortex.model.load_mass() > 0.0 else maxf(_rest - delta, 0.0)
	var is_free: bool = not keeps_glove_closed and _rest <= 0.0 and vortex.can_absorb()
	var near: bool = false
	var coming: float = 0.0
	if is_free:
		for piece: Debris in Debris.active:
			if piece.state != Debris.State.LOOSE:
				continue
			var distance: float = piece.global_position.distance_to(player.vortex_center())
			near = near or distance <= vortex.pull_radius
			if distance <= Vortex.CAPTURE_RADIUS + CAPTURE_MARGIN:
				coming += piece.mass_value
	var model: VortexModel = vortex.model
	var ratio: float = model.load_ratio()
	_is_resting_full = ratio >= (NOT_FULL if _is_resting_full else FULL)
	# Never beyond what it can hold, whatever comes in at once.
	var has_room: bool = not _is_resting_full and model.load_mass() + coming <= model.capacity
	if not (is_free and has_room):
		_is_absorbing = false
		_absorb_time = 0.0
	elif near != _is_absorbing and _absorb_time >= ABSORB_LEAST:
		_is_absorbing = near
		_absorb_time = 0.0
	return _is_absorbing


## The one that a launch would go to now, with nothing in between.
func _aimed_enemy() -> Enemy:
	var target: Node3D = vortex.clear_target()
	for enemy: Enemy in session.enemies:
		if target != null and (enemy.aim_node() == target or _aim_node(enemy) == target):
			return enemy
	return null


## A dome would stop whatever it holds: throwing by itself would never end. So would the
## arms of the miniboss, which it soon lets down.
func _is_useless(aimed: Enemy) -> bool:
	if aimed is Miniboss and (aimed as Miniboss).is_guarding():
		return true
	return not vortex.holds_heavy() and Escort.cover_of(session.enemies, aimed, player.vortex_center()) != null


## With a target in the crosshair, as a person would.
func _is_time_to_launch(delta: float) -> bool:
	_launch_wait -= delta
	var held: float = vortex.model.load_mass()
	_load_time = _load_time + delta if held == _last_load else 0.0
	_last_load = held
	var aimed: Enemy = _aimed_enemy() if held > 0.0 else null
	var has_target: bool = is_valid_target(aimed) and not _is_useless(aimed)
	_sight_time = _sight_time + delta if has_target else 0.0
	var pieces: int = vortex.model.item_ids().size()
	if pieces <= 1:
		_is_launching = false
	elif held >= vortex.model.capacity * LAUNCH_LOAD or _load_time >= LAUNCH_PATIENCE:
		_is_launching = true
	if not _is_launching or pieces <= vortex.model.launch_count or _sight_time < REACTION_SECONDS or _launch_wait > 0.0:
		return false
	if station != null and station.is_feeding():
		# They went there to give it to the generator.
		return false
	_launch_wait = LAUNCH_SECONDS
	return true
