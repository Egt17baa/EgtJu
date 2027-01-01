class_name CompanionMind
extends RefCounted
## What the companion wants to do, and how its memory changes it. It knows nothing about the game: Companion tells it what
## there is to see, and does what it wants. The spots are in the space of the player, from their feet: to the right, up and back.

enum Wish { FOLLOW, WARN, FETCH, SHOW, INVESTIGATE, HIDE, REST }

## Nobody is behind the player further than this: the camera is there.
const MOST_BACK: float = 0.6
## Over how high it goes under the crosshair, from where on it may cross.
const LOW_ENOUGH: float = 0.5
## Where it lets a piece fall.
const DROP: Vector3 = Vector3(-1.4, 1.6, -0.9)
## Of a kind that is not in the file.
const UNKNOWN_KIND: float = 0.5
## Absorbs the rounding error of adding up the bond.
const EPSILON: float = 0.000001


## What it sees now. One is enough: it is written again each time.
class View:
	## It is not the moment for anything else than going along.
	var is_still: bool = false
	## From 0, none, to 1, of the worst enemy out of sight. See danger().
	var threat: float = 0.0
	var is_blast_near: bool = false
	## There is a piece to bring to who needs it, or on its way.
	var can_fetch: bool = false
	var can_show: bool = false
	## There is something here to look at.
	var has_sight: bool = false
	## For how long nobody has seen the player.
	var quiet: float = 0.0


var rules: CompanionRules
var memory: CompanionMemory
var wish: Wish = Wish.FOLLOW


func _init(all_rules: CompanionRules, its_memory: CompanionMemory) -> void:
	rules = all_rules
	memory = its_memory


## Keeps what it was doing unless something else is clearly better.
func decide(view: View) -> Wish:
	var best: Wish = Wish.FOLLOW
	var most: float = 0.0
	for one: int in Wish.size():
		var worth: float = score(one as Wish, view)
		if worth > most:
			most = worth
			best = one as Wish
	var now: float = score(wish, view)
	if now <= 0.0 or most > now + rules.of(&"think")["margin"]:
		wish = best
	return wish


## How much it wants something; 0 if it makes no sense now.
func score(of: Wish, view: View) -> float:
	var wishes: Dictionary = rules.of(&"wish")
	if of == Wish.FOLLOW:
		return wishes["follow"]
	if view.is_still:
		return 0.0
	match of:
		Wish.WARN:
			return wishes["warn"] + wishes["danger"] * view.threat if view.threat > 0.0 else 0.0
		Wish.HIDE:
			return wishes["hide"] if view.is_blast_near else 0.0
		Wish.FETCH:
			return wishes["fetch"] if view.can_fetch else 0.0
		Wish.SHOW:
			return wishes["show"] if view.can_show else 0.0
		Wish.INVESTIGATE:
			return wishes["investigate"] if view.has_sight and view.quiet >= rules.of(&"investigate")["calm"] else 0.0
		Wish.REST:
			return wishes["rest"] if view.quiet >= rules.of(&"rest")["calm"] else 0.0
	return 0.0


# ---- What it remembers

## From 0 to 1, how much it fears a kind for what it did to the player.
func fear(kind: StringName) -> float:
	return minf(memory.count(&"down", kind) / float(rules.of(&"warn")["fear_at"]), 1.0)


## From 0 to 1, of an enemy that begins to aim in so many seconds, or that is aiming. 0 if there is time.
func danger(kind: StringName, seconds: float, is_aiming: bool) -> float:
	var warn: Dictionary = rules.of(&"warn")
	var feared: float = fear(kind)
	var lead: float = warn["lead"] + warn["fear_lead"] * feared
	if not is_aiming and seconds > lead:
		return 0.0
	var soon: float = 1.0 if is_aiming or lead <= 0.0 else 1.0 - seconds / lead
	return minf(warn["kind"] * rules.of(&"kinds").get(kind, UNKNOWN_KIND) + warn["soon"] * soon + warn["fear"] * feared
			+ (warn["now"] if is_aiming else 0.0), 1.0)


## The generator of a place, for who carries that part of what they can.
func is_worth_showing(what: StringName, carried: float) -> bool:
	var show: Dictionary = rules.of(&"show")
	var trust: float = minf(memory.count(&"heeded", what) / float(show["sure_at"]), 1.0)
	return carried >= show["plenty"] - show["sooner"] * trust and not do_they_know(what)


## They have always done it without being told.
func do_they_know(what: StringName) -> bool:
	return memory.count(&"alone", what) >= rules.of(&"show")["sure_at"] and memory.count(&"alone", what) > memory.count(&"heeded", what)


## How many things it looks at on this visit, which is already noted.
func sights_in(place: StringName) -> int:
	var investigate: Dictionary = rules.of(&"investigate")
	return int(maxf(investigate["most"] - maxi(memory.count(&"visited", place) - 1, 0), investigate["least"]))


## How many steps of the bond there have been.
func level() -> int:
	return int(memory.bond * rules.of(&"bond")["levels"] + EPSILON)


func cheers() -> bool:
	return memory.bond >= rules.of(&"bond")["cheer"]


func glance_seconds() -> float:
	return _by_bond("glance")


func fetch_reach() -> float:
	return rules.of(&"fetch")["reach"] + rules.of(&"fetch")["dare"] * memory.bond


## Over the radius of a blast.
func blast_reach() -> float:
	return maxf(rules.of(&"hide")["reach"] - rules.of(&"hide")["dare"] * memory.bond, 0.0)


# ---- Where it goes

func follow_spot() -> Vector3:
	return clear_of_aim(Vector3(-_by_bond("side"), _by_bond("up"), _by_bond("back")))


func rest_spot() -> Vector3:
	return clear_of_aim(Vector3(-float(rules.of(&"rest")["side"]), rules.of(&"rest")["up"], 0.0))


func drop_spot() -> Vector3:
	return clear_of_aim(DROP)


## way: to the enemy, over the floor.
func warn_spot(way: Vector3) -> Vector3:
	var side: float = rules.of(&"warn")["side"]
	return clear_of_aim(Vector3(side if way.x > 0.0 else -side, rules.of(&"warn")["up"], way.z))


## way: to what there is to see, over the floor.
func show_spot(way: Vector3) -> Vector3:
	var show: Dictionary = rules.of(&"show")
	return clear_of_aim(Vector3(way.x * show["ahead"], show["up"], way.z * show["ahead"]))


## way: to the blast, over the floor.
func hide_spot(way: Vector3) -> Vector3:
	var hide: Dictionary = rules.of(&"hide")
	return clear_of_aim(Vector3(-way.x * hide["behind"], hide["up"], -way.z * hide["behind"]))


## The nearest one that leaves the crosshair, and what is under it, free: whatever the camera looks up or down, it turns
## around a line that passes so far to the right of the player.
func clear_of_aim(spot: Vector3) -> Vector3:
	var aim: Dictionary = rules.of(&"aim")
	spot.z = minf(spot.z, MOST_BACK)
	var gap: float = aim["gap"] + aim["slope"] * maxf(-spot.z, 0.0)
	var line: float = aim["line"]
	spot.x = maxf(spot.x, line + gap) if spot.x > line else minf(spot.x, line - gap)
	return spot


## The nearest one that does not cover the place where they have to go, seen from the camera.
func clear_of_goal(spot: Vector3, goal: Vector3) -> Vector3:
	var aim: Dictionary = rules.of(&"aim")
	var eye: float = aim["eye"]
	if not goal.is_finite() or goal.z >= spot.z or spot.z >= eye:
		return spot
	var line: float = aim["line"]
	var over: float = line + (goal.x - line) * (eye - spot.z) / (eye - goal.z)
	if absf(spot.x - over) < aim["goal"]:
		spot.x = over + aim["goal"] * (1.0 if spot.x > line else -1.0)
	return spot


## If it has to go to the other side of the crosshair from where it is now, it does it low and behind the player.
func clear_of_the_way(spot: Vector3, now: Vector3) -> Vector3:
	var aim: Dictionary = rules.of(&"aim")
	if (spot.x > aim["line"]) != (now.x > aim["line"]):
		if now.y > aim["under"] + LOW_ENOUGH:
			# First down, on its own side.
			spot.x = aim["line"] + aim["gap"] * (1.0 if now.x > aim["line"] else -1.0)
		spot.y = aim["under"]
		spot.z = MOST_BACK
	return spot


func _by_bond(field: String) -> float:
	return lerpf(rules.of(&"shy")[field], rules.of(&"close")[field], memory.bond)
