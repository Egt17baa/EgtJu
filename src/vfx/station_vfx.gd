class_name StationVfx
extends Node3D
## What the living station is seen to do: the arcs of the reactor, the supply of the cargo deck, the weight of the hangar,
## the repair of the plaza, the pulse of the beach, and the wave of light with which a generator starts and stops. It
## only listens to Station. Everything exists from the start, and is drawn once behind the loading screen.
## Nothing of it is red.

const CYAN: Color = Color(0.25, 0.85, 1.0)
const PALE: Color = Color(0.7, 0.92, 1.0)
## Of a machine that lets go.
const DIM: Color = Color(0.35, 0.55, 0.8)
const ARCS: int = 3
const SPARKS: int = 3
const WAVES: int = 2
const DROPS: int = 6
## The wave of light: how far, how high and how long it goes on.
const START_WAVE: Vector3 = Vector3(38.0, 7.0, 1.7)
const STOP_WAVE: Vector3 = Vector3(20.0, 3.5, 1.3)
const START_POWER: float = 0.6
const STOP_POWER: float = 0.7
const PULSE_HEIGHT: float = 1.7
const PULSE_SECONDS: float = 0.75
## Real light: only in High.
const START_LIGHT: Vector3 = Vector3(9.0, 22.0, 1.2)
const ARC_LIGHT: Vector3 = Vector3(4.0, 7.0, 0.3)

var station: Station
var session: GameSession
var vfx: VfxDirector
var arcs: EffectPool
var sparks: EffectPool
var waves: EffectPool
var drops: EffectPool
var motes: StationMotes = StationMotes.new()
var weight: StationWeight = StationWeight.new()

var _light: BlastLight = BlastLight.new()
## Until everything has been drawn once.
var _is_warm: bool = false
var _sample: Generator


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arcs = EffectPool.new(self, ARCS, func() -> Effect: return StationArc.new())
	sparks = EffectPool.new(self, SPARKS, func() -> Effect: return Explosion.new())
	waves = EffectPool.new(self, WAVES, func() -> Effect: return StationWave.new())
	drops = EffectPool.new(self, DROPS, func() -> Effect: return StationDrop.new())
	for part: Node3D in [motes, weight, _light] as Array[Node3D]:
		add_child(part)
	station.grid.started.connect(func(_place: StringName) -> void: _start())
	station.grid.stopped.connect(func(_place: StringName) -> void: _stop())
	station.arc_struck.connect(_on_arc_struck)
	station.pulsed.connect(_on_pulsed)
	station.delivered.connect(_on_delivered)
	session.restarted.connect(clear)
	session.place_changed.connect(clear)
	_draw_once()


func _process(delta: float) -> void:
	if not _is_warm:
		if not vfx.is_warm:
			return
		_is_warm = true
		_sample.queue_free()
		clear()
	var works: bool = station.is_on and not session.is_over
	motes.flow(station.is_mending(), _mouth(), session.player.get_global_transform_interpolated().origin + Vector3.UP * 0.9, delta)
	weight.press(works and station.system() == &"weight", session.enemies, delta)


## Nothing of it is left.
func clear() -> void:
	if not _is_warm:
		return
	for pool: EffectPool in [arcs, sparks, waves, drops] as Array[EffectPool]:
		pool.stop()
	_light.stop()
	motes.stop()
	weight.stop()


## The place wakes up, from its machine outwards.
func _start() -> void:
	(waves.next() as StationWave).play(station.generator.global_position, START_WAVE.x, START_WAVE.y, CYAN, START_WAVE.z, START_POWER)
	_shine(_mouth() + Vector3.UP, START_LIGHT)


## And goes back to as it always is.
func _stop() -> void:
	(waves.next() as StationWave).play(station.generator.global_position, STOP_WAVE.x, STOP_WAVE.y, DIM, STOP_WAVE.z, STOP_POWER, true)


func _on_arc_struck(_from: Vector3, to: Vector3) -> void:
	var from: Vector3 = _mouth()
	(arcs.next() as StationArc).play(from, to)
	(sparks.next() as Explosion).play_sparks(to, to.direction_to(from) + Vector3.UP * 0.4, 0.7, PALE)
	_shine(to, ARC_LIGHT)


func _on_pulsed(at: Vector3, radius: float) -> void:
	(waves.next() as StationWave).play(at, radius, PULSE_HEIGHT, PALE, PULSE_SECONDS)


func _on_delivered(at: Vector3) -> void:
	var height: float = Place.below_ceiling(session.arena, at, Station.SUPPLY_HEIGHT).y - at.y
	(drops.next() as StationDrop).play(at, height, session.player.get_gravity().length())


## how: energy, reach and seconds.
func _shine(at: Vector3, how: Vector3) -> void:
	if Settings.data.quality == SettingsData.Quality.HIGH:
		_light.play(at, CYAN, how.x, how.y, how.z)


## Where everything comes out of the machine.
func _mouth() -> Vector3:
	return station.generator.global_transform * (Generator.MOUTH + Generator.OUT * 0.25)


## Behind the loading screen, as VfxDirector does with the rest: the first time that a shader is drawn takes long.
func _draw_once() -> void:
	var at: Vector3 = session.player.global_position + Vector3(0.0, 2.0, -6.0)
	_sample = Generator.new()
	_sample.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_sample)
	_sample.present(at + Vector3.DOWN * 2.0, at + Vector3.BACK)
	_sample.show_state(1.0, true, Generator.MOST_RESTORED)
	(arcs.next() as StationArc).play(at, at + Vector3.RIGHT)
	(waves.next() as StationWave).play(at + Vector3.DOWN, 1.0, 1.0, CYAN, 9.0)
	(drops.next() as StationDrop).play(at + Vector3.DOWN, 1.0, 0.1)
	(sparks.next() as Explosion).play_sparks(at, Vector3.UP, 1.0, PALE)
	# They stay as they are until it ends, however long the first frames take.
	for pool: EffectPool in [arcs, sparks, waves, drops] as Array[EffectPool]:
		for effect: Effect in pool.items:
			effect.set_process(false)
	motes.flow(true, at, at + Vector3.LEFT, 1.0)
	weight.show()
	weight.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, at))
	weight.multimesh.visible_instance_count = 1
