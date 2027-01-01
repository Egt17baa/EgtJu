class_name Tide
extends Node
## The tide of the gravity yard: every so often, and after a warning, all of the place loses its weight for a moment, and
## then it all falls. The player goes up as high as what there is to stand on, the light enemies hang helpless and so does
## the scrap around. Whoever stands on the floor in the middle stays there. It is no GravityZone: nobody has to keep clear of it.
## As with them, nothing that it does lasts for longer than a tick.

## It is about to come.
signal told
signal risen
signal fallen

enum Phase { LOW, WARNING, HIGH }

const WARNING_SECONDS: float = 3.0
const HIGH_SECONDS: float = 4.4
## Between two of them, from the end of one to the next, without the generator; and until the first one.
const WAIT_SECONDS: float = 19.0
const FIRST_SECONDS: float = 9.0
## How soon it takes hold, and lets go.
const EASE_SECONDS: float = 0.5
const GRIP: float = 0.5
## How high it holds the enemies, over the floor, and the loose pieces.
const ENEMIES: Vector2 = Vector2(2.4, 4.8)
const PIECES: Vector2 = Vector2(1.2, 5.6)
## The most pieces that it takes up, the nearest ones to the player, and from how far.
const MOST_PIECES: int = 24
const PIECES_FROM: float = 15.0
## Of what is fed or crossed on foot.
const KEPT_CLEAR: float = 0.6

## With the generator of the place: seconds between two of them, and how much whoever was up is hurt as it falls. 0 without it.
static var powered: float = 0.0
static var blow: float = 0.0

var session: GameSession
var endless: EndlessDirector
var phase: Phase = Phase.LOW
var time: float = 0.0
## From 0 to 1, now.
var strength: float = 0.0

var _middle: Vector3 = Vector3.ZERO
var _anchor: float = 4.0
var _height: float = 5.0
var _wait: float = FIRST_SECONDS
## Instances, since they may be gone.
var _pieces: PackedInt64Array = []


## As in Level.tide().
func _init(about: Dictionary) -> void:
	name = "Tide"
	_middle = about["at"]
	_anchor = about["radius"]
	_height = about["height"]
	# As the zones: what it says is for this same tick.
	process_physics_priority = -10


func _exit_tree() -> void:
	if session != null and is_instance_valid(session.arena) and session.arena is Level:
		(session.arena as Level).swell(0.0, 0.0)


## From 0 to 1, how near it is.
func warning() -> float:
	return clampf(time / WARNING_SECONDS, 0.0, 1.0) if phase == Phase.WARNING else 0.0


## If it holds whoever is there.
func holds(at: Vector3) -> bool:
	return Vector2(at.x - _middle.x, at.z - _middle.z).length() < _anchor


func _physics_process(delta: float) -> void:
	if session.is_waiting or session.is_over:
		return
	if not session.is_crossing:
		time += delta
	match phase:
		Phase.LOW:
			strength = move_toward(strength, 0.0, delta / EASE_SECONDS)
			if time >= (minf(_wait, powered) if powered > 0.0 else _wait):
				_enter(Phase.WARNING)
				told.emit()
				session.sounded.emit(&"creak", -7.0, 0.8)
		Phase.WARNING:
			if time >= WARNING_SECONDS:
				_enter(Phase.HIGH)
				_choose_pieces()
				risen.emit()
				session.sounded.emit(&"let_go", -4.0, 0.7)
		Phase.HIGH:
			strength = move_toward(strength, 1.0, delta / EASE_SECONDS)
			_lift_player(delta)
			_lift_enemies()
			_lift_pieces()
			if time >= HIGH_SECONDS or session.is_crossing:
				_wait = WAIT_SECONDS
				_enter(Phase.LOW)
				_drop()
	(session.arena as Level).swell(warning(), strength)


func _enter(next: Phase) -> void:
	phase = next
	time = 0.0


## Neither from the floor that holds them, nor from what they went to on purpose.
func _lift_player(delta: float) -> void:
	var player: Player = session.player
	var at: Vector3 = player.global_position
	if player.is_carried or (at.y < 1.0 and (holds(at) or _is_busy(at))):
		return
	player.lift = GravityField.held_speed(player.velocity.y, at.y - _middle.y, _height, strength, time, delta)
	player.grip = GRIP


func _is_busy(at: Vector3) -> bool:
	if endless == null:
		return false
	for mark: GoalMark in [endless.door, endless.side_door] as Array[GoalMark]:
		if mark.visible and Vector2(at.x - mark.position.x, at.z - mark.position.z).length() < EndlessDirector.DOOR_RADIUS + KEPT_CLEAR:
			return true
	return not endless.station.place.is_empty() and endless.station.generator.covers(at)


func _lift_enemies() -> void:
	for enemy: Enemy in session.enemies:
		if enemy.is_light() and not holds(enemy.global_position):
			enemy.hold_up(GravityField.own_height(enemy.get_instance_id(), ENEMIES.x, ENEMIES.y))


## The nearest ones to the player.
func _choose_pieces() -> void:
	_pieces.clear()
	var from: Vector3 = session.player.global_position
	var near: Array[Debris] = Debris.active.filter(func(piece: Debris) -> bool:
		return piece.state == Debris.State.LOOSE and piece.global_position.distance_to(from) < PIECES_FROM and not holds(piece.global_position))
	near.sort_custom(func(a: Debris, b: Debris) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for piece: Debris in near.slice(0, MOST_PIECES):
		_pieces.append(piece.get_instance_id())


func _lift_pieces() -> void:
	var now: int = Engine.get_physics_frames()
	for id: int in _pieces:
		var piece: Debris = instance_from_id(id) as Debris
		# The vortex is stronger.
		if piece == null or piece.state != Debris.State.LOOSE or now - piece.pulled_tick < 3 or not piece.is_inside_tree():
			continue
		piece.sleeping = false
		var speed: Vector3 = piece.linear_velocity
		var up: float = GravityField.hang(speed.y, piece.global_position.y - _middle.y, GravityField.own_height(id, PIECES.x, PIECES.y))
		piece.apply_central_force((Vector3(-speed.x, up, -speed.z) - piece.get_gravity()) * piece.mass * strength)
		piece.apply_torque(Vector3(0.6, 1.0, 0.3) * piece.mass * 0.05)


## Everything has its weight again.
func _drop() -> void:
	_pieces.clear()
	fallen.emit()
	session.sounded.emit(&"weight", -5.0, 0.9)
	if blow <= 0.0:
		return
	for enemy: Enemy in session.enemies.duplicate() as Array[Enemy]:
		if enemy.is_held() and enemy.health > 0.0:
			enemy.is_plain_blow = true
			enemy.hit(blow, enemy.global_position + Vector3.UP * 3.0)
			enemy.is_plain_blow = false
