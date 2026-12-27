class_name Difficulty
extends RefCounted
## How hard a fight is. All that a level changes is in this table: nobody else has numbers
## that depend on it. MEDIUM is the game as it was before there were levels, to the last bit.

enum Level { EASY, MEDIUM_EASY, MEDIUM, MEDIUM_HARD, HARD }

## Their keys in Texts.
const NAMES: Array[String] = ["difficulty.easy", "difficulty.medium_easy", "difficulty.medium",
		"difficulty.medium_hard", "difficulty.hard"]
## By level: what the damage that enemies do is multiplied by, the time that they warn, the
## time between two of their attacks, their health, and how many robots can aim at
## once: with 1, nothing else aims meanwhile; if not, the drones do not count.
const DAMAGE: Array[float] = [0.4, 0.7, 1.0, 1.3, 1.8]
const WARNING: Array[float] = [1.5, 1.2, 1.0, 0.88, 0.75]
const REST: Array[float] = [1.5, 1.2, 1.0, 0.8, 0.65]
const HEALTH: Array[float] = [0.8, 0.9, 1.0, 1.1, 1.2]
const AIMING: Array[int] = [1, 2, 2, 2, 3]
## Nobody reacts sooner.
const LEAST_WARNING: float = 0.5
## What a full glove and a single finger need to get out of the middle of a red circle, and
## away from the feet of the guardian, with a third of a second to notice.
const LEAST_ESCAPE: float = 0.9
## Out of two circles at once, one of them ahead.
const LEAST_DODGE: float = 1.1
const LEAST_RETREAT: float = 1.35

var level: int
var damage: float
var warning: float
var rest: float
var health: float
var aiming: int


func _init(chosen: int = Level.MEDIUM) -> void:
	level = clampi(chosen, Level.EASY, Level.HARD)
	damage = DAMAGE[level]
	warning = WARNING[level]
	rest = REST[level]
	health = HEALTH[level]
	aiming = AIMING[level]


func title() -> String:
	return Texts.of(NAMES[level])


## How long it warns, of what it does in MEDIUM. No level goes below least, unless that one
## already did.
func warned(seconds: float, least: float = LEAST_WARNING) -> float:
	return maxf(seconds * warning, minf(seconds, least))
