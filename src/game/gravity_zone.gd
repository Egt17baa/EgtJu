class_name GravityZone
extends Node3D
## A round piece of the place where things weigh otherwise: see GravityField.Kind. It acts on the player, on the enemies
## that are light enough, on the loose scrap and on the launched one.
## Nobody is changed by it for longer than a tick, so that there is nothing to undo: it can go away at any moment.
## What it is about to do is seen on its floor before, and heard: see `told`.

## It is about to go on, or off.
signal told(zone: GravityZone, will_be_on: bool)
signal turned(zone: GravityZone, is_on: bool)
## Somebody comes into a LIFT, or a launch goes through a HEAVY one.
signal felt(zone: GravityZone, at: Vector3)

## Loose pieces that hang in it at most, and from how much further than its edge it draws them, in m/s.
const STORE: int = 5
const DRAWN_FROM: float = 4.5
const DRAWN_SPEED: float = 1.9
## How often it looks for the pieces around it.
const LOOK_TICKS: int = 6
## Of what lies on the floor, in m/s, squared.
const STILL_SQUARED: float = 0.04
const LOWEST_PIECE: float = 1.3
## Where it leaves the player and the enemies: in a LIFT, this far from its top; in ZERO, so high.
const HEAD: float = 1.9
const ADRIFT: float = 1.1
const LIFT_GRIP: float = 0.32
const ZERO_GRIP: float = 0.11
const HEAVY_BURDEN: float = 0.8
const HEAVY_ENEMY: float = 0.5
const HEAVY_WEIGHT: float = 2.4
## It pulls a little to its middle whoever does not steer, in m/s for each metre: nobody falls out of it by chance.
const CENTRED: float = 0.9
static var active: Array[GravityZone] = []

var kind: GravityField.Kind = GravityField.Kind.LIFT
var radius: float = 2.2
## Up to where it works, over its floor.
var height: float = 6.0
var beat: GravityBeat = GravityBeat.new()
var session: GameSession
var time: float = 0.0
## From 0 to 1, now.
var strength: float = 0.0
var is_on: bool = false

var _beam: GravityView.Beam
var _is_told: bool = false
var _has_player: bool = false
## Instances, since they may be gone.
var _near: PackedInt64Array = []
var _next_look: int = 0


func _init(of_kind: GravityField.Kind = GravityField.Kind.LIFT, wide: float = 2.2, high: float = 6.0, when: GravityBeat = GravityBeat.new()) -> void:
	kind = of_kind
	radius = wide
	height = high
	beat = when
	name = "GravityZone"


func _enter_tree() -> void:
	active.append(self)
	_beam = GravityView.add(kind, position, radius, height)


func _exit_tree() -> void:
	active.erase(self)
	GravityView.remove(_beam)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Before the player and the enemies: what it says is for this same tick.
	process_physics_priority = -10
	strength = beat.strength(time)
	is_on = beat.is_on(time)
	_show()


func _physics_process(delta: float) -> void:
	time += delta
	strength = beat.strength(time)
	var warning: float = beat.warning(time)
	if (warning > 0.0) != _is_told:
		_is_told = warning > 0.0
		if _is_told:
			told.emit(self, not is_on)
	if beat.is_on(time) != is_on:
		is_on = not is_on
		turned.emit(self, is_on)
	_show()
	if strength <= 0.0 or session == null:
		_has_player = false
		return
	_move_player()
	_move_enemies(delta)
	_move_pieces()


## If a point is in it, whether it works now or not.
func covers(at: Vector3, room: float = 0.0) -> bool:
	return flat_distance(at) <= radius + room and at.y >= global_position.y - 0.5 and at.y <= global_position.y + height + 0.5


func flat_distance(at: Vector3) -> float:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length()


## The height at which it holds the player, over its floor.
func hold() -> float:
	return ADRIFT if kind == GravityField.Kind.ZERO else maxf(height - HEAD, 1.0)


func _move_player() -> void:
	var player: Player = session.player
	var is_in: bool = covers(player.global_position) and not player.is_carried
	if is_in and not _has_player:
		felt.emit(self, player.global_position)
	_has_player = is_in
	if not is_in:
		return
	match kind:
		GravityField.Kind.HEAVY:
			player.weight = lerpf(1.0, HEAVY_WEIGHT, strength)
			player.burden = lerpf(1.0, HEAVY_BURDEN, strength)
		_:
			if strength < 0.6:
				# It lets go of them as it loses its strength.
				player.weight = 1.0 - strength
				return
			var over: float = player.global_position.y - global_position.y
			player.lift = GravityField.held_speed(player.velocity.y, over, hold(), strength, time, get_physics_process_delta_time())
			player.grip = LIFT_GRIP if kind == GravityField.Kind.LIFT else ZERO_GRIP


func _move_enemies(_delta: float) -> void:
	for enemy: Enemy in session.enemies:
		if not covers(enemy.global_position):
			continue
		if kind == GravityField.Kind.HEAVY:
			enemy.burden = minf(enemy.burden, lerpf(1.0, HEAVY_ENEMY, strength))
		elif is_on:
			enemy.hold_up(GravityField.own_height(enemy.get_instance_id(), 2.0, maxf(height - 2.0, 2.4)) if kind == GravityField.Kind.LIFT else 2.0)


func _move_pieces() -> void:
	var now: int = Engine.get_physics_frames()
	if kind == GravityField.Kind.HEAVY:
		_press_pieces(now)
		return
	if now >= _next_look:
		_next_look = now + LOOK_TICKS
		_near.clear()
		for piece: Debris in Debris.active:
			if flat_distance(piece.global_position) <= radius + DRAWN_FROM + 0.5:
				_near.append(piece.get_instance_id())
	var held: int = 0
	for id: int in _near:
		var piece: Debris = instance_from_id(id) as Debris
		# The vortex is stronger.
		if piece == null or piece.state != Debris.State.LOOSE or now - piece.pulled_tick < 3 or not piece.is_inside_tree():
			continue
		var at: Vector3 = piece.global_position
		var away: float = flat_distance(at)
		if away > radius + DRAWN_FROM or at.y > global_position.y + height + 0.5 or at.y < global_position.y - 0.5:
			continue
		if held >= STORE and kind == GravityField.Kind.LIFT:
			continue
		if away <= radius:
			held += 1
			_hang(piece, at)
		elif kind == GravityField.Kind.LIFT and at.y < global_position.y + 1.5:
			held += 1
			_draw_in(piece, at)


## What falls, falls harder, and what is launched strikes more. What lies still goes on asleep.
func _press_pieces(now: int) -> void:
	for piece: Debris in Debris.active:
		if piece.sleeping or not covers(piece.global_position):
			continue
		if piece.state == Debris.State.LAUNCHED:
			if not piece.is_pressed:
				_press(piece)
		elif piece.state == Debris.State.LOOSE and now - piece.pulled_tick >= 3 and piece.linear_velocity.length_squared() > STILL_SQUARED:
			piece.apply_central_force(piece.get_gravity() * piece.mass * (GravityField.HEAVY_FALL - 1.0) * strength)


## Up to a height of its own, turning slowly around the middle.
func _hang(piece: Debris, at: Vector3) -> void:
	piece.sleeping = false
	var its: float = GravityField.own_height(piece.get_instance_id(), LOWEST_PIECE, maxf(height - 1.2, LOWEST_PIECE + 0.4)) \
			if kind == GravityField.Kind.LIFT else GravityField.own_height(piece.get_instance_id(), 0.9, minf(height - 0.8, 3.2))
	var speed: Vector3 = piece.linear_velocity
	var up: float = GravityField.hang(speed.y, at.y - global_position.y, its)
	var out: Vector3 = Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	var ring: float = GravityField.own_height(piece.get_instance_id() / 3, 0.35, 0.8) * radius
	var round_way: Vector3 = out.normalized().cross(Vector3.UP) * (0.7 if kind == GravityField.Kind.LIFT else 0.25)
	var wanted: Vector3 = round_way + out.normalized() * (ring - out.length()) * 0.8
	var flat: Vector3 = (wanted - Vector3(speed.x, 0.0, speed.z)) * 1.6
	piece.apply_central_force((flat + Vector3.UP * up - piece.get_gravity()) * piece.mass * strength)
	piece.apply_torque(Vector3(1.0, 0.6, 0.3) * piece.mass * 0.05)


## Along the floor, little by little.
func _draw_in(piece: Debris, at: Vector3) -> void:
	piece.sleeping = false
	var way: Vector3 = Vector3(global_position.x - at.x, 0.0, global_position.z - at.z).normalized()
	var speed: Vector3 = piece.linear_velocity
	var flat: Vector3 = (way * DRAWN_SPEED - Vector3(speed.x, 0.0, speed.z)) * 4.0
	# Enough to scrape the floor without staying on it.
	piece.apply_central_force((flat - piece.get_gravity() * 0.8) * piece.mass * strength)


func _press(piece: Debris) -> void:
	var more: float = GravityField.blow(piece.linear_velocity.normalized())
	if more > 1.0:
		piece.is_pressed = true
		piece.damage *= more
		felt.emit(self, piece.global_position)


func _show() -> void:
	_beam.at = global_position
	_beam.strength = strength
	_beam.warning = beat.warning(time)
	_beam.is_on = is_on
