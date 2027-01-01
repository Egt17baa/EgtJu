class_name BlackHole
extends Node3D
## What is seen of the vortex: the hole with its disc, the threads that fall in, the
## swirl on the floor and its light. It grows with the load. It floats beyond the
## player's shoulder, always to the same side of the crosshair and away from it.

## Radius of the event horizon, in metres, empty and full. The dark part looks
## 2.6 times larger, and the disc up to DISK_OUTER times.
const EMPTY_RADIUS: float = 0.1
const FULL_RADIUS: float = 0.215
const DISK_OUTER: Vector2 = Vector2(3.6, 7.8)
## Half the side of the quad, in radii: the same as in the shader.
const EXTENT: float = 9.0
## From the center of the vortex, as the camera sees it: right, up and ahead.
const PLACE: Vector3 = Vector3(-0.75, 0.25, 1.1)
## Least distance from the line of the aim, downwards.
const AIM_CLEARANCE: float = 1.25
## The disc leans to one side. The camera sees it from a bit above, as an ellipse.
const LEAN: float = 0.34
const TILT: float = 0.03
const GROW_RATE: float = 7.0
const SPARK_COUNT: int = 150
## Of its light, in the room and on the pieces: with a radius of 1 m, calm, and what the overload adds.
const LIGHT: Vector2 = Vector2(16.0, 9.0)
## With the high quality it reaches further, and more of the room is seen in its color.
const HIGH_LIGHT: float = 1.4
const REACH: Vector2 = Vector2(10.0, 13.0)
const HIGH_SPARKS: float = 1.7
## Of the threads that reach the pieces, empty and full.
const STREAM_POWER: Vector2 = Vector2(0.45, 1.0)
## Where they end, in its disc, in radiuses.
const STREAM_END: float = 3.2
## Turns of the floor swirl. It covers much of the screen, so it never spins fast
## enough to flicker: the hole itself shows the overload.
const SWIRL_SPIN: float = 0.9
const REDUCED_SWIRL_SPIN: float = 0.6
## Times a second that it swells when it is about to burst. Three flashes a second are the
## most that anyone should see.
const HEARTBEAT: float = 2.5
## With the camera this close, against a wall, it is smaller: it would fill the screen.
const FAR: float = 4.2
const LEAST_SIZE: float = 0.12
const DEATH_SECONDS: float = 0.75
const DEATH_RADIUS: float = 0.42

var player: Player
var vortex: Vortex
## Fewer flashes: a dim swirl that does not change with the overload.
var is_soft: bool = false

var _is_high: bool = true
## The hole itself: 0 when there is none.
var _presence: float = 0.0
var _pull: float = 0.0
var _load: float = 0.0
var _gulp: float = 0.0
var _time: float = 0.0
## 1 as always, less with the camera near.
var _distance_ratio: float = 1.0
var _spin: float = 0.0
var _swirl_spin: float = 0.0
## Counts up while it swallows the player; negative when it does not.
var _death_time: float = -1.0

var _core: MeshInstance3D
var _core_material: ShaderMaterial
var _threads: MeshInstance3D
var _thread_material: ShaderMaterial = VfxKit.material("inflow")
var _swirl: MeshInstance3D
var _swirl_material: ShaderMaterial = VfxKit.material("accretion")
var _streams: Streams = Streams.new()
var _light: OmniLight3D = OmniLight3D.new()


func _ready() -> void:
	# After the camera has turned.
	process_priority = 110
	_core = VfxKit.instance(VfxKit.quad(), null)
	_core.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	add_child(_core)
	_threads = VfxKit.instance(VfxKit.sparks(SPARK_COUNT), _thread_material)
	_threads.custom_aabb = AABB(Vector3.ONE * -10.0, Vector3.ONE * 20.0)
	add_child(_threads)
	_swirl = VfxKit.instance(VfxKit.plane(), _swirl_material)
	add_child(_swirl)
	add_child(_streams)
	_light.light_color = Color(0.66, 0.24, 1.0)
	add_child(_light)
	apply_quality(SettingsData.Quality.HIGH)
	reset()


func _process(delta: float) -> void:
	var real: float = RealTime.of(delta)
	var smoothing: float = 1.0 - exp(-GROW_RATE * delta)
	var ratio: float = vortex.model.load_ratio()
	var is_pulling: bool = player.intent.absorb and vortex.can_absorb() and _death_time < 0.0
	_pull = lerpf(_pull, 1.0 if is_pulling else 0.0, smoothing)
	_load = lerpf(_load, minf(ratio, 1.3), smoothing)
	_presence = lerpf(_presence, 1.0 if is_pulling or ratio > 0.0 else 0.0, smoothing)
	_gulp = lerpf(_gulp, 0.0, 1.0 - exp(-9.0 * delta))
	_time += delta
	if _death_time >= 0.0:
		_death_time += real
	_update()


## Each piece makes it swell for an instant.
func gulp(mass: float) -> void:
	_gulp = minf(_gulp + 0.12 + mass * 0.012, 0.5)


## Where the hole is seen, which is not exactly the center of the orbits.
func center() -> Vector3:
	return _core.global_position


## Its dark part, in metres.
func shadow_radius() -> float:
	return _radius() * 2.6


func swallow_player() -> void:
	_death_time = 0.0


## Shows all of it until the next reset, so that it gets compiled.
func warm_up() -> void:
	_presence = 1.0
	_pull = 1.0
	_load = 1.0
	_update()
	_streams.warm_up(center() + Vector3(1.5, 0.3, 0.0))
	set_process(false)


func reset() -> void:
	set_process(true)
	_presence = 0.0
	_pull = 0.0
	_load = 0.0
	_gulp = 0.0
	_death_time = -1.0
	_update()
	_streams.clear()


func apply_quality(quality: SettingsData.Quality) -> void:
	_core_material = VfxKit.material("black_hole", "" if quality == SettingsData.Quality.LOW else "DISTORTION")
	_core_material.set_shader_parameter(&"steps", [18, 26, 44][quality])
	_core.material_override = _core_material
	_is_high = quality == SettingsData.Quality.HIGH
	_light.omni_range = REACH.y if _is_high else REACH.x
	var sparks: float = HIGH_SPARKS if _is_high else Explosion.LOW_QUALITY_PARTICLES if quality == SettingsData.Quality.LOW else 1.0
	_threads.mesh = VfxKit.sparks(roundi(SPARK_COUNT * sparks))


func _radius() -> float:
	if _death_time >= 0.0:
		# Swells while it swallows, and then falls into itself.
		var progress: float = _death_time / DEATH_SECONDS
		return DEATH_RADIUS * smoothstep(0.0, 0.6, progress) * smoothstep(1.0, 0.82, progress)
	var size: float = lerpf(EMPTY_RADIUS, FULL_RADIUS, minf(_load, 1.15))
	var heat: float = vortex.model.overload_progress()
	size *= 1.0 + _gulp + heat * (0.25 + 0.08 * sin(_time * TAU * HEARTBEAT))
	return size * _presence * _distance_ratio * lerpf(0.88, 1.0, _pull)


func _update() -> void:
	var heat: float = vortex.model.overload_progress()
	var radius: float = _radius()
	_spin += get_process_delta_time() * (1.0 + 1.2 * _pull + 1.2 * heat)
	_swirl_spin += get_process_delta_time() * (REDUCED_SWIRL_SPIN if is_soft else SWIRL_SPIN + 0.3 * heat)

	# The same turn as the camera on this frame.
	var yaw: float = player.look_yaw - player.intent.pending_look.x
	var pitch: float = clampf(player.look_pitch + player.intent.pending_look.y,
			Player.MIN_PITCH, Player.MAX_PITCH)
	var view: Basis = Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var ahead: Vector3 = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var feet: Vector3 = player.get_global_transform_interpolated().origin
	var middle: Vector3 = feet + Vector3.UP * Player.VORTEX_HEIGHT
	# Looking down, what is ahead of the player rises towards the crosshair.
	var reach: float = PLACE.z * clampf(1.0 + minf(pitch, 0.0) / deg_to_rad(40.0), 0.0, 1.0)
	var at: Vector3 = middle + view.x * PLACE.x + view.y * PLACE.y + ahead * reach
	var above_aim: float = (at - feet - Vector3.UP * CameraRig.HEIGHT).dot(view.y) + AIM_CLEARANCE
	at -= view.y * maxf(above_aim, 0.0)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_distance_ratio = clampf(camera.global_position.distance_to(at) / FAR, LEAST_SIZE, 1.0)
	_core.visible = radius > 0.004
	if _core.visible:
		_core.global_transform = Transform3D(Basis.IDENTITY, at)
		var normal: Vector3 = (Vector3.UP - view.x * LEAN - ahead * TILT).normalized()
		_core_material.set_shader_parameter(&"radius", radius)
		_core_material.set_shader_parameter(&"spin", _spin)
		_core_material.set_shader_parameter(&"heat", heat)
		_core_material.set_shader_parameter(&"charge", minf(_load, 1.0) if _death_time < 0.0 else 1.0)
		_core_material.set_shader_parameter(&"disk_normal", normal)
		_core_material.set_shader_parameter(&"disk_outer", lerpf(DISK_OUTER.x, DISK_OUTER.y, minf(_load, 1.0)))
	_light.global_position = at + Vector3.UP * 0.6 - ahead * 0.4
	_light.light_energy = radius * (LIGHT.x + LIGHT.y * heat) * (HIGH_LIGHT if _is_high and not is_soft else 1.0)
	_light.visible = _core.visible

	if is_processing():
		var power: float = lerpf(STREAM_POWER.x, STREAM_POWER.y, minf(_load, 1.0)) * _presence if _death_time < 0.0 else 0.0
		_streams.follow(at, radius * STREAM_END, power * (0.5 if is_soft else 1.0), get_process_delta_time())
	_threads.visible = _pull > 0.02
	if _threads.visible:
		_threads.global_position = at
		_thread_material.set_shader_parameter(&"phase", _time)
		_thread_material.set_shader_parameter(&"strength", _pull)
	_swirl.visible = _threads.visible
	if _swirl.visible:
		_swirl.scale = Vector3.ONE * vortex.pull_radius
		_swirl.global_position = Vector3(feet.x, 0.03, feet.z)
		var strength: float = _pull * (0.45 + 0.15 * minf(_load, 1.0))
		_swirl_material.set_shader_parameter(&"spin", _swirl_spin)
		_swirl_material.set_shader_parameter(&"strength", strength * (0.4 if is_soft else 1.0))
		_swirl_material.set_shader_parameter(&"heat", 0.0 if is_soft else heat)
