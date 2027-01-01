class_name VfxDirector
extends Node3D
## Turns what happens in the game into light. It only listens, but its slow motion
## (Engine.time_scale) slows the rules of the game down too. Every effect exists from
## the start and is used again and again, and the first frames draw each of them once,
## behind a cover, so that no shader has to be compiled in the middle of a fight.
## Red-orange is only for the enemy shots, so nothing here uses it, except for the
## marks that those same shots leave.

## The loading screen is gone.
signal uncovered

const CYAN: Color = Color(0.15, 0.75, 1.0)
const VIOLET: Color = Color(0.5, 0.15, 1.0)
const ORCHID: Color = Color(0.85, 0.2, 1.0)
const PALE: Color = Color(0.65, 0.8, 1.0)
## Of a hit that armor stops.
const ARMOR_SPARKS: Color = Color(0.85, 0.72, 0.35)
## Of metal against metal: yellow, as nothing that attacks.
const GRIND: Color = Color(1.0, 0.72, 0.28)

## How much of the color of a piece there is in what the vortex does to it.
const LAUNCH_TINT: float = 0.25
## Of the dust of the station: far from the smoke of the oil, that is 1.
const DUST_DARK: float = 0.1
## What hits something lower than this leaves its mark on the floor.
const LOW_HIT: float = 0.9

const EXPLOSIONS: int = 12
const SHOCKWAVES: int = 10
const BOLTS: int = 16
const TRAILS: int = 8
const LIGHTS: int = 4
## Of the enemy shots, apart: a volley must not put out what the player does.
const SHOT_BURSTS: int = 12
## Shots that leave from the same place at once light it up only once.
const SAME_MUZZLE: float = 0.6
## Of the floor under a strike, for each metre of its radius.
const STRIKE_SCORCH: float = 0.75
## A shot that ends further than this from the player does not shake the view.
const SHOT_REACH: float = 12.0
## The instant that a blow lasts for whoever takes it. The stick and the view go on.
const HIT_SLOW_SCALE: float = 0.12
const HIT_SLOW_SECONDS: float = 0.05
## Louder than this, a step raises a wave of dust.
const HEAVY_STEP: float = 0.3

const SLOW_SCALE: float = 0.25
const SLOW_SECONDS: float = 0.6
## A stroke that the player will want to see: several enemies at once, or the guardian
## stopped by a volley.
const STROKE_SLOW_SCALE: float = 0.4
const STROKE_SLOW_SECONDS: float = 0.35
## The instant in which a machine holds before it comes apart, and the real seconds until
## there can be another one.
const HOLD_SCALE: float = 0.08
const HOLD_SECONDS: float = 0.03
const HOLD_REST: float = 0.5
## Only the first bit of the small matter comes in the same frame as its death. The rest
## takes a few more: so many in each, or more if many come apart at once.
const CRUMBS_A_FRAME: int = 2
const CRUMB_FRAMES: int = 4
## Seconds from the end of a machine to the wave of light: its matter comes first. Then the
## same for the last one, which is seen in slow motion.
const LATE_LIGHT: float = 0.36
const LATE_LIGHT_LAST: float = 0.12
## A hit of this damage throws all the chips that a hit can.
const HEAVY_HIT: float = 40.0
## Of its health, under which an enemy smokes and leaks.
const LEAKING: float = 0.7
## From the end of the Demoledor until what burnt inside it bursts, and how much of that it takes to swell; how large
## that burst is, how far its wave goes, and how much of the push of the rest its hull gets.
const EMBER_SECONDS: float = 0.9
const EMBER_SWELL: float = 0.45
const EMBER_BURST: float = 1.1
const EMBER_WAVE: float = 7.0
const HULL_POWER: float = 0.3
const ARMOR_POWER: float = 1.35
## How long what has been destroyed goes on smoking.
const SMOLDER_SECONDS: float = 9.0
const DEATH_SLOW_SCALE: float = 0.35
const DEATH_SLOW_SECONDS: float = 0.7
## Moment of the player's end when the hole collapses, in real seconds.
const COLLAPSE_SECONDS: float = 0.62
## Where one of the endless mode comes down: over the floor, and how large it is.
const ARRIVAL_HEIGHT: float = 2.2
const ARRIVAL_RADIUS: float = 2.6
const FLASH_FADE: float = 3.2
## How white the whole screen turns: a veil. The rooms are bright, and the punch comes from
## the blast, which only takes a part of it.
const FLASH_LARGE: float = 0.22
const FLASH_SMALL: float = 0.1
## How much the wave of an overload shines, of what any other one does.
const OVERLOAD_WAVE: float = 0.3
## After a big burst, the next one is dimmer for this many real seconds.
const BURST_REST: float = 1.0
const REPEATED_LIGHT: float = 0.15
## Whatever shines within SHINE_SPAN of a light is part of the same flash. What comes later than that, but before SHINE_REST
## real seconds, is dim: however many end one after another, there are never more than three flashes in a second. It is a
## bit less than LATE_LIGHT, so that a kill shines after the hit that made it.
const SHINE_REST: float = 0.34
const SHINE_SPAN: float = 0.07
## Of them. The great moments do not wait for SHINE_REST, but they are some of these too.
const MOST_SHINES: int = 3
const DIM: float = 0.2
## The red of the edges when the player is hurt: its opacity at the very edge, how far it
## comes in, and the same with reduced flashes. Even over white, the part of the screen
## that it changes stays under a fifth, and under a tenth. Then the seconds that it takes to
## appear in that case.
const HURT_EDGE: float = 0.45
const HURT_EDGE_REACH: float = 0.14
const HURT_EDGE_REDUCED: float = 0.1
const HURT_EDGE_REACH_REDUCED: float = 0.12
const HURT_EDGE_RISE: float = 0.15
## From this load on, sparks jump between the hole and the pieces.
const ARC_LOAD: float = 0.45
const ARC_SECONDS: float = 0.14

var session: GameSession
var player: Player
var vortex: Vortex
var rig: CameraRig
## Of the story; null if there is none.
var cutscene: Cutscene
## Everything has been drawn once.
var is_warm: bool = false
var black_hole: BlackHole = BlackHole.new()
var shake: CameraShake = CameraShake.new()
var warp: TimeWarp = TimeWarp.new()
var explosions: EffectPool
var shockwaves: EffectPool
var bolts: EffectPool
var trails: EffectPool
var lights: EffectPool
var shot_bursts: EffectPool
var haptics: Haptics = Haptics.new()
var wreckage: Wreckage = Wreckage.new()
var remains: Remains = Remains.new()
var falling: FallingDrones = FallingDrones.new()

## What burns in the hull of a Demoledor that is no more, how long it has left and what holds it.
var _ember: MeshInstance3D = Miniboss.make_core()
var _ember_left: float = 0.0
var _ember_at: Transform3D = Transform3D.IDENTITY
var _hull: Node3D
## Until the next big burst can shine as much.
var _burst_rest: float = 0.0
var _hold_rest: float = 0.0
## Until something else can shine, after what has shone.
var _shine_rest: float = 0.0
## Of each one of the last second, how much of it is left.
var _shines: Array[float] = []
## What is still to come of what has begun, and in how many seconds.
var _late: Array[Callable] = []
var _late_times: PackedFloat32Array = []
## The small matter that waits for its frame, and the last one in which some came out.
var _crumbs: Array[Callable] = []
var _crumb_frame: int = -1
var _crumb_rate: int = CRUMBS_A_FRAME
## Where and when the last shot came out.
var _muzzle: Vector3 = Vector3.INF
var _muzzle_tick: int = -1
var _flash: ColorRect
var _hurt_edge: ColorRect
## Ties the hole to the glove that makes it.
var _tether: MeshInstance3D
## Seconds since the red of the edges started.
var _hurt_time: float = PlayerModel.BURN_SECONDS
var _dummies: Array[Node] = []
var _arc_time: float = 0.0
## Real seconds since the player's end; negative while alive.
var _death_time: float = -1.0
var _death_place: Vector3 = Vector3.ZERO


func _ready() -> void:
	# The effects move on every frame, on their own.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	black_hole.player = player
	black_hole.vortex = vortex
	add_child(black_hole)
	shake.rig = rig
	add_child(shake)
	add_child(warp)
	explosions = EffectPool.new(self, EXPLOSIONS, func() -> Effect: return Explosion.new())
	shockwaves = EffectPool.new(self, SHOCKWAVES, func() -> Effect: return Shockwave.new())
	bolts = EffectPool.new(self, BOLTS, func() -> Effect: return Lightning.new())
	trails = EffectPool.new(self, TRAILS, func() -> Effect: return Trail.new())
	lights = EffectPool.new(self, LIGHTS, func() -> Effect: return BlastLight.new())
	shot_bursts = EffectPool.new(self, SHOT_BURSTS, func() -> Effect: return Explosion.new())
	add_child(wreckage)
	add_child(remains)
	add_child(_ember)
	_ember.hide()
	falling.crashed.connect(_on_drone_crashed)
	add_child(falling)
	haptics.session = session
	haptics.player = player
	haptics.vortex = vortex
	add_child(haptics)
	_add_flash()
	_add_tether()

	vortex.absorbed.connect(_on_absorbed)
	vortex.launched.connect(_on_launched)
	vortex.shielded.connect(_on_shielded)
	vortex.overloaded.connect(_on_overloaded)
	session.shot_fired.connect(_on_shot_fired)
	session.enemy_spawned.connect(_on_enemy_spawned)
	session.arrived.connect(_on_arrived)
	session.enemy_killed.connect(_on_enemy_killed)
	session.player_hurt.connect(_on_player_hurt)
	session.game_over.connect(_on_game_over)
	session.restarted.connect(_on_restarted)
	session.blasted.connect(_on_blasted)
	session.struck.connect(_on_struck)
	session.scraped.connect(_on_scraped)
	session.thudded.connect(_on_thudded)
	session.dusted.connect(_on_dusted)
	session.multi_killed.connect(_on_multi_killed)
	session.place_changed.connect(_on_place_changed)
	if cutscene != null:
		cutscene.shot_started.connect(_on_shot_started)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	_start_warm_up()


func _process(delta: float) -> void:
	var real: float = RealTime.of(delta)
	shake.least = session.rumble
	if not is_warm:
		return
	if _flash.visible:
		_flash.color.a -= FLASH_FADE * real
		_flash.visible = _flash.color.a > 0.0
	_burst_rest = maxf(_burst_rest - real, 0.0)
	_hold_rest = maxf(_hold_rest - real, 0.0)
	_shine_rest = maxf(_shine_rest - real, 0.0)
	for i: int in range(_shines.size() - 1, -1, -1):
		_shines[i] -= real
		if _shines[i] <= 0.0:
			_shines.remove_at(i)
	_do_what_is_late(delta)
	_throw_crumbs()
	_follow_ember(delta)
	_fade_hurt_edge(delta)
	_stretch_tether()
	_add_arcs(delta)
	if _death_time >= 0.0:
		_play_death(real)


func _notification(what: int) -> void:
	# It would stay there, whiter than the menu.
	if what == NOTIFICATION_PAUSED and _flash != null:
		_flash.hide()
		_hurt_time = PlayerModel.BURN_SECONDS
		_hurt_edge.hide()


func _apply_settings() -> void:
	var quality: SettingsData.Quality = Settings.data.quality as SettingsData.Quality
	var is_low: bool = quality == SettingsData.Quality.LOW
	var reduced: bool = Settings.data.reduce_flashes
	var is_calm: bool = Settings.data.comfort
	black_hole.apply_quality(quality)
	black_hole.is_soft = reduced
	Shockwave.distorts = not is_low
	Shockwave.soft = reduced
	Explosion.few_particles = is_low or is_calm
	Explosion.soft_flash = reduced
	BlastLight.soft = reduced
	Wreckage.few_pieces = is_low or is_calm
	Remains.is_low = is_low
	remains.apply_quality()
	wreckage.apply_quality()
	shake.strength = 0.0 if reduced or is_calm else 1.0
	warp.is_allowed = not is_calm
	GravityField.bob = 0.0 if is_calm else GravityField.BOB
	if reduced:
		# Also what was already shining when it was turned on, in the pause.
		for pool: EffectPool in [bolts, lights, shockwaves] as Array[EffectPool]:
			pool.stop()
		_flash.hide()
	session.arena.apply_quality(quality)


func _play_death(real: float) -> void:
	var before: float = _death_time
	_death_time += real
	player.show_swallowed(_death_time / COLLAPSE_SECONDS, black_hole.center())
	if before < COLLAPSE_SECONDS and _death_time >= COLLAPSE_SECONDS:
		_death_place = black_hole.center()
		_burst(_death_place, 1.7, 9.0, CYAN, VIOLET, FLASH_LARGE)
		_strike_around(_death_place, 7, 6.0)
		shake.add(0.9)


func _on_absorbed(piece: Debris) -> void:
	black_hole.gulp(piece.mass_value)
	_ring(piece.global_position, piece.global_position - vortex.global_position,
			0.9, _tint(piece), 0.25)


func _on_launched(piece: Debris) -> void:
	# Of the vortex, with something of the piece that it throws.
	var color: Color = ORCHID.lerp(_tint(piece), LAUNCH_TINT)
	var weight: float = piece.mass_value / Debris.MASSES[Debris.Kind.CAR]
	(trails.next() as Trail).play(piece, color, 0.34 + 0.4 * weight)
	var way: Vector3 = piece.linear_velocity.normalized()
	if player.has_glove:
		# The shot comes from the glove.
		_ring(player.glove_position(), way, 0.55, color, 0.22)
		if not Settings.data.reduce_flashes:
			(bolts.next() as Lightning).play(player.glove_position(), piece.global_position, color, 0.03, 0.16)
	_ring(piece.global_position, way, 0.9 + 0.8 * weight, color, 0.28)
	# It goes that way, and the air and the dust of the floor go the other one.
	_sparks(piece.global_position, way * 2.2, 0.8 + 0.5 * weight, ORCHID)
	# Low, so that the robot is not lost in it.
	remains.blow_smoke(player.global_position + Vector3.UP * 0.05, -way * Vector3(2.4, 0.0, 2.4), 2 + roundi(2.0 * weight), 0.26,
			0.6, DUST_DARK)
	_light(piece.global_position, ORCHID, 5.0 + 3.0 * weight, 8.0, 0.24)
	shake.add(0.16 + 0.14 * weight)
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


## Matter first: hot metal that flies back, bounces and cools, dust, and the light of the sparks. The energy of the
## vortex is only the ring around it.
func _on_impacted(piece: Debris, target: Node3D, at: Vector3) -> void:
	var weight: float = piece.mass_value / Debris.MASSES[Debris.Kind.CAR]
	var back: Vector3 = at.direction_to(vortex.global_position)
	shake.add((0.2 + 0.25 * weight) * _nearness(at))
	_light(at, GRIND, 7.0 + 5.0 * weight, 8.0 + 3.0 * weight, 0.32)
	_ring(at, back, 1.3 + 1.5 * weight, ORCHID.lerp(_tint(piece), LAUNCH_TINT), 0.32)
	_sparks(at, back * 0.6 + Vector3.UP * 0.4, 1.0 + 0.8 * weight, GRIND)
	if Enemy.of(target) != null:
		# What matters is what it does to the metal: see _on_enemy_damaged().
		return
	remains.throw_metal(at, back * 0.5 + Vector3.UP * 0.5, 5.5 + 3.0 * weight, 8 + roundi(18.0 * weight), 2 + roundi(5.0 * weight),
			1.5, 0.8 + 0.4 * weight)
	remains.blow_smoke(at, back * 0.5, 2 + roundi(3.0 * weight), 0.4 + 0.35 * weight, 1.0, DUST_DARK)
	var floor_at: Vector3 = _under(at)
	if at.y - floor_at.y < LOW_HIT:
		remains.burn(floor_at, Vector3.UP, 0.7 + 0.7 * weight, 1.0)
	if weight > 0.5:
		_strike_around(at, 2, 3.0)


func _on_shielded(at: Vector3) -> void:
	# The piece bursts in its place.
	var out: Vector3 = vortex.global_position.direction_to(at)
	(explosions.next() as Explosion).play_shatter(at, out + Vector3.UP * 0.3, 0.9, PALE)
	_ring(at, out, 2.0, PALE, 0.3)
	_light(at, CYAN, 4.0, 6.0, 0.2)
	shake.add(0.35)
	shake.kick(out, 0.45)


func _on_overloaded(at: Vector3) -> void:
	# Behind the player, who has to stay in view. One wave only, and dim: it passes over most of the screen, and
	# no more than a fifth of it may flash. What shines is the ball, and its bolts.
	_burst(black_hole.center(), 1.3, 15.0, ORCHID, VIOLET, FLASH_SMALL, OVERLOAD_WAVE)
	_strike_around(at, 9, 9.0)
	shake.add(1.0)


func _on_shot_fired(projectile: Projectile) -> void:
	# The same shot flies many times.
	if not projectile.expired.is_connected(_on_shot_expired):
		projectile.expired.connect(_on_shot_expired.bind(projectile))
		projectile.passed.connect(_on_shot_passed)
	var from: Vector3 = projectile.origin
	var tick: int = Engine.get_physics_frames()
	if tick == _muzzle_tick and from.distance_to(_muzzle) < SAME_MUZZLE:
		return
	_muzzle_tick = tick
	_muzzle = from
	var weight: float = projectile.weight
	(shot_bursts.next() as Explosion).play_sparks(from, projectile.direction * 1.8, 0.75 * weight, Projectile.COLOR)
	_ring(from, projectile.direction, 1.1 * weight, Projectile.COLOR, 0.2)
	shake.add(0.12 * weight * _nearness(from))


func _on_shot_expired(at: Vector3, shot: Projectile) -> void:
	if shot.normal == Vector3.ZERO:
		# It went out in the air.
		return
	(shot_bursts.next() as Explosion).play_sparks(at + shot.normal * 0.1, shot.normal * 0.9 + Vector3.UP * 0.3,
			0.7 * shot.weight, Projectile.COLOR)
	remains.burn(at, shot.normal, 0.7 * shot.weight, 1.0, true)
	shake.add(0.3 * maxf(1.0 - at.distance_to(player.global_position) / SHOT_REACH, 0.0))


func _on_shot_passed(_at: Vector3) -> void:
	shake.add(0.24)


func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.damaged.connect(_on_enemy_damaged)
	enemy.deflected.connect(_on_deflected)
	enemy.weak_hit.connect(_on_weak_hit)
	enemy.stepped.connect(_on_stepped)
	if enemy is Guardian:
		var guardian: Guardian = enemy as Guardian
		if not guardian.staggered.is_connected(_on_guardian_staggered):
			guardian.staggered.connect(_on_guardian_staggered)
			guardian.phase_changed.connect(_on_phase_changed.bind(guardian))
			guardian.torn.connect(_on_guardian_torn.bind(guardian))
			guardian.died.connect(_on_guardian_fell)
	else:
		enemy.died.connect(_on_enemy_died)
	if enemy is Escort:
		(enemy as Escort).dome_broken.connect(_on_dome_broken)
	if enemy is Walker:
		(enemy as Walker).shield_lost.connect(_on_shield_lost.bind(enemy))
		(enemy as Walker).toppled.connect(_on_toppled)


## The light under one that comes down: from behind, the place itself lights up.
func _on_arrived(_enemy: Enemy, over: Vector3, is_unseen: bool) -> void:
	_ring(over + Vector3.UP * 0.1, Vector3.UP, ARRIVAL_RADIUS, PALE, 0.7)
	_light(over + Vector3.UP * ARRIVAL_HEIGHT, PALE, 7.0 if is_unseen else 4.0, 12.0 if is_unseen else 7.0, 0.8)


## What it is made of comes out. The light comes later: see _on_enemy_killed().
func _on_enemy_died(enemy: Enemy, _at: Vector3) -> void:
	var push: Vector3 = enemy.last_push.normalized()
	var touch: Vector3 = enemy.last_touch
	if enemy is Drone:
		_break_drone(enemy as Drone, touch, push)
	elif enemy is Miniboss:
		_break_miniboss(enemy as Miniboss, touch, push)
	else:
		_break_walker(enemy, touch, push)
	_hold()


func _break_walker(enemy: Enemy, touch: Vector3, push: Vector3) -> void:
	var middle: Vector3 = enemy.global_position
	wreckage.break_up(enemy.wreck_parts(), enemy.wreck_transform(), push, touch)
	_grind(touch, push * 0.4 + Vector3.UP * 0.5, 2.2)
	shake.add(0.5 * _nearness(middle))
	_scatter(middle, touch, push)


## The small matter of a walker.
func _scatter(middle: Vector3, touch: Vector3, push: Vector3) -> void:
	_crumble(func() -> void:
		# Through it, and back from where it was hit.
		remains.throw_metal(middle, push * 0.7 + Vector3.UP * 0.3, 8.5, 45, 14, 1.4)
		remains.throw_metal(touch, Vector3.UP * 0.4 - push * 0.5, 6.0, 26, 8, 1.6)
		remains.throw_cables(middle, push * 0.5 + Vector3.UP * 0.4, 6.5, 7))
	_crumble(func() -> void:
		remains.throw_oil(middle, push * 0.6 + Vector3.UP * 0.2, 6.5, 44, 1.2)
		remains.blow_smoke(middle, push * 0.4, 14, 0.9, 1.9)
		remains.burn(_under(middle), Vector3.UP, 2.1, 1.0)
		remains.spill(middle + push * 0.8, 1.3)
		remains.spill(middle + push * 2.2 + push.cross(Vector3.UP) * randf_range(-0.8, 0.8), 0.7)
		remains.smolder(_under(middle) + Vector3.UP * 0.3, SMOLDER_SECONDS, 0.75, 0.22))


## Its armour flies off, whole and heavy. Its hull drops where it was, open, and what burns in it bursts the last.
func _break_miniboss(boss: Miniboss, touch: Vector3, push: Vector3) -> void:
	var middle: Vector3 = boss.global_position
	var from: Transform3D = boss.wreck_transform()
	var armor: Array[StringName] = boss.wreck_parts()
	armor.erase(&"miniboss_body")
	# The one that cannot be missing goes first: there may be no room for them all.
	_hull = wreckage.throw(&"miniboss_body", from, Vector3.ZERO, touch, HULL_POWER)
	wreckage.break_up(armor, from, push * 0.5, touch, ARMOR_POWER)
	_grind(touch, push * 0.4 + Vector3.UP * 0.5, 2.8)
	_grind(middle, Vector3.UP, 2.4)
	shake.add(0.7 * _nearness(middle))
	_scatter(middle, touch, push)
	_ember_at = boss.core_transform().orthonormalized()
	if _hull != null:
		_ember_at = _hull.global_transform.affine_inverse() * _ember_at
	_ember_left = EMBER_SECONDS
	_ember.show()
	_follow_ember(0.0)


## It goes with its hull, and swells before it bursts.
func _follow_ember(delta: float) -> void:
	if not _ember.visible:
		return
	_ember_left -= delta
	var at: Transform3D = _hull.global_transform * _ember_at if _hull != null else _ember_at
	_ember.global_transform = at.scaled_local(Vector3.ONE * lerpf(1.35, 1.0, clampf(_ember_left / EMBER_SWELL, 0.0, 1.0)))
	if _ember_left > 0.0:
		return
	_put_ember_out()
	var ahead: Vector3 = (at.basis.z + Vector3.UP * 0.5).normalized()
	_burst(at.origin, EMBER_BURST, EMBER_WAVE, Miniboss.CORE_COLOR, PALE, 0.0)
	_grind(at.origin, ahead, 3.0)
	# It is heard too.
	wreckage.touched.emit(at.origin, 1.0)
	shake.add(0.6 * _nearness(at.origin))
	remains.throw_metal(at.origin, ahead, 10.0, 50, 16, 1.3, 1.4)
	remains.throw_cables(at.origin, ahead, 6.0, 4)
	remains.blow_smoke(at.origin, ahead * 0.5, 10, 0.9, 2.2)
	remains.burn(_under(at.origin), Vector3.UP, 3.2, 1.0)


func _put_ember_out() -> void:
	_ember.hide()
	_hull = null


## It loses its lift; the rest comes when it crashes.
func _break_drone(drone: Drone, touch: Vector3, push: Vector3) -> void:
	var husk: Node3D = falling.drop(drone)
	# As all the robots, it was modelled with its left on +X; but it looks to -Z.
	var side: StringName = &"drone_wing_r" if (touch - drone.global_position).dot(drone.global_basis.x) < 0.0 else &"drone_wing_l"
	wreckage.throw(side, drone.wreck_transform(), push, touch)
	_grind(touch, Vector3.UP * 0.4 - push * 0.3, 1.4)
	remains.smolder(Vector3.ZERO, FallingDrones.SECONDS, 0.5, 0.045, husk)
	shake.add(0.35 * _nearness(touch))
	_crumble(func() -> void:
		remains.throw_metal(touch, push * 0.4 + Vector3.UP * 0.3, 7.5, 30, 8, 1.3)
		remains.throw_cables(touch, push * 0.3 + Vector3.UP * 0.4, 5.5, 3, 0.8)
		remains.throw_oil(touch, push * 0.4, 5.0, 18)
		remains.blow_smoke(touch, push * 0.3, 6, 0.5, 1.3))


func _on_drone_crashed(at: Transform3D, speed: Vector3) -> void:
	var way: Vector3 = Vector3(speed.x, 0.0, speed.z).limit_length(4.0) / 4.0
	var place: Vector3 = at.origin
	wreckage.break_up([&"drone_body", &"drone_nose", &"drone_wing_l", &"drone_engine_l"] as Array[StringName], Drone.wreck_of(at), way, place, 0.7)
	_grind(place, way + Vector3.UP * 0.8, 1.7)
	wreckage.touched.emit(place, 1.0)
	shake.add(0.3 * _nearness(place))
	_crumble(func() -> void:
		remains.throw_metal(place, way * 0.5 + Vector3.UP * 0.6, 6.5, 26, 8, 0.9)
		remains.throw_cables(place, way * 0.4 + Vector3.UP * 0.5, 4.5, 2, 0.8)
		remains.throw_oil(place, way * 0.5 + Vector3.UP * 0.3, 5.0, 22)
		remains.blow_smoke(place, way * 0.4 + Vector3.UP * 0.2, 6, 0.55, 1.4)
		remains.burn(_under(place), Vector3.UP, 1.3, 1.0)
		remains.spill(place + way * 0.5, 0.8)
		remains.smolder(_under(place) + Vector3.UP * 0.2, SMOLDER_SECONDS * 0.7, 0.6, 0.25))


func _on_shield_lost(part: StringName, from: Transform3D, enemy: Enemy) -> void:
	var push: Vector3 = enemy.last_push.normalized()
	wreckage.throw(part, from, push * 0.6, enemy.last_touch)
	if enemy.health <= 0.0:
		# All the rest comes with it.
		return
	remains.throw_metal(enemy.last_touch, Vector3.UP * 0.4, 5.0, 8, 4, 0.8)
	remains.throw_cables(enemy.last_touch, Vector3.UP * 0.3, 4.0, 1, 0.7)


## The plates and the tanks that it loses in each phase, as heavy as they look.
func _on_guardian_torn(piece: StringName, from: Transform3D, count: int, guardian: Guardian) -> void:
	var at: Vector3 = from.origin
	var out: Vector3 = guardian.global_position.direction_to(Vector3(at.x, guardian.global_position.y, at.z))
	var ahead: Vector3 = -guardian.global_basis.z
	for i: int in count:
		var body: Node3D = wreckage.throw(piece, Guardian.whole(piece, from), out * 0.5 + ahead * 0.35, at, 0.9)
		if body != null:
			remains.smolder(Vector3.ZERO, SMOLDER_SECONDS, 0.5, 0.2, body)
	_grind(at, out + Vector3.UP * 0.5, 2.6)
	_crumble(func() -> void:
		remains.throw_metal(at, out * 0.5 + ahead * 0.4, 9.0, 55, 20, 1.3, 1.6)
		remains.throw_cables(at, out * 0.5 + ahead * 0.3, 6.0, 6, 1.7)
		remains.throw_oil(at, out * 0.4 + ahead * 0.5, 7.0, 45, 1.7)
		remains.blow_smoke(at, out * 0.5, 9, 1.1, 2.2))
	# From the hole that is left.
	remains.smolder(guardian.to_local(at), INF, 0.6, 0.3, guardian)


## The heaviest thing in the game: it bursts from its hands to its heart as it comes down, and that one goes the last.
## It stays whole enough to speak, for the story.
func _on_guardian_fell(enemy: Enemy, at: Vector3) -> void:
	var ahead: Vector3 = -enemy.global_basis.z
	var side: Vector3 = enemy.global_basis.x
	for i: int in 5:
		var place: Vector3 = at + side * [-3.0, 3.0, -1.8, 1.8, 0.4][i] + Vector3.UP * [-1.8, -1.4, 1.4, 1.0, 2.0][i]
		_later(0.32 * i, func() -> void:
			_grind(place, ahead + Vector3.UP * 0.4, 3.2)
			remains.throw_metal(place, ahead * 0.8 + Vector3.UP * 0.3, 10.0, 60, 22, 1.4, 1.9)
			remains.throw_oil(place, ahead * 0.8, 7.5, 36, 1.9)
			remains.throw_cables(place, ahead * 0.7, 6.0, 5, 1.9)
			remains.blow_smoke(place, ahead * 0.6, 9, 1.3, 2.4)
			wreckage.touched.emit(place, 1.0)
			shake.add(0.5))
	remains.smolder(enemy.to_local(at), SMOLDER_SECONDS * 2.0, 0.8, 0.22, enemy)
	_later(Guardian.FALL_SECONDS, func() -> void:
		_blast(at, 1.3, 10.0, CYAN, PALE, true, 0.6)
		_light(at, CYAN, 5.0, 14.0, 0.6)
		_grind(at, ahead, 3.6)
		remains.throw_metal(at, ahead, 11.0, 70, 26, 1.3, 2.0)
		remains.spill(at + ahead * 2.0, 3.2)
		remains.spill(at + ahead * 3.4 + side * 1.8, 1.6)
		remains.burn(_under(at), Vector3.UP, 5.0, 1.0)
		for i: int in 8:
			var out: Vector3 = ahead.rotated(Vector3.UP, TAU * i / 8.0)
			remains.blow_smoke(_under(at) + out * 3.0 + Vector3.UP * 0.4, out * 1.4, 2, 1.2, 2.0, 0.15)
		shake.add(1.0))


## A heavy piece against the dome of an escort.
func _on_dome_broken(at: Vector3) -> void:
	_ring(at, at.direction_to(vortex.global_position), 4.0, Escort.COLOR, 0.4)
	_sparks(at, at.direction_to(vortex.global_position), 1.5, Escort.COLOR)
	_light(at, Escort.COLOR, 6.0, 9.0, 0.3)
	shake.add(0.3 * _nearness(at) + 0.1)


func _on_weak_hit(enemy: Enemy, at: Vector3) -> void:
	var is_boss: bool = enemy is Guardian
	_ring(at, at.direction_to(vortex.global_position), 3.4 if is_boss else 2.2, CYAN, 0.35)
	_sparks(at, at.direction_to(vortex.global_position), 1.7 if is_boss else 1.2, PALE)
	_light(at, CYAN, 7.0, 10.0, 0.3)
	shake.add(0.35 * _nearness(at) + 0.1)


## A landing, a step or a fist on the floor.
func _on_stepped(at: Vector3, weight: float) -> void:
	shake.add(weight * 0.55 * _nearness(at))
	if weight > HEAVY_STEP:
		(shockwaves.next() as Shockwave).play_blast(at + Vector3.UP * 0.1, 3.0 + 6.0 * weight, PALE * 0.5, 0.5, false)


## The one of the truce, on its side. It breaks no further: it still has to be known.
func _on_toppled(at: Vector3) -> void:
	remains.throw_metal(at + Vector3.UP * 0.4, Vector3.UP * 0.6, 3.5, 14, 5, 0.3)
	remains.throw_oil(at + Vector3.UP * 0.5, Vector3.UP * 0.4, 2.5, 14)
	remains.spill(at, 0.9)
	remains.blow_smoke(at + Vector3.UP * 0.4, Vector3.UP * 0.3, 5, 0.7, 1.6)


## Red, as every mark that an attack leaves.
func _on_struck(at: Vector3, radius: float) -> void:
	_sparks(at + Vector3.UP * 0.3, Vector3.UP, 1.0 + radius * 0.25, Projectile.COLOR)
	(shockwaves.next() as Shockwave).play_blast(at + Vector3.UP * 0.1, radius * 1.15, Projectile.COLOR, 0.4, false)
	remains.burn(at, Vector3.UP, radius * STRIKE_SCORCH, 1.0, true)
	_light(at + Vector3.UP, Projectile.COLOR, 6.0, radius * 3.0, 0.35)
	shake.add(0.5 * _nearness(at))


## Few and yellow, as metal against metal.
func _on_scraped(at: Vector3, way: Vector3) -> void:
	_sparks(at, Vector3.UP * 0.4 - way * 0.6, 0.5, ARMOR_SPARKS)


## It is felt from the floor up: dust all around, if it is on the floor.
func _on_thudded(at: Vector3, power: float) -> void:
	shake.add((0.12 + 0.6 * power) * _nearness(at))
	if at.y > 0.5:
		return
	var puffs: int = roundi(lerpf(4.0, 14.0, power))
	for i: int in puffs:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / puffs)
		_on_dusted(at + way * 0.7, way * lerpf(1.5, 4.5, power), power)


## way: how fast it goes, in m/s.
func _on_dusted(at: Vector3, way: Vector3, amount: float) -> void:
	var size: float = 0.28 + 0.35 * amount
	remains.blow_smoke(at + Vector3.UP * 0.1, way / (size * Remains.PUFF_SPEED), 1 + roundi(amount), size, 1.2, DUST_DARK)


func _on_multi_killed(_count: int, at: Vector3) -> void:
	_later(LATE_LIGHT, func() -> void: _ring(at, Vector3.UP, 7.0, CYAN, 0.5))
	shake.add(0.4)
	if not session.is_over:
		warp.slow(STROKE_SLOW_SCALE, STROKE_SLOW_SECONDS)


func _on_guardian_staggered(at: Vector3) -> void:
	_burst(at, 1.6, 9.0, CYAN, PALE, 0.0)
	_strike_around(at, 6, 7.0)
	shake.add(0.8)
	remains.throw_metal(at, at.direction_to(vortex.global_position), 8.0, 30, 10, 1.3, 1.5)
	remains.throw_oil(at, at.direction_to(vortex.global_position), 6.0, 24, 1.6)
	warp.slow(STROKE_SLOW_SCALE, STROKE_SLOW_SECONDS)


func _on_phase_changed(_phase: int, guardian: Guardian) -> void:
	# After what it loses: see _on_guardian_torn().
	var at: Vector3 = guardian.aim_node().global_position
	_later(LATE_LIGHT_LAST, func() -> void:
		_burst(at, 2.0, 14.0, CYAN, PALE, FLASH_SMALL)
		_strike_around(at, 8, 9.0))
	shake.add(1.0)
	warp.slow(SLOW_SCALE, SLOW_SECONDS)


## The metal gives: chips fly on with the push, and more of them back from where it was
## hit, which is what the player sees.
func _on_enemy_damaged(enemy: Enemy, _at: Vector3) -> void:
	var at: Vector3 = enemy.last_touch
	var push: Vector3 = enemy.last_push.normalized()
	var weight: float = minf(enemy.last_push.length() / HEAVY_HIT, 1.0)
	var scale: float = 1.5 if enemy is Guardian else 1.0
	_grind(at, Vector3.UP * 0.5 - push * 0.6, (0.7 + 0.7 * weight) * scale)
	remains.throw_metal(at, Vector3.UP * 0.4 - push * 0.6, 5.0 + 2.0 * weight, 7 + roundi(16.0 * weight),
			1 + roundi(5.0 * weight), 1.2, scale)
	remains.throw_metal(at, push * 0.8 + Vector3.UP * 0.3, 6.5, 3 + roundi(8.0 * weight), 1, 0.8, scale)
	remains.blow_smoke(at, -push * 0.3, 2 + roundi(2.0 * weight), 0.35 * scale, 0.9)
	var left: float = enemy.health / enemy.max_health
	if left < LEAKING:
		remains.throw_oil(at, push * -0.3, 3.5, 5 + roundi(9.0 * weight), scale)
		remains.spill(Vector3(at.x, enemy.global_position.y, at.z), randf_range(0.25, 0.45) * scale)
	if left <= Enemy.BROKEN and enemy is not Guardian:
		remains.smolder(enemy.to_local(at), INF, lerpf(0.55, 0.4, left / Enemy.BROKEN), lerpf(0.1, 0.18, left / Enemy.BROKEN), enemy)


## Few and yellow, as of a grinder, and thrown back at who launched: nothing of the pale
## burst of a hit that counts.
func _on_deflected(_enemy: Enemy, at: Vector3) -> void:
	var back: Vector3 = at.direction_to(vortex.global_position) + Vector3.UP * 0.6
	_sparks(at, back, 0.45, ARMOR_SPARKS)
	remains.throw_metal(at, back * 0.5, 4.0, 4, 0, 0.6)


func _on_enemy_killed(at: Vector3, _gained: int, last_of_wave: bool) -> void:
	if last_of_wave:
		shake.add(0.75)
		if not session.is_over:
			warp.slow(SLOW_SCALE, SLOW_SECONDS)
		_shine(LATE_LIGHT_LAST, func() -> void:
			_burst(at, 1.0, 9.0, CYAN, VIOLET, FLASH_SMALL)
			_strike_around(at, 6, 7.0))
	else:
		shake.add(0.3 * _nearness(at) + 0.1)
		_shine(LATE_LIGHT, func() -> void:
			var may_shine: bool = _may_shine()
			(shockwaves.next() as Shockwave).play_blast(at, 3.4, CYAN * (0.6 if may_shine else DIM), 0.45, false)
			_light(at, CYAN, 3.0, 8.0, 0.35)
			if may_shine:
				_strike_around(at, 1, 3.5))


## The upgrade that hurts whoever is near a hit, or a walker that takes others with it.
func _on_blasted(at: Vector3, radius: float) -> void:
	# The end of a walker pushes air and dust, and no light.
	var is_walker: bool = is_equal_approx(radius, Walker.BLAST_RADIUS)
	_ring(at, Vector3.UP, radius, PALE * 0.3 if is_walker else ORCHID, 0.35)


func _on_player_hurt(_amount: float) -> void:
	shake.add(0.6)
	shake.kick(session.hurt_from - player.vortex_center())
	player.show_hurt(session.hurt_from)
	# The burst of the vortex is slow enough by itself.
	if session.hurt_cause != GameSession.HurtCause.OVERLOAD and not Settings.data.reduce_flashes \
			and not session.is_over:
		warp.slow(HIT_SLOW_SCALE, HIT_SLOW_SECONDS)
	# It never starts again before it ends, so there are not more than two a second.
	if _hurt_time >= PlayerModel.BURN_SECONDS:
		_hurt_time = 0.0


func _on_game_over(_score: int, _best: int) -> void:
	_death_time = 0.0
	black_hole.swallow_player()
	warp.slow(DEATH_SLOW_SCALE, DEATH_SLOW_SECONDS)


func _on_restarted() -> void:
	warp.cancel()
	shake.stop()
	_death_time = -1.0
	player.show_swallowed(0.0, Vector3.ZERO)
	_flash.hide()
	_burst_rest = 0.0
	_shine_rest = 0.0
	_hurt_time = PlayerModel.BURN_SECONDS
	_hurt_edge.hide()
	# The first game starts during the warm-up, which has to be seen whole.
	if is_warm:
		_clear()


## Another place: nothing of the last one is there.
func _on_place_changed() -> void:
	_apply_settings()
	if session.is_crossing:
		# What was still burning or flying stays behind.
		for pool: EffectPool in _pools():
			pool.stop()
	if is_warm:
		_sweep()


## The scenes place their own fallen ones, whole enough to be known, and nothing can be
## between them and the camera. The marks, the chips and the oil stay.
func _on_shot_started(index: int) -> void:
	if index == 0:
		_put_ember_out()
		wreckage.clear()
		falling.clear()


func _tint(piece: Debris) -> Color:
	return Debris.COLORS[piece.kind]


func _pools() -> Array[EffectPool]:
	return [explosions, shockwaves, bolts, trails, lights, shot_bursts]


## Everything that a destroyed thing gives off, layer by layer.
func _blast(at: Vector3, size: float, wave: float, color: Color, late_color: Color, bends: bool,
		wave_light: float = 1.0) -> void:
	(explosions.next() as Explosion).play_blast(at, size, color, late_color)
	(shockwaves.next() as Shockwave).play_blast(at, wave, color * wave_light, 0.5 + wave * 0.03, bends)


## One of the great moments: it lights the whole room up and whitens the view, both at
## most once a second, if there have not been too many lights. Its ball and its wave are always whole.
func _burst(at: Vector3, size: float, wave: float, color: Color, late_color: Color, veil: float,
		wave_light: float = 1.0) -> void:
	_blast(at, size, wave, color, late_color, true, wave_light)
	var is_first: bool = _burst_rest <= 0.0 and _may_shine(true, true)
	_light(at, color, 9.0 * (1.0 if is_first else REPEATED_LIGHT), 8.0 + size * 5.0, 0.5)
	if is_first:
		_burst_rest = BURST_REST
		if veil > 0.0:
			_flash_screen(veil)


## Time almost stops for an instant, unless it is already slow.
func _hold() -> void:
	if _hold_rest > 0.0 or Settings.data.reduce_flashes or session.is_over or warp.is_active():
		return
	_hold_rest = HOLD_REST
	warp.slow(HOLD_SCALE, HOLD_SECONDS)


func _later(seconds: float, what: Callable) -> void:
	_late.append(what)
	_late_times.append(seconds)


## The light of a kill. That of the Demoledor waits for what still burns in it.
func _shine(seconds: float, what: Callable) -> void:
	_later(seconds, func() -> void:
		if _ember.visible:
			_later(_ember_left + LATE_LIGHT, what)
		else:
			what.call())


func _do_what_is_late(delta: float) -> void:
	var i: int = 0
	while i < _late.size():
		_late_times[i] -= delta
		if _late_times[i] > 0.0:
			i += 1
			continue
		var what: Callable = _late[i]
		_late.remove_at(i)
		_late_times.remove_at(i)
		what.call()


## At once if it is the first one of the frame.
func _crumble(what: Callable) -> void:
	if _crumb_frame != Engine.get_process_frames() and _crumbs.is_empty():
		_crumb_frame = Engine.get_process_frames()
		what.call()
	else:
		_crumbs.append(what)
		_crumb_rate = maxi(_crumb_rate, ceili(_crumbs.size() / float(CRUMB_FRAMES)))


func _throw_crumbs() -> void:
	if _crumbs.is_empty() or _crumb_frame == Engine.get_process_frames():
		return
	_crumb_frame = Engine.get_process_frames()
	for i: int in mini(_crumbs.size(), _crumb_rate):
		(_crumbs.pop_front() as Callable).call()
	if _crumbs.is_empty():
		_crumb_rate = CRUMBS_A_FRAME


## On the floor below, or there if there is none.
func _under(at: Vector3) -> Vector3:
	var under: float = remains.floor_under(at)
	return Vector3(at.x, under, at.z) if under > Remains.NO_FLOOR else at


## Metal that tears.
func _grind(at: Vector3, aim: Vector3, size: float) -> void:
	_sparks(at, aim, size, GRIND)


func _sparks(at: Vector3, aim: Vector3, size: float, color: Color) -> void:
	(explosions.next() as Explosion).play_sparks(at, aim, size, color, 1.0 if _may_shine(false) else DIM)


func _ring(at: Vector3, facing: Vector3, radius: float, color: Color, duration: float) -> void:
	if facing.length() > 0.01:
		(shockwaves.next() as Shockwave).play_ring(at, facing.normalized(), radius, color, duration)


func _light(at: Vector3, color: Color, energy: float, reach: float, duration: float) -> void:
	(lights.next() as BlastLight).play(at, color, energy * (1.0 if _may_shine() else DIM), reach, duration)


## The sparks do not count as a flash for what comes after them: they are small.
func _may_shine(counts: bool = true, is_great: bool = false) -> bool:
	if _shine_rest > SHINE_REST - SHINE_SPAN:
		return true
	if (_shine_rest > 0.0 and not is_great) or _shines.size() >= MOST_SHINES:
		return false
	if counts:
		_shine_rest = SHINE_REST
		_shines.append(1.0)
	return true


## Bolts from a point to the floor around it.
func _strike_around(at: Vector3, count: int, reach: float) -> void:
	if Settings.data.reduce_flashes:
		return
	var start: float = randf_range(-PI, PI)
	for i: int in count:
		var angle: float = start + TAU * (i + randf_range(-0.3, 0.3)) / count
		var to: Vector3 = at + Vector3(cos(angle), 0.0, sin(angle)) * reach * randf_range(0.45, 1.0)
		to.y = 0.05
		(bolts.next() as Lightning).play(at, to, CYAN if i % 2 == 0 else VIOLET, 0.05, randf_range(0.2, 0.45))


func _add_arcs(delta: float) -> void:
	if vortex.model.load_ratio() < ARC_LOAD or Settings.data.reduce_flashes:
		return
	_arc_time -= delta
	if _arc_time > 0.0:
		return
	_arc_time = ARC_SECONDS * randf_range(0.5, 1.5) * (1.0 - 0.3 * vortex.model.overload_progress())
	var orbiting: Array[Debris] = Debris.active.filter(
			func(piece: Debris) -> bool: return piece.state == Debris.State.ORBITING)
	if not orbiting.is_empty():
		var piece: Debris = orbiting.pick_random()
		(bolts.next() as Lightning).play(black_hole.center(),
				piece.get_global_transform_interpolated().origin, VIOLET, 0.018, 0.12)


func _add_tether() -> void:
	var line: CylinderMesh = CylinderMesh.new()
	line.top_radius = 0.035
	line.bottom_radius = 0.012
	line.height = 1.0
	line.radial_segments = 6
	line.rings = 0
	line.cap_top = false
	line.cap_bottom = false
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.material = light
	_tether = MeshInstance3D.new()
	_tether.mesh = line
	_tether.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tether.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tether.hide()
	add_child(_tether)


## From the glove to the edge of the hole.
func _stretch_tether() -> void:
	var from: Vector3 = player.glove_position()
	var way: Vector3 = black_hole.center() - from
	var length: float = way.length() - black_hole.shadow_radius()
	_tether.visible = player.has_glove and player.intent.absorb and vortex.can_absorb() \
			and black_hole.shadow_radius() > 0.05 and length > 0.1 and _death_time < 0.0
	if not _tether.visible:
		return
	way = way.normalized()
	var side: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	_tether.global_transform = Transform3D(Basis(side, way * length, side.cross(way)), from + way * length / 2.0)
	((_tether.mesh as CylinderMesh).material as StandardMaterial3D).albedo_color = Color(player.glove_color(), 0.75)


func _flash_screen(amount: float) -> void:
	if Settings.data.reduce_flashes:
		return
	_flash.color = Color(0.82, 0.85, 1.0, maxf(amount, _flash.color.a if _flash.visible else 0.0))
	_flash.show()


func _fade_hurt_edge(delta: float) -> void:
	_hurt_time = minf(_hurt_time + delta, PlayerModel.BURN_SECONDS)
	var strength: float = PlayerModel.burn_at(_hurt_time) * HURT_EDGE
	if Settings.data.reduce_flashes:
		strength = PlayerModel.burn_at(_hurt_time) * HURT_EDGE_REDUCED * minf(_hurt_time / HURT_EDGE_RISE, 1.0)
	_hurt_edge.visible = strength > 0.0
	var material: ShaderMaterial = _hurt_edge.material
	material.set_shader_parameter(&"strength", strength)
	material.set_shader_parameter(&"reach",
			HURT_EDGE_REACH_REDUCED if Settings.data.reduce_flashes else HURT_EDGE_REACH)


## 1 next to the player, and almost nothing across the place.
func _nearness(at: Vector3) -> float:
	return clampf(1.0 - at.distance_to(player.global_position) / 35.0, 0.15, 1.0)


func _clear() -> void:
	for pool: EffectPool in _pools():
		pool.stop()
	black_hole.reset()
	_sweep()


## Takes away all that has been left on the floor, and what was still to come.
func _sweep() -> void:
	_late.clear()
	_late_times.clear()
	_crumbs.clear()
	_crumb_frame = -1
	_put_ember_out()
	wreckage.clear()
	remains.clear()
	falling.clear()


func _add_flash() -> void:
	# Above the game and below the interface.
	var canvas: CanvasLayer = CanvasLayer.new()
	canvas.layer = 0
	add_child(canvas)
	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.hide()
	canvas.add_child(_flash)
	_hurt_edge = ColorRect.new()
	_hurt_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var red: ShaderMaterial = ShaderMaterial.new()
	red.shader = preload("res://src/vfx/hurt_edge.gdshader")
	_hurt_edge.material = red
	_hurt_edge.hide()
	canvas.add_child(_hurt_edge)


## Draws every kind of effect, of enemy and of shot in front of the camera.
## The one of the last circles of the story: here, only so that it is ready.
static func _light_outside() -> MeshInstance3D:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = Marks.LIGHT_OUTSIDE
	var quad: QuadMesh = QuadMesh.new()
	quad.material = material
	var light: MeshInstance3D = MeshInstance3D.new()
	light.mesh = quad
	return light


func _start_warm_up() -> void:
	var cover: WarmUpCover = WarmUpCover.new()
	# Above it all.
	cover.layer = 2
	cover.ended.connect(_end_warm_up)
	cover.gone.connect(uncovered.emit)
	add_child(cover)
	var at: Vector3 = player.global_position + Vector3(0, 2, -6)
	for bends: bool in [true, false] as Array[bool]:
		(shockwaves.next() as Shockwave).play_blast(at, 1.0, CYAN, 9.0, bends)
	(explosions.next() as Explosion).play_blast(at, 1.0, CYAN, VIOLET)
	(shot_bursts.next() as Explosion).play_shatter(at, Vector3.UP, 1.0, CYAN)
	remains.throw_metal(at, Vector3.UP, 2.0, 4, 4, 1.0)
	remains.throw_oil(at, Vector3.UP, 2.0, 4)
	remains.throw_cables(at, Vector3.UP, 2.0, 4)
	remains.blow_smoke(at, Vector3.ZERO, 4, 0.5, 9.0)
	remains.burn(at, Vector3.BACK, 1.0)
	(bolts.next() as Lightning).play(at, at + Vector3.RIGHT, CYAN)
	(trails.next() as Trail).show()
	_light(at, CYAN, 1.0, 5.0, 9.0)
	black_hole.warm_up()
	player.show_hurt(at)
	_hurt_edge.show()
	_tether.position = at
	_tether.show()
	var zone: StrikeZone = StrikeZone.new()
	var mark: GoalMark = GoalMark.new()
	var thread: LightThread = LightThread.new()
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = ThingPointer.make_ring()
	var nexo: NexoModel = NexoModel.new()
	nexo.position = at
	# It may be a long time until it points at something, or carries it.
	nexo.pointer.show()
	nexo.cord.show()
	var dummies: Array[Node3D] = [Projectile.create(at, Vector3.FORWARD, vortex), zone, mark,
			_light_outside(), thread, ring, nexo]
	var enemies: Array[Enemy] = [Drone.new(), Walker.new(), Guardian.new(), Escort.new(), Hunter.new(),
			Sniper.new(), Miniboss.new()]
	# What the special waves draw: the halos of a blackout, and a piece of the rain on its own.
	for mesh: Mesh in [WaveEvents.beacon_mesh(), Debris.variant_mesh(WaveEvents.variant_of(Debris.Kind.CARGO))] as Array[Mesh]:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = mesh
		part.position = at + Vector3.FORWARD * 3.0
		dummies.append(part)
	for enemy: Enemy in enemies:
		enemy.player = player
		enemy.position = at + Vector3.FORWARD * 6.0
		# These must not roll the dice while loading: the story would change.
		if enemy is Escort or enemy is Miniboss:
			enemy.warning = Enemy.GENTLE_WARNING
		dummies.append(enemy)
	for dummy: Node3D in dummies:
		dummy.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(dummy)
		_dummies.append(dummy)
	ring.global_position = at + Vector3.FORWARD * 6.0
	thread.stretch(at, at + Vector3.LEFT, 1.0)
	zone.aim(at * Vector3(1.0, 0.0, 1.0), 1.0, 9.0, 0.0)
	mark.present(at + Vector3.FORWARD * 6.0, 1.0)
	enemies[0].show_warning(at)
	for enemy: Enemy in enemies.slice(3):
		enemy.show_warning(at)
	wreckage.throw(&"sentinel_tank", Transform3D(Basis.IDENTITY, at), Vector3.ZERO)
	wreckage.lay(&"sentinel_body", Transform3D(Basis.IDENTITY, at))
	wreckage.throw(&"miniboss_tank", Transform3D(Basis.IDENTITY, at), Vector3.ZERO)
	wreckage.lay(&"miniboss_body", Transform3D(Basis.IDENTITY, at))
	wreckage.throw(&"guardian_pack_l", Transform3D(Basis.IDENTITY, at), Vector3.ZERO)
	wreckage.lay(&"guardian_plate_l", Transform3D(Basis.IDENTITY, at))
	_ember.position = at
	_ember.show()


func _end_warm_up() -> void:
	is_warm = true
	for dummy: Node in _dummies:
		dummy.queue_free()
	_dummies.clear()
	_clear()
