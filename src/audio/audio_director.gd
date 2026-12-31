class_name AudioDirector
extends Node3D
## Gives each event its sound. It only listens to the game. The sounds of the place are
## here; those of the enemies, the machines, the robot, the story, the voices, the music and the
## menus, in the nodes that it carries. All of it pauses along with the world, except for the menus.

const VOICES: int = 18
const FLAT_VOICES: int = 6
## More of the same without a place, at once, would only be louder.
const SAME_FLATS: int = 2
## A sound does not start again before this, in seconds of real time: many at once are
## only louder.
const LEAST_GAP: float = 0.045
## Room for several at once. The compressor of the bus takes care of the rest.
const LEVEL_DB: float = -3.0
const PITCH_SPREAD: float = 0.09
const HUM_DB: float = -29.0
## How fast it comes and goes, per second, and how much its pitch rises until it bursts: a
## little is enough to know, and it can be heard for a long time.
const HUM_RATE: Vector2 = Vector2(2.4, 1.7)
const HUM_PITCH: Vector2 = Vector2(0.95, 1.1)
const BEEP_DB: float = -11.0
const BEEP_RISE: float = 0.12
## Of a piece that comes in. Each one that came just before takes some away, and they are
## forgotten at so many per second.
const PIECE_DB: float = -18.0
const PIECE_LESS_DB: float = 2.5
const PIECE_LEAST_DB: float = -30.0
const PIECE_REST: float = 2.5
const CORE_DB: float = -9.0
## Of the water that runs in a place, at its loudest: from that many metres to the camera on, it fades.
const WATER_DB: float = -27.0
const WATER_NEAR: float = 4.0
## The air of each place, by the name of its class: volume in dB, speed and echo. Outside
## there is none.
const PLACES: Dictionary[StringName, Vector3] = {
	&"Dock": Vector3(-24.0, 1.0, 0.07), &"CargoDeck": Vector3(-25.0, 0.8, 0.15), &"Reactor": Vector3(-27.0, 0.6, 0.16),
	# The largest one, open to space: a low wind, far away, and a long echo.
	&"Hangar": Vector3(-24.5, 0.55, 0.22), &"Plaza": Vector3(-28.0, 1.1, 0.09),
	&"Outside": Vector3(-60.0, 0.5, 0.0), &"Beach": Vector3(-60.0, 0.5, 0.0),
}
const ANY_PLACE: Vector3 = Vector3(-26.0, 0.8, 0.08)
## Of all the players of the game at once, music and voices too: a phone has to mix them.
const MOST_VOICES: int = 32
## They are counted when a sound starts and, for the music and who speaks, every so many frames.
const COUNT_FRAMES: int = 12
## Between two rays from the ear to a sound that goes on, in seconds.
const WALL_SECONDS: float = 0.3
## How fast the place itself goes quiet before a miniboss, per second, and comes back.
const STILL_RATE: Vector2 = Vector2(4.0, 0.8)
const IMPACT_DB: float = -3.0
## Interval between warnings when overloaded: at the beginning and at the end.
const WARNING_SECONDS: Vector2 = Vector2(0.55, 0.24)
## An enemy shot comes out no further than this from who made it.
const SHOOTER_REACH: float = 7.0
## One that comes, in dB: in sight and, louder, from out of it.
const ARRIVAL_DB: Vector2 = Vector2(-12.0, -3.0)
## Between two pieces that fall to the floor, in seconds of real time, and how loud they are,
## from the lightest touch to the heaviest.
const CLINK_GAP: float = 0.1
## And how many of them at once: a crowd of pieces leaves room for the rest.
const CLINKS: int = 6
const CLINK_DB: Vector2 = Vector2(-22.0, -7.0)

var session: GameSession
var player: Player
var vortex: Vortex
## Without it, there is only the sound of the fights.
var campaign: CampaignDirector
## The pieces that fall, if there are any.
var wreckage: Wreckage

var music: MusicDirector = MusicDirector.new()
var speech: Speech = Speech.new()
var enemies: EnemySounds = EnemySounds.new()
var story: StorySounds = StorySounds.new()
var machines: MachineSounds = MachineSounds.new()
var robot: RobotSounds = RobotSounds.new()
## Without the story there are none.
var errands: ErrandSounds
var interface: InterfaceSounds = InterfaceSounds.new()
## How alive the heart of the reactor is: 1 as always, 0 gone.
var core_life: float = 1.0
## Something else has started since the players were counted.
var is_fuller: bool = false

## The one that started the longest ago comes first.
var _voices: Array[AudioStreamPlayer3D] = []
var _last_played: Dictionary[StringName, float] = {}
var _clock: float = 0.0
## Without a place: the notes of the story. The one that started the longest ago comes first.
var _flats: Array[AudioStreamPlayer] = []
var _ambient: AudioStreamPlayer = AudioStreamPlayer.new()
## The voice of the vortex, which rises with the load.
var _hum: AudioStreamPlayer = AudioStreamPlayer.new()
var _core: AudioStreamPlayer3D = create_voice()
var _water: AudioStreamPlayer3D = create_voice()
## Of the overload: no other sound can take it.
var _beep: AudioStreamPlayer3D = create_voice()
## What the player takes, and what the scrap takes for them: on a bus of its own, that makes
## the rest step aside.
var _blow: AudioStreamPlayer3D = create_voice()
var _clang: AudioStreamPlayer3D = create_voice()
## How many pieces have come in lately.
var _crowd: float = 0.0
var _air: Vector3 = ANY_PLACE
var _ambient_db: float = AudioMix.SILENCE_DB
var _pull: float = 0.0
var _core_level: float = 0.0
var _warning_time: float = 0.0
var _clinked: float = -CLINK_GAP
var _has_air: bool = true
## What is left of the sounds of the place: 1, or less in a silence.
var _life: float = 1.0
## Every player that does not come from the voices of play(), which are the ones that give way.
var _others: Array[Node] = []
## The next of the loops that is looked for behind a wall, and when.
var _looked: int = 0
var _look_time: float = 0.0


func _ready() -> void:
	AudioMix.build()
	SoundBank.start()
	for i: int in VOICES:
		var voice: AudioStreamPlayer3D = create_voice()
		add_child(voice)
		_voices.append(voice)
	_core.unit_size = 20.0
	add_child(_core)
	_water.unit_size = WATER_NEAR
	_water.max_db = WATER_DB
	_water.volume_db = WATER_DB
	add_child(_water)
	add_child(_beep)
	for voice: AudioStreamPlayer3D in [_blow, _clang] as Array[AudioStreamPlayer3D]:
		voice.bus = AudioMix.BLOWS
		add_child(voice)
	for loop: AudioStreamPlayer in [_ambient, _hum] as Array[AudioStreamPlayer]:
		loop.volume_db = AudioMix.SILENCE_DB
		loop.bus = AudioMix.EFFECTS
		add_child(loop)
	for i: int in FLAT_VOICES:
		_flats.append(AudioStreamPlayer.new())
		_flats[i].bus = AudioMix.INTERFACE
		add_child(_flats[i])
	enemies.session = session
	speech.session = session
	enemies.audio = self
	story.session = session
	story.campaign = campaign
	story.audio = self
	machines.session = session
	machines.audio = self
	robot.audio = self
	robot.player = player
	robot.vortex = vortex
	for part: Node in [music, speech, enemies, story, machines, robot, interface] as Array[Node]:
		add_child(part)
	if campaign != null:
		errands = ErrandSounds.new()
		errands.campaign = campaign
		add_child(errands)
	_others = find_children("*", "AudioStreamPlayer", true, false) + find_children("*", "AudioStreamPlayer3D", true, false)
	for voice: AudioStreamPlayer3D in _voices:
		_others.erase(voice)
	vortex.absorbed.connect(_on_absorbed)
	vortex.launched.connect(_on_launched)
	vortex.shielded.connect(func(at: Vector3) -> void: _strike(_clang, &"shield", at, -1.0))
	vortex.overloaded.connect(func(at: Vector3) -> void: play(&"burst", at))
	if wreckage != null:
		wreckage.touched.connect(_on_touched)
	session.enemy_killed.connect(_on_enemy_killed)
	session.player_hurt.connect(_on_player_hurt)
	session.shot_fired.connect(_on_shot_fired)
	session.arrived.connect(_on_arrived)
	session.blasted.connect(func(at: Vector3, _radius: float) -> void: play(&"explosion", at, -7.0, 1.5))
	session.struck.connect(_on_struck)
	session.sounded.connect(play_flat)
	session.game_over.connect(_on_game_over)
	session.restarted.connect(stop_all)
	session.place_changed.connect(_on_place_changed)
	_on_place_changed()


func _exit_tree() -> void:
	SoundBank.finish()


func _notification(what: int) -> void:
	# The world does not stop behind the menu nor in the credits.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		music.hold(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		# The audio thread needs a moment to let go of what was playing.
		process_mode = Node.PROCESS_MODE_DISABLED
		for loop: Node in find_children("*", "AudioStreamPlayer", true, false) + find_children("*", "AudioStreamPlayer3D", true, false):
			loop.call(&"stop")
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and is_inside_tree():
		music.hold(false)


func _process(delta: float) -> void:
	SoundBank.check()
	_clock += RealTime.of(delta)
	music.is_talking = speech.is_talking
	music.is_voiced = speech.is_heard()
	music.is_fighting = not session.enemies.is_empty()
	_sound_loops(delta)
	_warn(delta)
	_look_for_walls(RealTime.of(delta))
	if is_fuller or Engine.get_process_frames() % COUNT_FRAMES == 0:
		is_fuller = false
		_keep_to_the_most()


## What each machine of a place works: 0 stopped, 1 as usual and more, up to 2, powered. It gets there in a second
## and a half. place_sound: the id of a place, for all of its machines, or "place/machine": see MachineSounds.
func set_system(place_sound: StringName, level: float) -> void:
	machines.set_system(place_sound, level)


## Whether there is a silence on purpose: the machines of the place keep it too.
func is_hushed() -> bool:
	return (Score.MOODS[music.mood]["mix"] as Dictionary).is_empty()


## One more that may sound along with the rest.
func count(one: Node) -> void:
	_others.append(one)


## How many players sound now.
func sounding() -> int:
	var found: int = 0
	for one: Node in _others:
		found += int(one.get(&"playing") as bool)
	for voice: AudioStreamPlayer3D in _voices:
		found += int(voice.playing)
	return found


## Null while it is still being loaded.
static func sound(kind: StringName) -> AudioStreamWAV:
	return SoundBank.sound(kind)


## Everything sounds deeper in slow motion, unless it is so short that it is only a blow.
static func tempo() -> float:
	if TimeWarp.is_blink:
		return 1.0
	return lerpf(0.6, 1.0, minf(Engine.time_scale, 1.0))


static func create_voice() -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.bus = AudioMix.EFFECTS
	voice.unit_size = 14.0
	voice.max_db = LEVEL_DB
	voice.panning_strength = 0.8
	voice.attenuation_filter_db = 0.0
	return voice


## Plays it somewhere, each time at a slightly different pitch. With no free voice
## it takes the one that has been playing the longest. always: even right after another.
## Returns the voice that plays it, which will play other things later; null if none does.
func play(kind: StringName, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0, always: bool = false,
		bus: StringName = AudioMix.EFFECTS) -> AudioStreamPlayer3D:
	var stream: AudioStreamWAV = SoundBank.sound(kind)
	if stream == null or (not always and _clock - _last_played.get(kind, -LEAST_GAP) < LEAST_GAP):
		return null
	_last_played[kind] = _clock
	var place: int = maxi(_voices.find_custom(
			func(one: AudioStreamPlayer3D) -> bool: return not one.playing), 0)
	var voice: AudioStreamPlayer3D = _voices.pop_at(place)
	_voices.append(voice)
	voice.stream = stream
	voice.bus = bus
	voice.global_position = at
	voice.volume_db = volume_db + LEVEL_DB
	# Only what asks for more than the usual level gets it.
	voice.max_db = LEVEL_DB + maxf(volume_db, 0.0)
	voice.pitch_scale = pitch * randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD) * tempo()
	voice.unit_size = Hearing.reach(kind)
	_dull(voice)
	voice.play()
	is_fuller = true
	return voice


## Plays it nowhere, always the same: for what is told and not seen. With no free voice it takes
## the one that has been playing the longest.
func play_flat(kind: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStreamWAV = SoundBank.sound(kind)
	if stream == null:
		return
	var same: int = _flats.filter(func(one: AudioStreamPlayer) -> bool: return one.playing and one.stream == stream).size()
	if same >= SAME_FLATS:
		return
	var voice: AudioStreamPlayer = _flats.pop_at(maxi(_flats.find_custom(
			func(one: AudioStreamPlayer) -> bool: return not one.playing), 0))
	_flats.append(voice)
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()
	is_fuller = true


func stop_all() -> void:
	for voice: AudioStreamPlayer3D in _voices:
		voice.stop()
	for voice: AudioStreamPlayer in _flats:
		voice.stop()
	_beep.stop()
	_blow.stop()
	_clang.stop()
	_crowd = 0.0
	enemies.stop_all()
	machines.reset()
	if errands != null:
		errands.stop_all()
	_pull = 0.0
	_warning_time = 0.0
	core_life = 1.0
	music.is_fallen = false


func _sound_loops(delta: float) -> void:
	_keep_playing(_ambient, &"ambient")
	_keep_playing(_hum, &"glove")
	var smoothing: float = 1.0 - exp(-6.0 * delta)
	var ratio: float = minf(vortex.model.load_ratio(), 1.3)
	_crowd = maxf(_crowd - PIECE_REST * delta, 0.0)
	var wanted: float = 1.0 if player.intent.absorb and vortex.can_take and not session.is_over else ratio * 0.3
	_pull = lerpf(_pull, wanted, 1.0 - exp(-(HUM_RATE.x if wanted > _pull else HUM_RATE.y) * delta))
	_ambient_db = lerpf(_ambient_db, _air.x, smoothing * 0.5)
	var is_still: bool = music.mood == Tension.STILL
	_life = move_toward(_life, 0.0 if is_still else 1.0, RealTime.of(delta) * (STILL_RATE.x if is_still else STILL_RATE.y))
	var life_db: float = linear_to_db(maxf(_life, 0.001))
	AudioMix.set_volume(_ambient, maxf(_ambient_db + life_db, AudioMix.SILENCE_DB))
	_ambient.pitch_scale = _air.y * tempo()
	AudioMix.set_volume(_hum, linear_to_db(maxf(_pull * db_to_linear(HUM_DB), 0.001)))
	_hum.pitch_scale = lerpf(HUM_PITCH.x, HUM_PITCH.y, ratio / 1.3) * tempo()
	_run_water(life_db)
	var heart: Node3D = session.arena.get(&"core") as Node3D
	if heart == null:
		_core.stop()
		_core_level = 0.0
		return
	if not _core.playing and SoundBank.sound(&"core") != null:
		_core.stream = SoundBank.sound(&"core")
		_core.volume_db = AudioMix.SILENCE_DB
		_core.play()
	_core.global_position = heart.global_position
	var life: float = core_life
	if session.arena is Reactor:
		life = minf(life, 1.0 - (session.arena as Reactor).dim)
	_core_level = lerpf(_core_level, life, 1.0 - exp(-1.2 * delta))
	AudioMix.set_volume(_core, linear_to_db(maxf(_core_level * _life * db_to_linear(CORE_DB), 0.001)))
	# It slows down as it falls asleep.
	_core.pitch_scale = lerpf(0.7, 1.0, _core_level) * tempo()


## Where the place says that there is some.
func _run_water(life_db: float) -> void:
	var at: Variant = session.arena.get(&"water")
	if at == null or SoundBank.sound(&"fountain") == null:
		return
	if not _water.playing:
		_water.stream = SoundBank.sound(&"fountain")
		_water.global_position = at
		_water.play()
	AudioMix.set_volume(_water, WATER_DB + life_db)
	_water.pitch_scale = tempo()


func _keep_playing(loop: AudioStreamPlayer, kind: StringName) -> void:
	if not loop.playing and SoundBank.sound(kind) != null:
		loop.stream = SoundBank.sound(kind)
		loop.play()


func _warn(delta: float) -> void:
	if vortex.model.load_ratio() <= 1.0 or session.is_over:
		_warning_time = 0.0
		return
	_warning_time -= delta
	if _warning_time <= 0.0:
		var progress: float = vortex.model.overload_progress()
		_warning_time = lerpf(WARNING_SECONDS.x, WARNING_SECONDS.y, progress)
		_beep.stream = SoundBank.sound(&"overload")
		_beep.global_position = vortex.global_position
		_beep.volume_db = BEEP_DB
		_beep.pitch_scale = (1.0 + progress * BEEP_RISE) * tempo()
		if _beep.stream != null:
			_beep.play()


## How it is heard from where they look, once it has its place and its volume. What the robot has on it comes
## through its own body, with air or without it.
func _dull(voice: AudioStreamPlayer3D, part: float = 1.0) -> void:
	var ear: Camera3D = Hearing.ear(self)
	if ear == null:
		return
	var at: Vector3 = voice.global_position
	var is_own: bool = at.distance_to(player.global_position) < Hearing.OWN_REACH
	Hearing.dull(voice, ear.global_position, not is_own and Hearing.is_walled(self, ear.global_position, at), is_own or _has_air, part)


## One loop at a time, so that no frame has more than one ray.
func _look_for_walls(real: float) -> void:
	_look_time -= real
	if _look_time > 0.0:
		return
	var loops: Array[AudioStreamPlayer3D] = [_core, _water]
	loops.append_array(enemies.hovers())
	loops.append_array(machines.loops())
	_look_time = WALL_SECONDS / loops.size()
	_looked = (_looked + 1) % loops.size()
	if loops[_looked].playing:
		# Whoever goes past a corner hears it open.
		_dull(loops[_looked], 0.6)


## The ones that started the longest ago leave; never a warning, the music nor who speaks.
func _keep_to_the_most() -> void:
	var over: int = sounding() - MOST_VOICES
	if over <= 0:
		return
	for voice: AudioStreamPlayer3D in _voices + machines.loops() + enemies.hovers():
		if over <= 0:
			return
		if voice.playing:
			voice.stop()
			over -= 1


func _on_place_changed() -> void:
	_water.stop()
	var place: StringName = EnemySounds.kind_of(session.arena)
	_air = PLACES.get(place, ANY_PLACE)
	_has_air = not Rooms.is_airless(place)
	AudioMix.set_room(Rooms.of(place), _air.z)
	machines.enter(place)
	if session.is_crossing:
		# What was sounding stays behind. The music goes on.
		for voice: AudioStreamPlayer3D in _voices + ([_blow, _clang, _beep] as Array[AudioStreamPlayer3D]):
			voice.stop()
		enemies.stop_all()
		_core_level = 0.0


## It is heard from where it is: that tells the player where to look.
func _on_arrived(enemy: Enemy, over: Vector3, is_unseen: bool) -> void:
	var is_flying: bool = enemy is Drone or enemy is Sniper
	play(&"launch" if is_flying else &"door", over + Vector3.UP * 2.0, ARRIVAL_DB.y if is_unseen else ARRIVAL_DB.x,
			0.7 if is_flying else 1.4, is_unseen)


func _on_absorbed(_piece: Debris) -> void:
	# The fuller, the higher, but only a little.
	play(&"absorb", vortex.global_position, maxf(PIECE_DB - PIECE_LESS_DB * _crowd, PIECE_LEAST_DB),
			0.9 + 0.2 * minf(vortex.model.load_ratio(), 1.2))
	_crowd += 1.0


func _on_launched(piece: Debris) -> void:
	play(&"launch", piece.global_position, -4.0, 1.25 - piece.mass_value * 0.022)
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


func _on_impacted(piece: Debris, _target: Node3D, at: Vector3) -> void:
	play(&"impact", at, IMPACT_DB, 1.25 - piece.mass_value * 0.025)


func _on_enemy_killed(at: Vector3, _gained: int, last_of_wave: bool) -> void:
	# The crack and the blow, over the roar of what burns.
	play(&"wreck", at, 3.0, 0.75 if last_of_wave else 1.0, last_of_wave)
	play(&"explosion", at, -1.0 if last_of_wave else -4.0, 0.8 if last_of_wave else 1.0, last_of_wave)
	play(&"robot_blast", at, -5.0 if last_of_wave else -10.0, 0.85, last_of_wave)


## The heavier, the lower.
func _on_touched(at: Vector3, weight: float) -> void:
	if weight >= 1.0:
		play(&"crunch", at, -3.0, 0.7)
	if _clock - _clinked < CLINK_GAP:
		return
	var stream: AudioStreamWAV = SoundBank.sound(&"clink")
	var sounding: int = 0
	for voice: AudioStreamPlayer3D in _voices:
		sounding += int(voice.playing and voice.stream == stream)
	if sounding >= CLINKS:
		return
	_clinked = _clock
	play(&"clink", at, lerpf(CLINK_DB.x, CLINK_DB.y, weight), lerpf(1.25, 0.5, weight))


func _on_player_hurt(_amount: float) -> void:
	_strike(_blow, &"hurt", player.vortex_center(), 3.0)


func _on_game_over(_score: int, _best: int) -> void:
	play(&"burst", player.global_position, 0.0, 0.7)
	enemies.stop_all()
	music.is_fallen = true


## The shot does not say who made it.
func _on_shot_fired(shot: Projectile) -> void:
	if not shot.expired.is_connected(_on_shot_expired):
		shot.expired.connect(_on_shot_expired.bind(shot))
		shot.passed.connect(_on_shot_passed)
	var from: Vector3 = shot.global_position
	match enemies.kind_near(from, SHOOTER_REACH):
		&"Walker":
			play(&"cannon", from, 2.0, 1.1, false, AudioMix.SHOTS)
			play(&"robot_shot", from, -11.0, 1.0)
		&"Guardian", &"Miniboss":
			play(&"cannon", from, 1.0, 0.8, false, AudioMix.SHOTS)
			play(&"robot_shot", from, -9.0, 0.7)
		_:
			play(&"drone_shot", from, -2.0, 1.0, false, AudioMix.SHOTS)


func _on_shot_expired(at: Vector3, shot: Projectile) -> void:
	if shot.normal == Vector3.ZERO:
		# It went out in the air.
		return
	play(&"thud", at, -6.0 + 3.0 * (shot.weight - 1.0), 1.25 / shot.weight)
	play(&"shot_end", at, -13.0, 1.2)


func _on_shot_passed(at: Vector3) -> void:
	play(&"whizz", at, -5.0)


## A blow that the player takes, or stops. Slow motion does not make it any deeper: it comes
## from that same blow.
func _strike(voice: AudioStreamPlayer3D, kind: StringName, at: Vector3, volume_db: float) -> void:
	voice.stream = SoundBank.sound(kind)
	if voice.stream == null:
		return
	voice.global_position = at
	voice.volume_db = volume_db + LEVEL_DB
	voice.max_db = LEVEL_DB + maxf(volume_db, 0.0)
	voice.pitch_scale = randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD) * 0.97
	voice.play()


func _on_struck(at: Vector3, radius: float) -> void:
	play(&"explosion", at, -1.0, 1.35 - radius * 0.06)
	play(&"thud", at, 0.0, 0.85 - radius * 0.04)
	play(&"shot_end", at, -6.0, 0.7)
