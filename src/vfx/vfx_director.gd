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

const EXPLOSIONS: int = 10
const SHOCKWAVES: int = 10
const BOLTS: int = 16
const TRAILS: int = 8
const LIGHTS: int = 4
## Of the enemy shots, apart: a volley must not put out what the player does.
const SHOT_BURSTS: int = 12
const SCORCHES: int = 14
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
const DEATH_SLOW_SCALE: float = 0.35
const DEATH_SLOW_SECONDS: float = 0.7
## Moment of the player's end when the hole collapses, in real seconds.
const COLLAPSE_SECONDS: float = 0.62
const FLASH_FADE: float = 3.2
## How white the whole screen turns: a veil. The rooms are bright, and the punch comes from
## the blast, which only takes a part of it.
const FLASH_LARGE: float = 0.22
const FLASH_SMALL: float = 0.1
## After a big burst, the next one is dimmer for this many real seconds.
const BURST_REST: float = 1.0
const REPEATED_LIGHT: float = 0.15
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
var scorches: EffectPool
var haptics: Haptics = Haptics.new()
var wreckage: Wreckage = Wreckage.new()

## Until the next big burst can shine as much.
var _burst_rest: float = 0.0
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
	scorches = EffectPool.new(self, SCORCHES, func() -> Effect: return Scorch.new())
	add_child(wreckage)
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
	session.enemy_killed.connect(_on_enemy_killed)
	session.player_hurt.connect(_on_player_hurt)
	session.game_over.connect(_on_game_over)
	session.restarted.connect(_on_restarted)
	session.blasted.connect(_on_blasted)
	session.struck.connect(_on_struck)
	session.scraped.connect(_on_scraped)
	session.multi_killed.connect(_on_multi_killed)
	session.place_changed.connect(_apply_settings)
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	_start_warm_up()


func _process(delta: float) -> void:
	var real: float = delta / Engine.time_scale
	shake.least = session.rumble
	if not is_warm:
		return
	if _flash.visible:
		_flash.color.a -= FLASH_FADE * real
		_flash.visible = _flash.color.a > 0.0
	_burst_rest = maxf(_burst_rest - real, 0.0)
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
	black_hole.apply_quality(quality)
	black_hole.is_soft = reduced
	Shockwave.distorts = not is_low
	Shockwave.soft = reduced
	Explosion.few_particles = is_low
	Explosion.soft_flash = reduced
	BlastLight.soft = reduced
	Wreckage.few_pieces = is_low
	shake.strength = 0.0 if reduced else 1.0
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
	var color: Color = _tint(piece)
	var weight: float = piece.mass_value / Debris.MASSES[Debris.Kind.CAR]
	(trails.next() as Trail).play(piece, color, 0.3 + 0.4 * weight)
	var way: Vector3 = piece.linear_velocity.normalized()
	if player.has_glove:
		# The shot comes from the glove.
		_ring(player.glove_position(), way, 0.55, color, 0.22)
		if not Settings.data.reduce_flashes:
			(bolts.next() as Lightning).play(player.glove_position(), piece.global_position, color, 0.03, 0.16)
	_ring(piece.global_position, way, 0.8 + 0.7 * weight, color, 0.25)
	_light(piece.global_position, color, 3.0, 6.0, 0.18)
	shake.add(0.16 + 0.14 * weight)
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


func _on_impacted(piece: Debris, target: Node3D, at: Vector3) -> void:
	var color: Color = _tint(piece)
	var weight: float = piece.mass_value / Debris.MASSES[Debris.Kind.CAR]
	var back: Vector3 = at.direction_to(vortex.global_position)
	_sparks(at, back * 0.7 + Vector3.UP * 0.4, 0.7 + 0.5 * weight, color)
	_light(at, color, 5.0, 8.0, 0.25)
	_ring(at, back, 1.6 + 1.6 * weight, color, 0.38)
	shake.add((0.2 + 0.25 * weight) * _nearness(at))
	if Enemy.of(target) != null or weight > 0.5:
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
	# Behind the player, who has to stay in view. One wave only: with a second ring,
	# a third of the screen would flash more than three times in a second.
	_burst(black_hole.center(), 1.3, 15.0, ORCHID, VIOLET, FLASH_LARGE)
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
	(scorches.next() as Scorch).play(at, shot.normal, 0.7 * shot.weight)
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
	else:
		enemy.died.connect(_on_enemy_died)
	if enemy is Walker:
		(enemy as Walker).shield_lost.connect(_on_shield_lost.bind(enemy))


func _on_enemy_died(enemy: Enemy, _at: Vector3) -> void:
	wreckage.break_up(enemy.wreck_parts(), enemy.wreck_transform(), enemy.last_push.normalized())


func _on_shield_lost(part: StringName, from: Transform3D, enemy: Enemy) -> void:
	wreckage.throw(part, from, enemy.last_push.normalized() * 0.6)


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


## Red, as every mark that an attack leaves.
func _on_struck(at: Vector3, radius: float) -> void:
	_sparks(at + Vector3.UP * 0.3, Vector3.UP, 1.0 + radius * 0.25, Projectile.COLOR)
	(shockwaves.next() as Shockwave).play_blast(at + Vector3.UP * 0.1, radius * 1.15, Projectile.COLOR, 0.4, false)
	(scorches.next() as Scorch).play(at, Vector3.UP, radius * STRIKE_SCORCH)
	_light(at + Vector3.UP, Projectile.COLOR, 6.0, radius * 3.0, 0.35)
	shake.add(0.5 * _nearness(at))


## Few and yellow, as metal against metal.
func _on_scraped(at: Vector3, way: Vector3) -> void:
	_sparks(at, Vector3.UP * 0.4 - way * 0.6, 0.5, ARMOR_SPARKS)


func _on_multi_killed(_count: int, at: Vector3) -> void:
	_ring(at, Vector3.UP, 7.0, CYAN, 0.5)
	shake.add(0.4)
	if not session.is_over and not warp.is_active():
		warp.slow(STROKE_SLOW_SCALE, STROKE_SLOW_SECONDS)


func _on_guardian_staggered(at: Vector3) -> void:
	_burst(at, 1.6, 9.0, CYAN, PALE, 0.0)
	_strike_around(at, 6, 7.0)
	shake.add(0.8)
	warp.slow(STROKE_SLOW_SCALE, STROKE_SLOW_SECONDS)


func _on_phase_changed(_phase: int, guardian: Guardian) -> void:
	var at: Vector3 = guardian.aim_node().global_position
	_burst(at, 2.0, 14.0, CYAN, PALE, FLASH_SMALL)
	_strike_around(at, 8, 9.0)
	shake.add(1.0)
	warp.slow(SLOW_SCALE, SLOW_SECONDS)


func _on_enemy_damaged(_enemy: Enemy, at: Vector3) -> void:
	_sparks(at, Vector3.ZERO, 0.8, PALE)


## Few and yellow, as of a grinder, and thrown back at who launched: nothing of the pale
## burst of a hit that counts.
func _on_deflected(_enemy: Enemy, at: Vector3) -> void:
	_sparks(at, at.direction_to(vortex.global_position) + Vector3.UP * 0.6, 0.45, ARMOR_SPARKS)


func _on_enemy_killed(at: Vector3, _gained: int, last_of_wave: bool) -> void:
	if last_of_wave:
		_burst(at, 2.6, 13.0, CYAN, VIOLET, FLASH_SMALL)
		_strike_around(at, 6, 8.0)
		shake.add(0.75)
		if not session.is_over:
			warp.slow(SLOW_SCALE, SLOW_SECONDS)
	else:
		_blast(at, 1.7, 6.0, CYAN, VIOLET, false)
		_light(at, CYAN, 4.0, 9.0, 0.4)
		_strike_around(at, 3, 5.0)
		shake.add(0.5 * _nearness(at) + 0.1)


## The upgrade that hurts whoever is near a hit.
func _on_blasted(at: Vector3, radius: float) -> void:
	_ring(at, Vector3.UP, radius, ORCHID, 0.35)


func _on_player_hurt(_amount: float) -> void:
	shake.add(0.6)
	shake.kick(session.hurt_from - player.vortex_center())
	player.show_hurt(session.hurt_from)
	# The burst of the vortex is slow enough by itself.
	if session.hurt_cause != GameSession.HurtCause.OVERLOAD and not Settings.data.reduce_flashes \
			and not session.is_over and not warp.is_active():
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
	_hurt_time = PlayerModel.BURN_SECONDS
	_hurt_edge.hide()
	# The first game starts during the warm-up, which has to be seen whole.
	if is_warm:
		_clear()


func _tint(piece: Debris) -> Color:
	return Debris.COLORS[piece.kind]


func _pools() -> Array[EffectPool]:
	return [explosions, shockwaves, bolts, trails, lights, shot_bursts, scorches]


## Everything that a destroyed thing gives off, layer by layer.
func _blast(at: Vector3, size: float, wave: float, color: Color, late_color: Color, bends: bool) -> void:
	(explosions.next() as Explosion).play_blast(at, size, color, late_color)
	(shockwaves.next() as Shockwave).play_blast(at, wave, color, 0.5 + wave * 0.03, bends)


## One of the great moments: it lights the whole room up and whitens the view, both at
## most once a second. Its ball and its wave are always whole.
func _burst(at: Vector3, size: float, wave: float, color: Color, late_color: Color, veil: float) -> void:
	_blast(at, size, wave, color, late_color, true)
	var is_first: bool = _burst_rest <= 0.0
	_light(at, color, 9.0 * (1.0 if is_first else REPEATED_LIGHT), 8.0 + size * 5.0, 0.5)
	if is_first:
		_burst_rest = BURST_REST
		if veil > 0.0:
			_flash_screen(veil)


func _sparks(at: Vector3, aim: Vector3, size: float, color: Color) -> void:
	(explosions.next() as Explosion).play_sparks(at, aim, size, color)


func _ring(at: Vector3, facing: Vector3, radius: float, color: Color, duration: float) -> void:
	if facing.length() > 0.01:
		(shockwaves.next() as Shockwave).play_ring(at, facing.normalized(), radius, color, duration)


func _light(at: Vector3, color: Color, energy: float, reach: float, duration: float) -> void:
	(lights.next() as BlastLight).play(at, color, energy, reach, duration)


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
	wreckage.clear()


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
	(scorches.next() as Scorch).play(at, Vector3.BACK, 1.0)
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
	var dummies: Array[Node3D] = [Projectile.create(at, Vector3.FORWARD, vortex), zone, mark,
			_light_outside()]
	var enemies: Array[Enemy] = [Drone.new(), Walker.new(), Guardian.new()]
	for enemy: Enemy in enemies:
		enemy.player = player
		enemy.position = at + Vector3.FORWARD * 6.0
		dummies.append(enemy)
	for dummy: Node3D in dummies:
		dummy.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(dummy)
		_dummies.append(dummy)
	zone.aim(at, 1.0, 9.0, 0.0)
	mark.present(at + Vector3.FORWARD * 6.0, 1.0)
	enemies[0].show_warning(at)
	wreckage.throw(&"tank", Transform3D(Basis.IDENTITY, at), Vector3.ZERO)


func _end_warm_up() -> void:
	is_warm = true
	for dummy: Node in _dummies:
		dummy.queue_free()
	_dummies.clear()
	_clear()
