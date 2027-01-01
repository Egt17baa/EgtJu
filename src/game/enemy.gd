@abstract
class_name Enemy
extends CharacterBody3D
## What all the enemies share: health, the red glow before each attack, how they show a
## hit, and that none of them can stay lost. Its position is the point to aim at, in
## the middle of its body, and it looks to its -Z. The session gives it its first values.

signal died(enemy: Enemy, position: Vector3)
## It took a hit that did not destroy it.
signal damaged(enemy: Enemy, position: Vector3)
## The hit met armor, which took nearly all of it. In place of the one before.
signal deflected(enemy: Enemy, position: Vector3)

## As GameSession.spawn_enemy() was asked for it.
var kind: StringName = &"drone"
## The hit was where it hurts the most. It comes before the other two.
signal weak_hit(enemy: Enemy, position: Vector3)
## It turns red: an attack will follow in so many seconds, unless it is hit hard or dies
## first.
signal charging_started(enemy: Enemy, seconds: float)
signal fired(origin: Vector3, direction: Vector3)
## The floor will burst there, in so many seconds.
signal strike_aimed(position: Vector3, radius: float, seconds: float, damage: float)
## Something heavy hit the floor, from 0 to 1.
signal stepped(position: Vector3, weight: float)

## The player cannot walk through what is on this layer; everything else can.
const LAYER_BULK: int = 32
## Out of sight of the player for so long, it appears somewhere else.
const LOST_SECONDS: float = 9.0
const SIGHT_SECONDS: float = 0.25
const FLASH_SECONDS: float = 0.14
## How fast it turns red, and back, in times per second.
const ALERT_RATE: float = 5.0
const CALM_RATE: float = 4.0
const GRAVITY: float = 30.0
## Two shots do not arrive closer than this: the second one would be lost, as the player
## cannot be hurt again so soon, and nobody could answer both.
const SHOT_GAP: float = 0.55
## With a warning this long, or longer, it shoots at where the player is. With a shorter
## one it guesses where they will be, up to this part of the way.
const GENTLE_WARNING: float = 2.5
const MOST_GUESSED: float = 0.85
## The simpler versions come sooner than the engine would choose: beyond a few metres
## nobody tells them apart.
const LOD_BIAS: float = 0.06
## The marks that it can show at once: from there on, the oldest one goes.
const MARKS: int = 4
const MARK_NAMES: Array[StringName] = [&"mark_0", &"mark_1", &"mark_2", &"mark_3"]
## Radius of the mark of a hit, by the damage that it was meant to do.
const MARK_RADIUS: Vector2 = Vector2(0.34, 0.7)
const HEAVY_HIT: float = 40.0
## Of the metal, until it is cold.
const HEAT_SECONDS: float = 0.9
## Below this part of its health, it is seen to be about to break.
const BROKEN: float = 0.5
## Of its lights with a bad contact: how low they go, and the least and the most seconds
## between two changes. No more than three times a second.
const FAINT: float = 0.25
const FLICKER_SECONDS: Vector2 = Vector2(0.17, 0.55)
const LOWEST: float = -3.0
const HIGHEST: float = 40.0

## How fast whatever falls does it: less than 1 under low gravity. Of all of them.
static var fall: float = 1.0
## How fast they all move: less than 1 where everything of theirs weighs more. They do the rest
## as always.
static var pace: float = 1.0

static var _glare_mesh: Mesh
static var _beam_mesh: Mesh

## A zone of gravity holds one up for so long at most, and then leaves it alone for a while, in seconds. How fast it
## turns there, in radians per second.
const MOST_HELD: float = 4.5
const HEAVY_SECONDS: float = 6.0
const HELD_SPIN: float = 0.9

## The same for this one alone, and for one tick: where something presses it down.
var burden: float = 1.0
var player: Player
## The one that protects the player.
var vortex: Vortex
## Every live enemy, this one included.
var flock: Array[Enemy] = []
var ground: WalkGrid
var rng: RandomNumberGenerator
var can_fire: bool = true:
	set(value):
		can_fire = value
		if not can_fire:
			_stop_charging()
var max_health: float = 40.0
var health: float = max_health
## Until it can attack for the first time, for whoever comes from where the player does not
## look, and the same each time that it comes back from being lost.
var grace: float = 0.0
var return_grace: float = 0.0
## Multiplies the time that it warns before each attack.
var warning: float = 1.0
## How bright its eyes and outline are: more when the lamps are low. Set it once it is in
## the tree.
var lights: float = 1.0:
	set(value):
		lights = value
		_is_faint = false
		_skin.set_instance_shader_parameter(&"power", lights)
## Of the fight that it comes to. Set it before anything touches it.
var difficulty: Difficulty = Difficulty.new():
	set(value):
		max_health *= value.health / difficulty.health
		health = max_health
		difficulty = value
var sees_player: bool = true
## If not, launching at it is up to the player: nothing does it for them. It can still be
## looked at. See Assist.is_valid_target().
var is_hostile: bool = true
## How large its shots are seen.
var shot_weight: float = 1.0
## What its shots take, before the level, and how fast they fly.
var shot_damage: float = GameSession.SHOT_DAMAGE
var shot_speed: float = Projectile.SPEED
## Its aim counts among the ones that the level lets aim at once.
var takes_aim: bool = false
## The piece that is hitting it now is a heavy one.
var is_heavy_blow: bool = false
## What is hitting it now finds no weak point, and tears nothing off.
var is_plain_blow: bool = false
## Where the last hit pushed it.
var last_push: Vector3 = Vector3.ZERO
## And where it met its metal: a point that is seen, and not one of the solid around it.
var last_touch: Vector3 = Vector3.ZERO
## The marks on it, the last one first, as the shader wants them.
var marks: Array[Vector4] = []

## How many metres it can be from where one can walk.
var _reach: int = 1
## What the shader paints red or white.
var _skin: GeometryInstance3D
var _is_charging: bool = false
## Held up in the air by a zone of gravity, for as long as it says so: the seconds that are left, how high, since when,
## and until when nothing can hold it again.
var _lifted: float = 0.0
var _lifted_to: float = 0.0
var _lifted_for: float = 0.0
var _heavy_for: float = 0.0
## Seconds until the shot that it warns of.
var _shot_in: float = 0.0
## For how many ticks in a row it has been ready to attack, and the last one of them.
var _waited: int = 0
var _asked_at: int = -2
## The last hit met armor.
var _is_deflected: bool = false
var _alert: float = 0.0
var _flash: float = 0.0
var _map: HitMap
var _heat: float = 0.0
var _is_faint: bool = false
var _flicker_time: float = 0.0
var _sight_time: float = 0.0
var _lost_time: float = 0.0
## Where it fell to without getting to a floor, and for how long it has been there: caught between solid things.
var _wedged_at: Vector3 = Vector3.INF
var _wedged_time: float = 0.0
## One for each cannon, made the first time that it charges.
var _glares: Array[MeshInstance3D] = []
var _beams: Array[MeshInstance3D] = []


func _physics_process(delta: float) -> void:
	# Freed nodes still get the rest of the tick.
	if is_queued_for_deletion():
		return
	_look_out(delta)
	_shot_in -= delta
	grace = maxf(grace - delta, 0.0)
	_heavy_for = maxf(_heavy_for - delta, 0.0)
	if _lifted > 0.0:
		_float(delta)
	else:
		_act(delta)
	_feel_wedged(delta)
	burden = 1.0
	_glow(delta)


## If it weighs so little that a zone of gravity takes it.
func is_light() -> bool:
	return false


## It is up in the air, and can do nothing about it.
func is_held() -> bool:
	return _lifted > 0.0


## To be told in each tick. height: of its middle, over the floor. Nothing holds it for longer than MOST_HELD, nor at once again.
func hold_up(height: float) -> void:
	if not is_light() or _heavy_for > 0.0 or health <= 0.0:
		return
	if _lifted <= 0.0:
		_lifted_for = 0.0
		_stop_charging()
		_be_held(true)
	_lifted = 0.12
	_lifted_to = height


func _float(delta: float) -> void:
	_lifted_for += delta
	_lifted -= delta
	if _lifted_for >= MOST_HELD:
		_lifted = 0.0
		_heavy_for = HEAVY_SECONDS
	var up: float = GravityField.held_speed(velocity.y, global_position.y - _floor_height(), _lifted_to, 1.0, _lifted_for, delta)
	# What it was doing takes it on for a while.
	velocity = Vector3(velocity.x * (1.0 - 1.5 * delta), up, velocity.z * (1.0 - 1.5 * delta))
	rotation.y += HELD_SPIN * delta
	_advance()
	if _lifted <= 0.0:
		_be_held(false)


## On its way down to the floor.
func _is_falling() -> bool:
	return false


func _feel_wedged(delta: float) -> void:
	if not _is_falling() or is_held() or global_position.distance_to(_wedged_at) > Player.WEDGED_ROOM:
		_wedged_at = global_position
		_wedged_time = 0.0
	else:
		_wedged_time += delta


## Something takes it off the floor, or lets it go.
func _be_held(_is_up: bool) -> void:
	pass


## The enemy that a solid body belongs to; null if to none.
static func of(body: Node) -> Enemy:
	if body is Enemy:
		return body as Enemy
	return body.get_parent() as Enemy if body != null else null


func is_charging() -> bool:
	return _is_charging


## In how many seconds it could begin to warn of an attack, if its turn comes; 0 while it warns. INF if it cannot from here, or if
## something holds it up.
func warns_in() -> float:
	if _is_charging:
		return 0.0
	return maxf(_ready_in(), grace) if can_fire and sees_player and health > 0.0 and not is_held() else INF


## at: where it was touched; anywhere if it is not given.
func hit(damage: float, from: Vector3, at: Vector3 = Vector3.INF) -> void:
	if is_queued_for_deletion() or health <= 0.0:
		return
	var place: Vector3 = at if at.is_finite() else global_position
	last_push = from.direction_to(global_position) * damage
	_is_deflected = false
	# Under the dome of an escort nothing gets to the metal.
	var cover: Escort = Escort.cover_of(flock, self, from)
	if cover != null:
		# A heavy one breaks all of those in its way, not only the first.
		for other: Enemy in flock:
			var escort: Escort = other as Escort
			if escort != null and escort.stops(self, from):
				escort.stop_piece(is_heavy_blow, place, self)
		deflected.emit(self, place)
		return
	var taken: float = _weigh_plain(damage) if is_plain_blow else _weigh(damage, from, place)
	if taken <= 0.0 and not _is_deflected:
		return
	_be_marked(damage, from, place)
	health -= taken
	_flash = 0.0 if _is_deflected else 1.0
	_skin.set_instance_shader_parameter(&"wound", clampf(1.0 - health / max_health, 0.01, 1.0))
	_react(taken, from)
	if health > 0.0:
		(deflected if _is_deflected else damaged).emit(self, place)
	else:
		_die()


## The parts that it breaks into, as in pieces.res, and where they are.
func wreck_parts() -> Array[StringName]:
	return []


func wreck_transform() -> Transform3D:
	return global_transform


## What debris is aimed at. Its global position is that of the target.
func aim_node() -> Node3D:
	return self


@abstract func _act(delta: float) -> void


## Until it has rested enough to attack, on its own.
func _ready_in() -> float:
	return INF


## Puts it in another place, from the air, as when it came.
@abstract func _appear(at: Vector3) -> void


## How large the marks on it are.
func _mark_scale() -> float:
	return 1.0


## Every hit leaves its mark on the metal, whatever it does to its health.
func _be_marked(damage: float, from: Vector3, at: Vector3) -> void:
	var point: int = _map.find(_skin, _skin.get_parent() as Skeleton3D, at, from.direction_to(at))
	last_touch = _map.position_of(point)
	var where: Vector3 = _map.places[point]
	var radius: float = lerpf(MARK_RADIUS.x, MARK_RADIUS.y, minf(damage / HEAVY_HIT, 1.0)) * _mark_scale()
	marks.push_front(Vector4(where.x, where.y, where.z, radius))
	if marks.size() > MARKS:
		marks.pop_back()
	for i: int in marks.size():
		_skin.set_instance_shader_parameter(MARK_NAMES[i], marks[i])
	_heat = 1.0


## As new: the story brings it back.
func _be_mended() -> void:
	marks.clear()
	_heat = 0.0
	for title: StringName in MARK_NAMES:
		_skin.set_instance_shader_parameter(title, Vector4.ZERO)
	_skin.set_instance_shader_parameter(&"wound", 0.0)


## Its eyes go down and up again, as with a bad contact. Never while it warns.
func _flicker(delta: float) -> void:
	if health > max_health * BROKEN or health <= 0.0:
		return
	_flicker_time -= delta
	var is_faint: bool = _is_faint
	if _flicker_time <= 0.0:
		_flicker_time = randf_range(FLICKER_SECONDS.x, FLICKER_SECONDS.y)
		is_faint = not is_faint
	if _is_charging:
		is_faint = false
	if is_faint != _is_faint:
		_is_faint = is_faint
		_skin.set_instance_shader_parameter(&"power", lights * (FAINT if is_faint else 1.0))


## What a hit takes away.
func _weigh(damage: float, _from: Vector3, _at: Vector3) -> float:
	return damage


## What a plain blow takes away.
func _weigh_plain(damage: float) -> float:
	return damage


func _react(_damage: float, _from: Vector3) -> void:
	pass


## Something throws it that way, in m/s.
func be_pushed(push: Vector3) -> void:
	velocity += push


## move_and_slide(), at the pace of all of them.
func _advance() -> void:
	var its: float = pace * burden
	if its == 1.0:
		move_and_slide()
		return
	velocity = Vector3(velocity.x * its, velocity.y, velocity.z * its)
	move_and_slide()
	velocity = Vector3(velocity.x / its, velocity.y, velocity.z / its)


func _die() -> void:
	queue_free()
	died.emit(self, global_position)


## Lost enemies never make a combat endless: they come back to where they are seen.
func _look_out(delta: float) -> void:
	_sight_time -= delta
	if _sight_time > 0.0 or ground == null or ground.is_empty():
		return
	_sight_time += SIGHT_SECONDS
	sees_player = ground.sees(global_position, player.vortex_center())
	_lost_time = 0.0 if sees_player else _lost_time + SIGHT_SECONDS
	var is_out: bool = global_position.y < LOWEST or global_position.y > HIGHEST \
			or not _belongs_there() or _wedged_time >= Player.WEDGED_SECONDS
	if is_out or _lost_time >= LOST_SECONDS:
		_lost_time = 0.0
		var place: Vector3 = ground.sample(rng, player.vortex_center(), 9.0, 17.0, 2.0)
		if place.is_finite():
			_stop_charging()
			_appear(place)
			grace = maxf(grace, return_grace)


## If it can go on from where it is.
func _belongs_there() -> bool:
	return ground.is_near(global_position, _reach)


## The player has nothing in orbit to stop a shot: that is when to attack.
func is_bare() -> bool:
	return vortex != null and vortex.model.load_mass() <= 0.0


func _is_other_aiming() -> bool:
	for other: Enemy in flock:
		if other != self and other.is_charging():
			return true
	return false


## If its shot would not come together with that of another, and nobody who is ready too
## has waited longer. To be asked on each tick that it could attack.
func _has_turn(seconds: float) -> bool:
	if grace > 0.0:
		return false
	var now: int = Engine.get_physics_frames()
	_waited = _waited + 1 if _asked_at >= now - 1 else 1
	_asked_at = now
	for other: Enemy in flock:
		if other == self:
			continue
		if other.is_charging():
			# With one at a time, whoever waits keeps its place in the queue.
			if difficulty.aiming == 1 or absf(other._shot_in - seconds) < SHOT_GAP:
				return false
		elif other._asked_at >= now - 1 and other._waited > _waited:
			return false
	return true


## How many more can aim now: the ones that shoot with a flying eye do not count.
func _count_aiming() -> int:
	var count: int = 0
	for other: Enemy in flock:
		if other.takes_aim and other.is_charging():
			count += 1
	return count


## If the level lets one more aim.
func _may_aim() -> bool:
	return difficulty.aiming == 1 or _count_aiming() < difficulty.aiming


## How long something that takes so many seconds warns in this fight.
func _warned(seconds: float, least: float = Difficulty.LEAST_WARNING) -> float:
	return difficulty.warned(seconds * warning, least)


## How well it guesses, from 0 to MOST_GUESSED.
func _skill() -> float:
	return clampf(GENTLE_WARNING - warning, 0.0, MOST_GUESSED)


## Where a shot meets a player who goes on as now. part: how much of that it guesses.
func _ahead(from: Vector3, at: Vector3, part: float) -> Vector3:
	var speed: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
	var met: Vector3 = at
	for step: int in 3:
		met = at + speed * from.distance_to(met) / Projectile.SPEED
	return at.lerp(met, part)


func _start_charging(seconds: float) -> void:
	if not _is_charging:
		_is_charging = true
		_waited = 0
		_shot_in = seconds
		charging_started.emit(self, seconds)


func _stop_charging() -> void:
	# It can be told not to fire before it is built.
	if _is_charging:
		_light_weapon(0.0)
	_is_charging = false
	for light: MeshInstance3D in _glares + _beams:
		light.hide()


func _glow(delta: float) -> void:
	var alert: float = move_toward(_alert, 1.0 if _is_charging else 0.0,
			(ALERT_RATE if _is_charging else CALM_RATE) * delta)
	if alert != _alert:
		_alert = alert
		_skin.set_instance_shader_parameter(&"alert", _alert)
	if _flash > 0.0:
		_flash = maxf(_flash - delta / FLASH_SECONDS, 0.0)
		_skin.set_instance_shader_parameter(&"flash", _flash)
	if _heat > 0.0:
		_heat = maxf(_heat - delta / HEAT_SECONDS, 0.0)
		_skin.set_instance_shader_parameter(&"mark_heat", _heat * _heat)


## What it attacks with lights up as the warning goes on, from 0 to 1.
func _light_weapon(progress: float) -> void:
	_skin.set_instance_shader_parameter(&"charge", progress)


## The ball of light that grows at the muzzle, from 0 to 1, and the line to what it aims
## at. Both are hidden by _stop_charging().
func _show_charge(muzzle: Vector3, target: Vector3, progress: float, size: float = 1.0, cannon: int = 0) -> void:
	_light_weapon(progress)
	while _glares.size() <= cannon:
		_glares.append(_add_light(true))
		_beams.append(_add_light(false))
	var glare: MeshInstance3D = _glares[cannon]
	glare.visible = true
	# It trembles as it fills up.
	var grown: float = size * lerpf(0.25, 1.0, progress) * (1.0 + 0.12 * sin(progress * 60.0))
	glare.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * grown), muzzle)
	var beam: MeshInstance3D = _beams[cannon]
	beam.visible = target.is_finite()
	if beam.visible:
		var way: Vector3 = target - muzzle
		var width: float = lerpf(0.02, 0.07, progress * progress) * size
		beam.global_transform = Transform3D(
				Basis.looking_at(way) * Basis.from_scale(Vector3(width, width, way.length())), muzzle)


## Draws all that goes with an attack, for the loading screen.
func show_warning(target: Vector3) -> void:
	_show_charge(global_position, target, 0.5)


func _add_light(is_ball: bool) -> MeshInstance3D:
	if _glare_mesh == null:
		_build_lights()
	var light: MeshInstance3D = MeshInstance3D.new()
	light.mesh = _glare_mesh if is_ball else _beam_mesh
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.top_level = true
	light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(light)
	return light


## Of the floor under it.
func _floor_height() -> float:
	return ground.height_at(global_position) if ground != null else 0.0


## A free path of its own among the others, on the floor plane.
func _separation(room: float) -> Vector3:
	var push: Vector3 = Vector3.ZERO
	for other: Enemy in flock:
		var gap: Vector3 = global_position - other.global_position
		gap.y = 0.0
		var distance: float = gap.length()
		if other != self and distance < room and distance > 0.01:
			push += gap / distance * (1.0 - distance / room)
	return push


func _turn_towards(at: Vector3, speed: float, delta: float) -> float:
	var offset: Vector3 = at - global_position
	var difference: float = angle_difference(rotation.y, atan2(-offset.x, -offset.z))
	rotation.y += clampf(difference, -speed * delta, speed * delta)
	return absf(difference)


## The mesh of a robot as it is seen, and another one, much simpler, for its shadow.
func _add_model(parent: Node3D, mesh: Mesh, shadow: Mesh) -> MeshInstance3D:
	var model: MeshInstance3D = MeshInstance3D.new()
	model.mesh = mesh
	model.lod_bias = LOD_BIAS
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var caster: MeshInstance3D = MeshInstance3D.new()
	caster.mesh = shadow
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(model)
	if parent is Skeleton3D:
		parent.add_child(caster)
		model.skeleton = ^".."
		caster.skeleton = ^".."
	else:
		model.add_child(caster)
	_skin = model
	_map = HitMap.of(shadow)
	return model


## Something that debris hits, apart from what moves the enemy among the obstacles.
func _add_hit_body(blocks_player: bool) -> AnimatableBody3D:
	var body: AnimatableBody3D = AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = Debris.LAYER_TARGET | (LAYER_BULK if blocks_player else 0)
	body.collision_mask = 0
	add_child(body)
	return body


static func _add_shape(body: CollisionObject3D, shape: Shape3D, at: Transform3D) -> void:
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	collider.transform = at
	body.add_child(collider)


static func _build_lights() -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.42
	ball.height = 0.84
	ball.radial_segments = 16
	ball.rings = 8
	ball.material = light_material(Color(1.0, 0.03, 0.01), 1.7, 0.9)
	_glare_mesh = ball
	var line: BoxMesh = BoxMesh.new()
	line.size = Vector3.ONE
	line.material = light_material(Color(1.0, 0.03, 0.01), 1.7, 0.55)
	# From the origin to -Z.
	var tool: SurfaceTool = SurfaceTool.new()
	tool.append_from(line, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.5)))
	tool.set_material(line.material)
	_beam_mesh = tool.commit()


## Drawn after every effect, as the shots are: nothing may hide a warning.
static func light_material(color: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0, 0, 0, alpha)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = Projectile.SHOT_PRIORITY
	material.disable_fog = true
	return material
