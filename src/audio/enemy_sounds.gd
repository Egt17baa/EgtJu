class_name EnemySounds
extends Node3D
## What the enemies sound like, and where. The warning comes first: the same two notes for
## every red glow, and only for them, that go up until the shot. It has players of its own,
## which no other sound can take.

## The guardian is in another phase.
signal phase_changed(phase: int)

## To begin with. If there are more warnings at once, there are more players.
const ALARMS: int = 8
const HOVERS: int = 3
## Of the warning, in dB: when it starts, and right before the shot.
const ALARM_DB: Vector2 = Vector2(-13.0, -5.0)
const ALARM_PITCH: Vector2 = Vector2(0.85, 1.35)
## Speed of the warning of each kind, by the name of its class.
const KINDS: Dictionary[StringName, float] = {&"Drone": 1.25, &"Walker": 1.0, &"Guardian": 0.72,
		&"Miniboss": 0.55, &"Escort": 0.85, &"Hunter": 1.5, &"Sniper": 0.6}
const FLOOR_PITCH: float = 0.72
const HOVER_DB: float = -19.0
## A drone further than this is not heard.
const HOVER_REACH: float = 26.0
const HOVER_SECONDS: float = 0.25
## A warning out of sight, behind who looks, is louder and has less of its brightness, which is what an ear
## does. How much louder, in dB, and how fast it changes, per second.
const BEHIND_DB: float = 3.0
const BEHIND_RATE: float = 6.0
## How far across it has to be to be behind, and to be in front again: a cosine.
const BEHIND_EDGES: Vector2 = Vector2(-0.1, 0.08)
## Steps under this weight are those of a robot that walks.
const HEAVY_STEP: float = 0.3
## A hit of this damage sounds as heavy as any can.
const HEAVY_HIT: float = 40.0
## What is heard while they charge, which their shot cuts.
const WHINES: Array[StringName] = [&"robot_charge", &"ram_rise", &"barrels"]


## One warning that is sounding.
class Alarm:
	var player: AudioStreamPlayer3D
	## Null for a red circle on the floor.
	var enemy: Node3D
	var seconds: float = 1.0
	var time: float = 0.0
	var pitch: float = 1.0
	var is_behind: bool = false
	## From 0 to 1.
	var behind: float = 0.0


var session: GameSession
var audio: AudioDirector

var _alarms: Array[Alarm] = []
## The voice with the whine of each enemy, by its id.
var _whines: Dictionary[int, AudioStreamPlayer3D] = {}
var _hovers: Array[AudioStreamPlayer3D] = []
## Whom each one of them follows; null if it is free.
var _hovering: Array[Node3D] = []
var _drones: Array[Node3D] = []
var _hover_time: float = 0.0


func _ready() -> void:
	for i: int in ALARMS:
		_add_alarm()
	for i: int in HOVERS:
		_hovers.append(_add_player(1.0))
		_hovering.append(null)
	session.enemy_spawned.connect(_on_spawned)
	session.drop_aimed.connect(_on_strike_aimed)


func _process(delta: float) -> void:
	for alarm: Alarm in _alarms:
		if alarm.player.playing:
			_sound_alarm(alarm, delta)
	_hover_time -= delta
	if _hover_time <= 0.0:
		_hover_time = HOVER_SECONDS
		_choose_hovers()
	for i: int in HOVERS:
		if is_instance_valid(_hovering[i]) and _hovers[i].playing:
			_hovers[i].global_position = _hovering[i].global_position
			# It strains as it moves.
			_hovers[i].pitch_scale = (0.9 + 0.13 * i + 0.02 * _speed(_hovering[i])) * AudioDirector.tempo()
		elif _hovers[i].playing:
			_hovers[i].stop()


func stop_all() -> void:
	for alarm: Alarm in _alarms:
		alarm.player.stop()
	for hover: AudioStreamPlayer3D in _hovers:
		hover.stop()


## The class of an enemy.
static func kind_of(enemy: Node) -> StringName:
	return (enemy.get_script() as Script).get_global_name()


## The class of the enemy that is there, or nothing.
func kind_near(at: Vector3, reach: float) -> StringName:
	var found: StringName = &""
	for enemy: Enemy in session.enemies:
		var distance: float = enemy.global_position.distance_to(at)
		if distance < reach:
			reach = distance
			found = kind_of(enemy)
	return found


## How many warnings can be heard now.
func alarms_playing() -> int:
	return _alarms.filter(func(alarm: Alarm) -> bool: return alarm.player.playing).size()


func _on_spawned(enemy: Enemy) -> void:
	# The guardian can come back to fight again.
	if enemy.charging_started.is_connected(_on_charging_started):
		return
	enemy.charging_started.connect(_on_charging_started)
	enemy.stepped.connect(_on_stepped.bind(enemy))
	enemy.strike_aimed.connect(_on_strike_aimed)
	enemy.weak_hit.connect(_on_weak_hit)
	enemy.damaged.connect(_on_damaged)
	enemy.deflected.connect(_on_deflected)
	# The rest of the burst has its own sound.
	enemy.fired.connect(_on_fired.bind(enemy))
	if _is_special(enemy):
		enemy.died.connect(func(dead: Enemy, _at: Vector3) -> void: _end_whine(dead))
	if enemy is Drone or enemy is Sniper:
		_drones.append(enemy)
	elif enemy is Walker:
		(enemy as Walker).shield_lost.connect(_on_shield_lost)
		if enemy is Escort:
			(enemy as Escort).dome_broken.connect(_on_dome_broken)
		elif enemy is Miniboss:
			(enemy as Miniboss).opened.connect(_on_arms_down)
	elif enemy is Guardian:
		var guardian: Guardian = enemy as Guardian
		guardian.phase_changed.connect(_on_phase_changed)
		guardian.opened.connect(_on_opened)
		guardian.staggered.connect(_on_staggered)
		guardian.torn.connect(_on_torn)
		guardian.died.connect(_on_fell)


## One of those that only the endless mode has.
static func _is_special(enemy: Node) -> bool:
	return enemy is Hunter or enemy is Sniper or enemy is Escort or enemy is Miniboss


## The warning is over.
func _on_fired(_origin: Vector3, _direction: Vector3, enemy: Enemy) -> void:
	for alarm: Alarm in _alarms:
		if alarm.player.playing and alarm.enemy == enemy:
			alarm.player.stop()
	_end_whine(enemy)


## It lasts longer than the charge: it would cover the shot. The voice may be playing
## something else by now.
func _end_whine(enemy: Enemy) -> void:
	var voice: AudioStreamPlayer3D = _whines.get(enemy.get_instance_id())
	_whines.erase(enemy.get_instance_id())
	if voice != null and WHINES.any(func(kind: StringName) -> bool: return voice.stream == SoundBank.sound(kind)):
		voice.stop()


func _on_charging_started(enemy: Enemy, seconds: float) -> void:
	_start_alarm(enemy, enemy.global_position, seconds, KINDS[kind_of(enemy)])
	if enemy is not Drone:
		_end_whine(enemy)
		var voice: AudioStreamPlayer3D = _play_arms(enemy as Miniboss, seconds) if enemy is Miniboss \
				else audio.play(&"robot_charge", enemy.global_position, -9.0,
				1.15 if enemy is Walker else 1.5 if enemy is Hunter else 0.75)
		if voice != null:
			var other: Variant = _whines.find_key(voice)
			if other != null:
				_whines.erase(other)
			_whines[enemy.get_instance_id()] = voice


## Its rams go up for as long as it warns, or its barrels start to turn.
func _play_arms(boss: Miniboss, seconds: float) -> AudioStreamPlayer3D:
	if _is_slamming(boss):
		return audio.play(&"ram_rise", boss.global_position, -8.0, clampf(1.0 / seconds, 0.7, 1.4))
	return audio.play(&"barrels", boss.global_position, -6.0, 1.0)


## The next attack is always the other one.
static func _is_slamming(boss: Miniboss) -> bool:
	return boss.next_attack == Miniboss.Attack.SWEEP


func _on_strike_aimed(at: Vector3, radius: float, seconds: float, _damage: float) -> void:
	_start_alarm(null, at, seconds, FLOOR_PITCH * (0.8 if radius > 4.0 else 1.0))


func _on_stepped(at: Vector3, weight: float, enemy: Enemy) -> void:
	if enemy is Miniboss and (enemy as Miniboss).state == Walker.State.SHOOTING and _is_slamming(enemy as Miniboss):
		audio.play(&"ram", at, -3.0)
	elif weight < HEAVY_STEP:
		audio.play(&"robot_step", at, -8.0, 1.05)
	else:
		audio.play(&"heavy_step", at, lerpf(-10.0, 0.0, weight), lerpf(1.25, 0.9, weight))


func _on_weak_hit(_enemy: Enemy, at: Vector3) -> void:
	audio.play(&"robot_hit", at, -2.0, 1.25)


## The heavier what was launched, the lower and the louder.
func _on_damaged(enemy: Enemy, at: Vector3) -> void:
	var weight: float = minf(enemy.last_push.length() / HEAVY_HIT, 1.0)
	audio.play(&"crunch", at, lerpf(-3.0, 2.0, weight), lerpf(1.25, 0.75, weight))
	audio.play(&"robot_hit", at, -11.0, 0.9)


## Plates of a ton that are torn off.
func _on_torn(_piece: StringName, from: Transform3D, _count: int) -> void:
	audio.play(&"wreck", from.origin, 2.0, 0.7, true)


func _on_fell(_enemy: Enemy, at: Vector3) -> void:
	audio.play(&"wreck", at, 3.0, 0.55, true)
	audio.play(&"roar", at, -3.0, 0.6, true)


func _on_dome_broken(at: Vector3) -> void:
	audio.play(&"burst", at, -2.0, 1.4)
	audio.play(&"clang", at, 0.0, 0.7)


## Its armor: that is not the way.
func _on_deflected(_enemy: Enemy, at: Vector3) -> void:
	audio.play(&"clang", at, -3.0, 0.95)


## The arms of the miniboss go down.
func _on_arms_down(at: Vector3) -> void:
	audio.play(&"servo", at, -4.0, 0.6)
	audio.play(&"vent", at, -5.0)


func _on_shield_lost(_part: StringName, from: Transform3D) -> void:
	audio.play(&"servo", from.origin, -9.0, 1.5)
	audio.play(&"clang", from.origin, -9.0, 1.2)


func _on_phase_changed(phase: int) -> void:
	var at: Vector3 = _boss_place()
	audio.play(&"roar", at, 0.0, 1.1 - 0.12 * phase)
	audio.play(&"burst", at, -4.0, 0.6)
	_stop_floor_alarms()
	phase_changed.emit(phase)


func _on_opened(is_open: bool) -> void:
	audio.play(&"servo", _boss_place(), 0.0, 0.85 if is_open else 0.6)
	if is_open:
		audio.play(&"vent", _boss_place(), -5.0, 0.8)


## Its circles go away with it.
func _stop_floor_alarms() -> void:
	for alarm: Alarm in _alarms:
		if alarm.player.playing and not alarm.player.get_meta(&"has_enemy"):
			alarm.player.stop()


func _on_staggered(at: Vector3) -> void:
	_stop_floor_alarms()
	audio.play(&"burst", at, 0.0, 1.2)
	audio.play(&"roar", at, -5.0, 1.5)


func _boss_place() -> Vector3:
	return session.guardian.global_position


func _start_alarm(enemy: Node3D, at: Vector3, seconds: float, pitch: float) -> void:
	var stream: AudioStream = SoundBank.sound(&"alert")
	if stream == null:
		return
	var free: int = _alarms.find_custom(func(alarm: Alarm) -> bool: return not alarm.player.playing)
	var chosen: Alarm = _alarms[free] if free != -1 else _add_alarm()
	chosen.enemy = enemy
	chosen.seconds = seconds
	chosen.time = 0.0
	chosen.pitch = pitch
	chosen.player.stream = stream
	chosen.player.pitch_scale = pitch * ALARM_PITCH.x
	chosen.player.global_position = at
	chosen.is_behind = false
	chosen.player.attenuation_filter_db = 0.0
	_place_alarm(chosen)
	chosen.behind = float(chosen.is_behind)
	chosen.player.volume_db = ALARM_DB.x + BEHIND_DB * chosen.behind
	chosen.player.set_meta(&"has_enemy", enemy != null)
	chosen.player.play()
	audio.is_fuller = true


## Until the shot, or until something stops the one who was going to make it.
func _sound_alarm(alarm: Alarm, delta: float) -> void:
	alarm.time += delta
	if alarm.player.get_meta(&"has_enemy"):
		if not is_instance_valid(alarm.enemy) or alarm.enemy.is_queued_for_deletion() \
				or not alarm.enemy.call(&"is_charging"):
			alarm.player.stop()
			if is_instance_valid(alarm.enemy) and _is_special(alarm.enemy):
				# Of what does not end in a shot, nobody else says that it is over.
				_end_whine(alarm.enemy as Enemy)
			alarm.enemy = null
			return
		alarm.player.global_position = alarm.enemy.global_position
	elif alarm.time >= alarm.seconds or session.is_over:
		alarm.player.stop()
		return
	var progress: float = minf(alarm.time / alarm.seconds, 1.0)
	_place_alarm(alarm)
	alarm.behind = move_toward(alarm.behind, float(alarm.is_behind), BEHIND_RATE * delta)
	AudioMix.set_volume(alarm.player, lerpf(ALARM_DB.x, ALARM_DB.y, progress) + BEHIND_DB * alarm.behind)
	alarm.player.pitch_scale = alarm.pitch * lerpf(ALARM_PITCH.x, ALARM_PITCH.y, progress) * AudioDirector.tempo()


## Whether it is behind who looks. No wall and no lack of air takes anything away from a warning.
func _place_alarm(alarm: Alarm) -> void:
	var ear: Camera3D = Hearing.ear(self)
	if ear == null:
		return
	var way: Vector3 = ear.global_position.direction_to(alarm.player.global_position)
	var ahead: float = -ear.global_basis.z.dot(way)
	var is_behind: bool = ahead < (BEHIND_EDGES.y if alarm.is_behind else BEHIND_EDGES.x)
	if is_behind != alarm.is_behind:
		alarm.is_behind = is_behind
		alarm.player.attenuation_filter_cutoff_hz = Hearing.BEHIND.y
		Hearing.shelve(alarm.player, ear.global_position, Hearing.BEHIND.x if is_behind else 0.0)


## The drones that can be heard, for the ray that looks for walls.
func hovers() -> Array[AudioStreamPlayer3D]:
	return _hovers


## The nearest ones, so that they are heard to come.
func _choose_hovers() -> void:
	_drones.assign(_drones.filter(func(drone: Variant) -> bool:
		return is_instance_valid(drone) and not (drone as Node).is_queued_for_deletion()))
	var stream: AudioStream = SoundBank.sound(&"hover")
	if stream == null:
		return
	var center: Vector3 = audio.player.global_position
	var near: Array[Node3D] = []
	near.assign(_drones.filter(func(drone: Node3D) -> bool:
		return drone.global_position.distance_to(center) < HOVER_REACH))
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	near.resize(mini(near.size(), HOVERS))
	for i: int in HOVERS:
		if not is_instance_valid(_hovering[i]) or _hovering[i] not in near:
			_hovering[i] = null
	for drone: Node3D in near:
		if drone in _hovering:
			continue
		var free: int = _hovering.find(null)
		_hovering[free] = drone
		_hovers[free].stream = stream
		_hovers[free].volume_db = HOVER_DB
		_hovers[free].global_position = drone.global_position
		_hovers[free].play()
		audio.is_fuller = true


func _speed(enemy: Node3D) -> float:
	return (enemy as CharacterBody3D).velocity.length()


func _add_alarm() -> Alarm:
	var alarm: Alarm = Alarm.new()
	alarm.player = _add_player(1.2)
	alarm.player.bus = AudioMix.WARNINGS
	_alarms.append(alarm)
	audio.count(alarm.player)
	return alarm


func _add_player(panning: float) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioDirector.create_voice()
	player.panning_strength = panning
	add_child(player)
	return player
