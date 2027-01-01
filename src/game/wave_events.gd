class_name WaveEvents
extends Node
## What makes a wave of the endless mode special, besides who comes in it, which the
## director of the waves says: low gravity, a partial blackout or a rain of scrap. Whatever
## it changes is undone when the wave ends, with the game, in another place and in a pause,
## which shows everything as it always is.

## How much the gravity of everything is left with.
const LOW_GRAVITY: float = 0.35
## And how fast the enemies fall, which move by themselves.
const LOW_FALL: float = 0.45
## The least and the most that the loose pieces jump up as it starts, in m/s.
const FLOAT_SPEED: Vector2 = Vector2(1.5, 3.0)
## How long the lamps take to go down and up, and how much the enemies shine meanwhile.
const BLACKOUT_SECONDS: float = 1.2
const ENEMY_LIGHTS: float = 2.6
## The halo that each enemy has then, to be found: how wide, for the size of a drone, and its
## color. Never red, which is of who attacks.
const BEACON_SIZE: float = 3.0
const BEACON_COLOR: Color = Color(0.3, 0.75, 1.0, 0.75)
const BEACON_NAME: StringName = &"beacon"
## Between two pieces of the rain, in MEDIUM, and until the first one.
const RAIN_SECONDS: float = 2.6
const RAIN_FIRST: float = 2.0
## How long the circle warns, in MEDIUM. It is left as two circles at once are.
const RAIN_WARNING: float = 1.5
const RAIN_RADIUS: float = 2.4
## What it takes from the player, before the level, and from whoever else is under it.
const RAIN_DAMAGE: float = 14.0
const RAIN_ENEMY_DAMAGE: float = 40.0
## How far from the player the ones that are meant for them fall, at most.
const RAIN_NEAR: float = 3.0
## How long one waits if it would fall next to another circle.
const RAIN_WAIT: float = 0.3
const RAIN_HEIGHT: float = 14.0
## Seen larger on its way than it is, to be seen coming.
const RAIN_SEEN: float = 2.0
const RAIN_KINDS: Array[Debris.Kind] = [Debris.Kind.CARGO, Debris.Kind.CAR]


## A piece on its way down. It is not one of the debris until it arrives.
class Falling:
	var view: MeshInstance3D
	var zone: StrikeZone
	var kind: Debris.Kind
	var variant: int
	var at: Vector3
	var seconds: float
	var time: float = 0.0
	var height: float
	var placement: Transform3D


static var _beacon_mesh: Mesh

var session: GameSession
## What is on now: one of WaveDirector.EVENTS, or nothing.
var current: StringName = &""

## Of the place, besides any wave: see settle().
var _own_gravity: float = 1.0
var _own_blackout: float = 0.0
var _gravity: float = 0.0
var _space: RID
## How much of the usual gravity there is now.
var _left: float = 1.0
var _rain_time: float = 0.0
var _rain_count: int = 0
var _falling: Array[Falling] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = randi()
	session.wave_started.connect(_on_wave_started)
	session.wave_cleared.connect(func(_wave: int) -> void: finish())
	session.restarted.connect(finish.bind(true))
	session.place_changed.connect(finish.bind(true))
	session.game_over.connect(func(_score: int, _best: int) -> void: finish(true))
	session.pause_changed.connect(_on_pause_changed)
	session.enemy_spawned.connect(_on_enemy_spawned)


func _exit_tree() -> void:
	settle(1.0, 1.0)


## How the place is on its own: which part it has of the usual gravity, and of its lamps.
func settle(gravity: float, light: float) -> void:
	_own_gravity = gravity
	_own_blackout = 1.0 - light
	finish(true)


func _physics_process(delta: float) -> void:
	_fade_lamps(delta)
	if session.is_over:
		return
	if current == &"rain":
		_rain(delta)
	_fall(delta)


## Ends what is on. is_at_once: also the lamps come back without fading.
func finish(is_at_once: bool = false) -> void:
	_set_gravity(false)
	current = &""
	for enemy: Enemy in session.enemies:
		_light_up(enemy, false)
	for one: Falling in _falling:
		one.zone.stop()
		one.view.queue_free()
	_falling.clear()
	if is_at_once:
		session.arena.blackout = _own_blackout


func _on_wave_started(_n: int) -> void:
	finish()
	current = session.director.event
	_rain_time = RAIN_FIRST
	_rain_count = 0
	if current == &"blackout":
		for enemy: Enemy in session.enemies:
			_light_up(enemy, true)
	if current == &"low_gravity":
		_set_gravity(true)
		for piece: Debris in Debris.active:
			if piece.state == Debris.State.LOOSE:
				piece.sleeping = false
				piece.linear_velocity += Vector3.UP * _rng.randf_range(FLOAT_SPEED.x, FLOAT_SPEED.y)


func _on_enemy_spawned(enemy: Enemy) -> void:
	if current == &"blackout":
		_light_up(enemy, true)


func _light_up(enemy: Enemy, is_on: bool) -> void:
	if not is_on and enemy.lights == 1.0:
		return
	enemy.lights = ENEMY_LIGHTS if is_on else 1.0
	var beacon: MeshInstance3D = enemy.get_node_or_null(NodePath(BEACON_NAME)) as MeshInstance3D
	if beacon == null and is_on:
		beacon = MeshInstance3D.new()
		beacon.name = BEACON_NAME
		beacon.mesh = beacon_mesh()
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if enemy is Walker:
			beacon.scale = Vector3.ONE * 1.4 * (enemy as Walker).size
		enemy.add_child(beacon)
	if beacon != null:
		beacon.visible = is_on


## A soft round light that faces the camera.
static func beacon_mesh() -> Mesh:
	if _beacon_mesh == null:
		var fade: Gradient = Gradient.new()
		# Gone well before the floor, which would cut it.
		fade.offsets = [0.0, 0.25, 0.55, 1.0]
		fade.colors = [Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0)]
		var texture: GradientTexture2D = GradientTexture2D.new()
		texture.gradient = fade
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 64
		texture.height = 64
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.albedo_texture = texture
		material.albedo_color = BEACON_COLOR
		material.disable_fog = true
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * BEACON_SIZE
		quad.material = material
		_beacon_mesh = quad
	return _beacon_mesh


func _on_pause_changed(paused: bool) -> void:
	if current.is_empty():
		return
	if current == &"low_gravity":
		_set_gravity(not paused)
	elif current == &"blackout":
		for enemy: Enemy in session.enemies:
			_light_up(enemy, not paused)
		# After it they go down again little by little.
		if paused:
			session.arena.blackout = _own_blackout


## Of everything that the physics moves, and of the enemies, which fall by themselves.
func _set_gravity(is_low: bool) -> void:
	var part: float = minf(_own_gravity, LOW_GRAVITY) if is_low else _own_gravity
	if part == _left:
		return
	if _left == 1.0:
		# Kept: when it is undone the player may have left the tree.
		_space = session.player.get_world_3d().space
		_gravity = PhysicsServer3D.area_get_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY)
	_left = part
	PhysicsServer3D.area_set_param(_space, PhysicsServer3D.AREA_PARAM_GRAVITY, _gravity * part)
	Enemy.fall = 1.0 if part == 1.0 else LOW_FALL if part == LOW_GRAVITY else remap(part, LOW_GRAVITY, 1.0, LOW_FALL, 1.0)


## Down and up little by little, never at once nor back and forth.
func _fade_lamps(delta: float) -> void:
	session.arena.blackout = move_toward(session.arena.blackout, 1.0 if current == &"blackout" else _own_blackout,
			delta / BLACKOUT_SECONDS)


func _rain(delta: float) -> void:
	_rain_time -= delta
	if _rain_time > 0.0 or session.enemies.is_empty():
		return
	# One for the player and the next one for one of the others.
	var at: Vector3 = session.player.global_position
	if _rain_count % 2 == 1:
		at = session.enemies[_rng.randi() % session.enemies.size()].global_position
	else:
		at += Vector3(_rng.randf_range(0.0, RAIN_NEAR), 0.0, 0.0).rotated(Vector3.UP, _rng.randf() * TAU)
	at = session.ground().nearest(Vector3(at.x, 0.0, at.z))
	if session.is_strike_near(at, RAIN_RADIUS):
		_rain_time = RAIN_WAIT
		return
	_rain_time = RAIN_SECONDS * session.difficulty.rest
	_rain_count += 1
	drop(at)


static func variant_of(kind: Debris.Kind) -> int:
	return Debris.VARIANTS.find_custom(func(entry: Dictionary) -> bool: return entry["kind"] == kind)


## A heavy piece comes down there, and a circle tells it before.
func drop(at: Vector3) -> void:
	var one: Falling = Falling.new()
	one.kind = RAIN_KINDS[_rng.randi() % RAIN_KINDS.size()]
	one.at = Vector3(at.x, session.arena.floor_height(at), at.z)
	one.seconds = session.difficulty.warned(RAIN_WARNING, Difficulty.LEAST_DODGE)
	one.height = Place.below_ceiling(session.arena, one.at, RAIN_HEIGHT).y - one.at.y
	var model: Debris = Debris.create(one.kind)
	one.variant = model.variant
	one.placement = model.placement()
	model.free()
	one.view = MeshInstance3D.new()
	one.view.mesh = Debris.variant_mesh(one.variant)
	one.view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(one.view)
	_pose(one)
	one.zone = session.aim_strike(one.at, RAIN_RADIUS, one.seconds, RAIN_DAMAGE)
	_falling.append(one)
	session.drop_aimed.emit(one.at, RAIN_RADIUS, one.seconds, RAIN_DAMAGE)


func _fall(delta: float) -> void:
	for one: Falling in _falling.duplicate() as Array[Falling]:
		one.time += delta
		if one.time < one.seconds - 0.001:
			_pose(one)
			continue
		_falling.erase(one)
		one.view.queue_free()
		for enemy: Enemy in session.enemies.duplicate() as Array[Enemy]:
			var gap: Vector3 = enemy.global_position - one.at
			if enemy in session.enemies and Vector2(gap.x, gap.z).length() <= RAIN_RADIUS:
				enemy.is_heavy_blow = true
				enemy.hit(RAIN_ENEMY_DAMAGE, one.at + Vector3.UP * (gap.y + 3.0))
				enemy.is_heavy_blow = false
		# As it was seen to fall.
		session.spawner.drop_at(one.kind, one.at, one.variant).look = 0.0


## Faster and faster.
func _pose(one: Falling) -> void:
	var part: float = minf(one.time / one.seconds, 1.0)
	var basis: Basis = Basis(Vector3(1, 0, 1).normalized(), (1.0 - part) * 2.0)
	basis = basis.scaled(Vector3.ONE * lerpf(RAIN_SEEN, 1.0, part * part * part))
	one.view.global_transform = Transform3D(basis,
			one.at + Vector3.UP * (one.height * (1.0 - part * part) + 0.5)) * one.placement
