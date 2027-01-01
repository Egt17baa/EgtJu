class_name MachineSounds
extends Node3D
## The machines of each place, where they can be seen: some hum, some knock now and then, and they are heard on
## passing by. The station tells how much each one works. They are the first to go in a blackout, and they stop
## where nothing should be heard.

const MOST: int = 4
## From what is usual to what it was told, in seconds.
const TURN_SECONDS: float = 1.5
## Those of a blackout go before its lamps do, and those of a silence, with the music.
const CUT_SECONDS: float = 0.4
## How fast each one runs, from stopped to the usual, and with all that it can be given.
const PITCH: Vector3 = Vector3(0.6, 1.0, 1.25)
const POWERED_DB: float = 6.0
## Metres where they start to fade, and from where on they are not even played.
const NEAR: float = 3.5
const HEARD: float = 26.0
## A machine is large: what is this close to where it sounds, in metres, is its own body and no wall.
const BODY: float = 3.0
## What each one is: where, its sound, its volume, its pitch and, if it only comes now and then, between how many seconds.
const PLACES: Dictionary[StringName, Dictionary] = {
	&"Dock": {
		&"vent": {"at": Vector3(0, 5.4, 0), "kind": &"mach_fan", "db": -18.0, "pitch": 1.0},
		&"batteries": {"at": Vector3(6.6, 2.0, 6.4), "kind": &"mach_hum", "db": -24.0, "pitch": 1.0},
		&"pipes": {"at": Vector3(-4, 5.4, -6.6), "kind": &"mach_knock", "db": -14.0, "pitch": 1.1, "gap": Vector2(8, 21)},
	},
	&"CargoDeck": {
		&"tanks": {"at": Vector3(-2.8, 1.4, 0.6), "kind": &"mach_pipe", "db": -17.0, "pitch": 1.0},
		&"rails": {"at": Vector3(-7, 11, -2.6), "kind": &"mach_rail", "db": -12.0, "pitch": 0.85, "gap": Vector2(11, 27)},
		&"lock": {"at": Vector3(0, 3.7, -29.4), "kind": &"mach_hum", "db": -20.0, "pitch": 0.75},
		&"pipes": {"at": Vector3(-11.2, 7, 9), "kind": &"mach_knock", "db": -9.0, "pitch": 0.8, "gap": Vector2(9, 24)},
	},
	&"Reactor": {
		&"transformer": {"at": Vector3(20.5, 3, -9), "kind": &"mach_hum", "db": -18.0, "pitch": 0.5},
		&"turbine": {"at": Vector3(-17.1, 2, 8.2), "kind": &"mach_fan", "db": -13.0, "pitch": 1.3},
		&"cooling": {"at": Vector3(17.1, 2, 8.2), "kind": &"mach_pipe", "db": -14.0, "pitch": 0.85},
		&"relays": {"at": Vector3(-19.5, 1.2, -4.5), "kind": &"mach_relay", "db": -11.0, "pitch": 0.9, "gap": Vector2(4, 13)},
	},
	&"Hangar": {
		&"field": {"at": Vector3(0, 4, -35), "kind": &"mach_field", "db": -16.0, "pitch": 1.0},
		&"compressor": {"at": Vector3(-26.4, 2, 5.5), "kind": &"mach_pipe", "db": -15.0, "pitch": 0.75},
		&"transformer": {"at": Vector3(26.4, 2, -5.5), "kind": &"mach_hum", "db": -20.0, "pitch": 0.75},
		&"crane": {"at": Vector3(2, 14.8, -2), "kind": &"mach_rail", "db": -11.0, "pitch": 0.65, "gap": Vector2(13, 31)},
	},
	&"Yard": {
		&"heart": {"at": Vector3(0, 9, 0), "kind": &"mach_field", "db": -14.0, "pitch": 1.3},
		&"fountain_east": {"at": Vector3(13.6, 1.5, -13.6), "kind": &"mach_pipe", "db": -17.0, "pitch": 1.35},
		&"fountain_west": {"at": Vector3(-13.6, 1.5, -13.6), "kind": &"mach_pipe", "db": -17.0, "pitch": 1.25},
		&"rails": {"at": Vector3(0, 7.2, 21.6), "kind": &"mach_rail", "db": -14.0, "pitch": 1.2, "gap": Vector2(12, 29)},
	},
	&"Plaza": {
		&"airlock": {"at": Vector3(0, 1.75, -31), "kind": &"mach_fan", "db": -16.0, "pitch": 0.85},
		&"loudspeaker": {"at": Vector3(25.7, 3.8, 6.25), "kind": &"mach_hum", "db": -25.0, "pitch": 0.5},
		&"pipes": {"at": Vector3(-4.95, 3, -31.1), "kind": &"mach_knock", "db": -13.0, "pitch": 1.25, "gap": Vector2(9, 26)},
	},
	&"Beach": {
		&"anchor": {"at": Vector3(-21.4, 1, 13), "kind": &"mach_hum", "db": -20.0, "pitch": 0.5},
		&"cable": {"at": Vector3(24.6, 4.1, 14.6), "kind": &"mach_cable", "db": -10.0, "pitch": 0.9, "gap": Vector2(8, 22)},
	},
}


class Source:
	var id: StringName
	var about: Dictionary
	var player: AudioStreamPlayer3D
	## How much it works now, how much it was told to, and how fast it gets there, per second.
	var level: float = 1.0
	var wanted: float = 1.0
	var rate: float = 0.0
	## From 0 to 1: what a blackout, a silence or the menu leaves of it.
	var life: float = 0.0
	## Until the next time, if it only comes now and then.
	var wait: float = 0.0


var session: GameSession
var audio: AudioDirector

var _sources: Array[Source] = []
var _players: Array[AudioStreamPlayer3D] = []
## What was asked for, by its place or by its place and its name.
var _asked: Dictionary[StringName, float] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = randi()
	for i: int in MOST:
		var player: AudioStreamPlayer3D = AudioDirector.create_voice()
		player.unit_size = NEAR
		player.panning_strength = 1.0
		add_child(player)
		_players.append(player)


func _process(delta: float) -> void:
	var ear: Camera3D = Hearing.ear(self)
	if ear == null:
		return
	var real: float = RealTime.of(delta)
	var is_dark: bool = session.arena.blackout > 0.0
	for source: Source in _sources:
		source.level = move_toward(source.level, source.wanted, source.rate * real)
		var is_on: bool = not session.is_waiting and not audio.is_hushed() and (not is_dark or source.level > 1.0)
		source.life = move_toward(source.life, 1.0 if is_on else 0.0, real / (TURN_SECONDS if is_on else CUT_SECONDS))
		_sound(source, ear.global_position.distance_to(source.player.global_position) < HEARD, real)


## 0 stopped, 1 as usual and more, up to 2, powered. place_sound: the id of a place, as &"reactor", for all of its
## machines, or one of them, as &"reactor/turbine". It is kept until the next run, also from another place.
func set_system(place_sound: StringName, level: float) -> void:
	if String(place_sound).get_slice_count("/") == 1:
		for one: StringName in _asked.keys():
			if String(one).begins_with(String(place_sound) + "/"):
				_asked.erase(one)
	_asked[place_sound] = maxf(level, 0.0)
	for source: Source in _sources:
		_tell(source)


## The ones that sound now, for the ray that looks for walls.
func loops() -> Array[AudioStreamPlayer3D]:
	return _players


## Everything works as usual again.
func reset() -> void:
	_asked.clear()
	for source: Source in _sources:
		source.player.stop()
		source.life = 0.0
		_tell(source)
		source.level = source.wanted


## The ones of the place where the player is now.
func enter(place: StringName) -> void:
	_sources.clear()
	for player: AudioStreamPlayer3D in _players:
		player.stop()
	for id: StringName in PLACES.get(place, {}) as Dictionary:
		var source: Source = Source.new()
		source.id = id
		source.about = PLACES[place][id]
		source.player = _players[_sources.size()]
		source.player.global_position = source.about["at"]
		source.wait = _next_wait(source) * 0.5
		_tell(source)
		source.level = source.wanted
		_sources.append(source)


## In dB, over its own volume.
static func gain_of(level: float) -> float:
	return linear_to_db(maxf(level, 0.001)) if level <= 1.0 else POWERED_DB * minf(level - 1.0, 1.0)


static func pitch_of(level: float) -> float:
	return lerpf(PITCH.x, PITCH.y, level) if level <= 1.0 else lerpf(PITCH.y, PITCH.z, minf(level - 1.0, 1.0))


func _tell(source: Source) -> void:
	var wanted: float = 1.0
	var is_its_own: bool = false
	for one: StringName in _asked:
		var parts: PackedStringArray = String(one).split("/")
		if session.is_at(StringName(parts[0])) and (parts.size() == 1 and not is_its_own or parts.size() > 1 and parts[1] == String(source.id)):
			wanted = _asked[one]
			is_its_own = parts.size() > 1
	if wanted != source.wanted:
		source.wanted = wanted
		source.rate = absf(wanted - source.level) / TURN_SECONDS


func _sound(source: Source, is_near: bool, real: float) -> void:
	var player: AudioStreamPlayer3D = source.player
	var strength: float = source.life * db_to_linear(gain_of(source.level))
	if source.level <= 0.0 or source.life <= 0.0 or not is_near:
		if player.playing:
			player.stop()
		return
	if not player.playing:
		var gap: bool = source.about.has("gap")
		if gap:
			source.wait -= real
			if source.wait > 0.0:
				return
			source.wait = _next_wait(source)
		var stream: AudioStreamWAV = SoundBank.sound(source.about["kind"])
		if stream == null:
			return
		player.stream = stream
		player.max_db = (source.about["db"] as float) + POWERED_DB
		player.volume_db = _volume(source, strength)
		player.play(0.0 if gap else _rng.randf() * stream.get_length())
		audio.is_fuller = true
	AudioMix.set_volume(player, _volume(source, strength))
	player.pitch_scale = (source.about["pitch"] as float) * pitch_of(source.level) * lerpf(0.8, 1.0, source.life) * AudioDirector.tempo()


static func _volume(source: Source, strength: float) -> float:
	return (source.about["db"] as float) + linear_to_db(maxf(strength, 0.001))


func _next_wait(source: Source) -> float:
	var gap: Vector2 = source.about.get("gap", Vector2.ZERO)
	return _rng.randf_range(gap.x, gap.y)
