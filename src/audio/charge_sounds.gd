class_name ChargeSounds
extends Node3D
## The vortex while it takes scrap and holds it. It is heard for hours, so it only breathes: a bed that grows
## with the load, a single swell for all that comes in, however many pieces they are, and a warm pulse that
## hurries when it is about to burst, along with what is seen and felt in the hand. There are three characters.

enum Character { AIR, GLASS, MAGNET }

## The one of the game: change it here to have another.
const CHARACTER: Character = Character.GLASS
## Of each character: the end of the name of its sounds, the volume of its bed, of its swell and of its warning
## in dB, how much its pitch rises until it is full, and how much louder its warning gets in a fight, in dB. What has
## notes hardly moves, to stay with the music.
const ABOUT: Dictionary[Character, Array] = {
	Character.AIR: ["air", -26.5, -23.5, -28.7, 1.25, 19.5],
	Character.GLASS: ["glass", -30.0, -26.5, -35.5, 1.0, 15.0],
	Character.MAGNET: ["magnet", -29.0, -26.0, -33.3, 1.03, 15.5],
}
## How fast the bed comes and goes, per second, and the swell.
const BED_RATE: Vector2 = Vector2(2.4, 1.7)
const SWELL_RATE: Vector2 = Vector2(7.0, 2.2)
## The pieces that have come in lately are forgotten at so many times per second.
const FORGET: float = 1.6
## How many of them make most of the swell.
const FEW: float = 1.8
## Of the load that is held without taking more, how much of the bed is heard.
const HELD: float = 0.35
## And how much of it is left once it warns, to leave the pulse some room.
const ASIDE: float = 0.5
## Between two pulses, at the beginning and at the end, and how much they rise.
const WARNING_SECONDS: Vector2 = Vector2(0.62, 0.36)
const WARNING_PITCH: float = 1.06
## With nothing around, the warning is as soft as the rest. In a fight it has to come through, so it follows how
## loud the effects, the blows and the shots are: from which level on, in dB, and up to which one.
const AROUND_DB: Vector2 = Vector2(-20.0, -12.0)
## How fast it notices, per second, and forgets.
const AROUND_RATE: Vector2 = Vector2(8.0, 0.8)
## No two are the same: in pitch and in dB.
const SPREAD: Vector2 = Vector2(0.012, 1.0)
const LEAST_DB: float = -60.0

var character: Character = CHARACTER
var session: GameSession
var player: Player
var vortex: Vortex

var _bed: AudioStreamPlayer = AudioStreamPlayer.new()
var _swell: AudioStreamPlayer = AudioStreamPlayer.new()
## No other sound can take it.
var _pulse: AudioStreamPlayer3D = AudioDirector.create_voice()
var _bed_level: float = 0.0
var _swell_level: float = 0.0
var _lately: float = 0.0
var _wait: float = 0.0
## How loud the effects are lately, in dB.
var _around: float = AudioMix.SILENCE_DB


func _ready() -> void:
	for loop: AudioStreamPlayer in [_bed, _swell] as Array[AudioStreamPlayer]:
		loop.bus = AudioMix.EFFECTS
		loop.volume_db = AudioMix.SILENCE_DB
		add_child(loop)
	_pulse.bus = AudioMix.PULSE
	add_child(_pulse)
	vortex.absorbed.connect(func(_piece: Debris) -> void: _lately += 1.0)


func _process(delta: float) -> void:
	var about: Array = ABOUT[character]
	var load_ratio: float = minf(vortex.model.load_ratio(), 1.2)
	var is_taking: bool = player.intent.absorb and vortex.can_take and not session.is_over
	_lately *= exp(-FORGET * delta)
	var room: float = ASIDE if load_ratio > 1.0 else 1.0
	_bed_level = _go(_bed_level, room * (0.45 + 0.55 * load_ratio if is_taking else load_ratio * HELD), BED_RATE, delta)
	_swell_level = _go(_swell_level, swell_of(_lately), SWELL_RATE, delta)
	var pitch: float = lerpf(1.0, about[4], load_ratio / 1.2) * AudioDirector.tempo()
	_sound(_bed, StringName("bed_" + (about[0] as String)), (about[1] as float) + _db(_bed_level), pitch)
	_sound(_swell, StringName("swell_" + (about[0] as String)), (about[2] as float) + _db(_swell_level), pitch)
	_around = _go(_around, AudioMix.loudness([AudioMix.EFFECTS, AudioMix.BLOWS, AudioMix.SHOTS]), AROUND_RATE, RealTime.of(delta))
	_warn(about, delta)


func stop_all() -> void:
	_pulse.stop()
	_bed_level = 0.0
	_swell_level = 0.0
	_lately = 0.0
	_wait = 0.0


## How much of what the warning can rise is needed with that around, from 0 to 1.
static func over(around_db: float) -> float:
	return smoothstep(AROUND_DB.x, AROUND_DB.y, around_db)


## From 0 to 1, from how many pieces have come in lately: the second one adds less than the first.
static func swell_of(pieces: float) -> float:
	return 1.0 - exp(-pieces / FEW)


static func _db(level: float) -> float:
	return linear_to_db(maxf(level, 0.001))


static func _go(from: float, to: float, rate: Vector2, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-(rate.x if to > from else rate.y) * delta))


func _sound(loop: AudioStreamPlayer, kind: StringName, volume_db: float, pitch: float) -> void:
	var stream: AudioStreamWAV = SoundBank.sound(kind)
	if stream == null:
		return
	if volume_db <= LEAST_DB:
		if loop.playing:
			loop.stop()
		return
	if not loop.playing or loop.stream != stream:
		loop.stream = stream
		loop.volume_db = AudioMix.SILENCE_DB
		loop.play(randf() * stream.get_length())
	AudioMix.set_volume(loop, volume_db)
	loop.pitch_scale = pitch


func _warn(about: Array, delta: float) -> void:
	if vortex.model.load_ratio() <= 1.0 or session.is_over:
		_wait = 0.0
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var progress: float = vortex.model.overload_progress()
	_wait = lerpf(WARNING_SECONDS.x, WARNING_SECONDS.y, progress)
	_pulse.stream = SoundBank.sound(StringName("warn_" + (about[0] as String)))
	if _pulse.stream == null:
		return
	_pulse.global_position = vortex.global_position
	_pulse.volume_db = (about[3] as float) + (about[5] as float) * over(_around) - randf() * SPREAD.y
	_pulse.pitch_scale = lerpf(1.0, WARNING_PITCH, progress) * randf_range(1.0 - SPREAD.x, 1.0 + SPREAD.x) * AudioDirector.tempo()
	_pulse.play()
