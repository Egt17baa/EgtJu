class_name ErrandSounds
extends Node3D
## What goes on for as long as a step of the story is walked: the pull of the line, the load
## that scrapes the floor and the bees. Somebody talks over all of it, so it stays below them.

## At their loudest, in dB.
const STRAIN_DB: float = -20.0
const DRAG_DB: float = -21.0
const SWARM_DB: float = -22.0
## Of the bees that still wait in the nearest bed.
const BED_DB: float = -30.0
## Speed of each one, from its least to its most.
const STRAIN_PITCH: Vector2 = Vector2(0.8, 1.2)
const DRAG_PITCH: Vector2 = Vector2(0.72, 1.05)
const SWARM_PITCH: Vector2 = Vector2(1.06, 0.98)
## With this many bees there is no more to be heard.
const WHOLE_SWARM: float = 200.0
const LEAST_SWARM: float = 0.45
## From this close they are at their loudest, in metres to the camera.
const DRAG_NEAR: float = 6.0
const BEES_NEAR: float = 4.0
## How fast they come and go, per second.
const RATE: Vector2 = Vector2(5.0, 4.0)
## Under this it is over.
const LEAST: float = 0.004


## One sound that goes on.
class Loop:
	var kind: StringName
	var player: Node
	var volume_db: float
	## From 0 to 1.
	var level: float = 0.0


var campaign: CampaignDirector

var _strain: Loop
var _drag: Loop
var _swarm: Loop
var _bed: Loop


func _ready() -> void:
	var flat: AudioStreamPlayer = AudioStreamPlayer.new()
	flat.bus = AudioMix.EFFECTS
	_strain = _add_loop(&"strain", flat, STRAIN_DB)
	_drag = _add_loop(&"drag", _create_near(DRAG_NEAR, DRAG_DB), DRAG_DB)
	_swarm = _add_loop(&"bees", _create_near(BEES_NEAR, SWARM_DB), SWARM_DB)
	_bed = _add_loop(&"bees", _create_near(BEES_NEAR, BED_DB), BED_DB)


func _process(delta: float) -> void:
	var tether: Tether = campaign.errands[&"tether"]
	var pull: float = maxf(tether.strain(), 0.6 * maxf((campaign.errands[&"hover"] as Hover).hum(), (campaign.errands[&"ride"] as Ride).hum()))
	_sound(_strain, sqrt(pull), lerpf(STRAIN_PITCH.x, STRAIN_PITCH.y, pull), delta)
	var tow: Tow = campaign.errands[&"tow"]
	var pace: float = tow.scraping()
	if pace > 0.0:
		(_drag.player as Node3D).global_position = tow.load_place()
	_sound(_drag, sqrt(pace), lerpf(DRAG_PITCH.x, DRAG_PITCH.y, pace), delta)
	_sound_bees(campaign.errands[&"swarm"] as Bees, delta)


func stop_all() -> void:
	for loop: Loop in [_strain, _drag, _swarm, _bed] as Array[Loop]:
		loop.level = 0.0
		loop.player.call(&"stop")


func _sound_bees(bees: Bees, delta: float) -> void:
	var cloud: BeeCloud = bees.swarm()
	var amount: float = 0.0
	if cloud != null and not cloud.is_inside():
		amount = clampf(cloud.count() / WHOLE_SWARM, 0.0, 1.0)
		(_swarm.player as Node3D).global_position = cloud.center()
	_sound(_swarm, lerpf(LEAST_SWARM, 1.0, amount) if amount > 0.0 else 0.0, lerpf(SWARM_PITCH.x, SWARM_PITCH.y, amount), delta)
	var bed: Vector3 = bees.nearest_bed()
	var at: Vector3 = (_bed.player as Node3D).global_position
	var is_other: bool = bed.is_finite() and not bed.is_equal_approx(at)
	if is_other and _bed.level < 0.05:
		(_bed.player as Node3D).global_position = bed
		is_other = false
	# It goes quiet before it moves to another one.
	_sound(_bed, 1.0 if bed.is_finite() and not is_other else 0.0, SWARM_PITCH.x, delta)


## Towards how much of it there is.
func _sound(loop: Loop, wanted: float, pitch: float, delta: float) -> void:
	loop.level = lerpf(loop.level, wanted, 1.0 - exp(-(RATE.x if wanted > loop.level else RATE.y) * delta))
	var is_playing: bool = loop.player.get(&"playing")
	if loop.level < LEAST and wanted <= 0.0:
		if is_playing:
			loop.player.call(&"stop")
		return
	if not is_playing:
		var stream: AudioStreamWAV = SoundBank.sound(loop.kind)
		if stream == null:
			return
		loop.player.set(&"stream", stream)
		loop.player.set(&"volume_db", AudioMix.SILENCE_DB)
		loop.player.call(&"play")
	AudioMix.set_volume(loop.player, loop.volume_db + linear_to_db(maxf(loop.level, 0.001)))
	loop.player.set(&"pitch_scale", pitch * AudioDirector.tempo())


func _add_loop(kind: StringName, player: Node, volume_db: float) -> Loop:
	var loop: Loop = Loop.new()
	loop.kind = kind
	loop.player = player
	loop.volume_db = volume_db
	add_child(player)
	return loop


## One that never gets louder than that, however close.
static func _create_near(reach: float, volume_db: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioDirector.create_voice()
	player.unit_size = reach
	player.max_db = volume_db
	player.panning_strength = 0.6
	return player
