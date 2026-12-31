class_name Tension
extends RefCounted
## Which music each moment of the endless mode asks for: calm between waves, and more of it the later
## the wave, the more enemies there are and the less health is left. The special waves and the
## miniboss have their own colors. It only decides: MusicDirector plays it, on the beat.

## Between two changes, in seconds. A silence is not one of them: it comes when it has to, and what
## breaks it comes at once.
const LEAST_SECONDS: float = 6.0
## Before the wave of a miniboss: a bit to leave, and 1.2 s with nothing.
const SILENCE_BEFORE: float = 1.5
## After the last one of its wave.
const SILENCE_AFTER: float = 2.2
const STILL: StringName = &"still"
const CALM: StringName = &"calm"
## From how much on there is each step after the first one, and how much less it takes to leave it.
const STEPS: Array[float] = [0.25, 0.45, 0.65]
const SLACK: float = 0.1
## What each thing adds, at its most, and in which wave the first one gets there.
const OF_WAVE: float = 0.4
const OF_ENEMIES: float = 0.35
const OF_HEALTH: float = 0.4
const LAST_WAVE: int = 10
## A mood of Score for each step. From LATE_WAVE on it is the other theme.
const FIGHT: Array[StringName] = [&"fight_1", &"fight_2", &"fight_3", &"fight_4"]
const LATE: Array[StringName] = [&"boss_1", &"boss_1", &"boss_2", &"boss_3"]
const LATE_WAVE: int = 11
const BOSS: Array[StringName] = [&"colossus_1", &"colossus_1", &"colossus_2", &"colossus_2"]
## A rain of scrap has none: what falls is heard.
const EVENTS: Dictionary[StringName, Array] = {
	&"blackout": [&"dark_1", &"dark_1", &"dark_2", &"dark_2"],
	&"low_gravity": [&"float_1", &"float_1", &"float_2", &"float_2"],
	&"swarm": [&"swarm_1", &"swarm_1", &"swarm_2", &"swarm_2"],
}


## All that it has to know.
class Moment:
	var wave: int = 1
	var alive: int = 0
	## Of the player, from 0 to 1.
	var health: float = 1.0
	## One of WaveDirector.EVENTS, or nothing.
	var event: StringName = &""
	var is_boss: bool = false
	## Nobody is left, or they are on their way to another place.
	var is_break: bool = false
	var break_left: float = 0.0
	var is_boss_next: bool = false


## What it asks for; nothing before the first moment.
var mood: StringName = &""

var _step: int = 0
var _since: float = 0.0
var _rested: float = 0.0


## Another run.
func reset() -> void:
	mood = &""
	_step = 0
	_since = 0.0
	_rested = 0.0


## The mood from now on.
func advance(delta: float, now: Moment) -> StringName:
	_since += delta
	_rested = _rested + delta if now.is_break else 0.0
	_climb(strain(now))
	var wanted: StringName = _wanted(now)
	if wanted == mood:
		return mood
	if mood.is_empty() or mood == STILL or wanted == STILL or _since >= LEAST_SECONDS:
		mood = wanted
		_since = 0.0
	return mood


## From 0 to 1, and a bit more in the worst of moments.
static func strain(now: Moment) -> float:
	return OF_WAVE * minf(float(now.wave - 1) / (LAST_WAVE - 1), 1.0) \
			+ OF_ENEMIES * minf(float(now.alive) / WaveDirector.MAX_ALIVE, 1.0) \
			+ OF_HEALTH * (1.0 - clampf(now.health, 0.0, 1.0))


## All the ones that it can ask for.
static func moods() -> Array[StringName]:
	var found: Array[StringName] = [STILL, CALM]
	for ladder: Array in [FIGHT, LATE, BOSS] + EVENTS.values():
		for one: StringName in ladder:
			if one not in found:
				found.append(one)
	return found


func _climb(value: float) -> void:
	while _step < STEPS.size() and value >= STEPS[_step]:
		_step += 1
	while _step > 0 and value < STEPS[_step - 1] - SLACK:
		_step -= 1


func _wanted(now: Moment) -> StringName:
	if now.is_break:
		if now.is_boss and _rested <= SILENCE_AFTER or now.is_boss_next and now.break_left <= SILENCE_BEFORE:
			return STILL
		return CALM
	if now.is_boss:
		return BOSS[_step]
	if EVENTS.has(now.event):
		return EVENTS[now.event][_step]
	return (LATE if now.wave >= LATE_WAVE else FIGHT)[_step]
