class_name CompanionRules
extends RefCounted
## All the numbers of the companion, from data/companion.json, in groups.

const PATH: String = "res://data/companion.json"
## The fields of each group, all of them needed, and the least and the most of each one. Seconds, metres and
## parts from 0 to 1. Of its spots, side, up, back and ahead are from the feet of the player.
const FIELDS: Dictionary[String, Dictionary] = {
	# margin: how much better another wish has to be.
	"think": {"every": [0.1, 2.0], "margin": [0.0, 0.5]},
	# How much it wants each thing; danger is added to warn with the greatest threat.
	"wish": {"follow": [0.01, 1.0], "rest": [0.0, 1.0], "investigate": [0.0, 1.0], "fetch": [0.0, 1.0], "show": [0.0, 1.0],
			"warn": [0.0, 1.0], "danger": [0.0, 1.0], "hide": [0.0, 1.0]},
	# How stiffly it goes where it wants, calm and in a hurry; the most that it flies, next to the player, and how much that
	# changes, per second; from how far, and after how long behind something, it jumps back.
	"move": {"calm": [1.0, 15.0], "hurry": [1.0, 15.0], "fastest": [5.0, 40.0], "sharpest": [20.0, 1000.0], "far": [10.0, 60.0], "lost": [0.1, 10.0]},
	# Of the line of the crosshair: how far to the right it passes, what is left free at each side and how much that grows ahead.
	# eye: how far behind the player the camera is. goal: what is left free of the way to where they have to go.
	# under: how high it goes from one side to the other.
	"aim": {"line": [0.0, 3.0], "gap": [0.5, 4.0], "slope": [0.0, 1.0], "eye": [1.0, 20.0], "goal": [0.0, 3.0],
			"under": [0.3, 3.0]},
	# How it goes along with a stranger and with a friend. glance: between two looks at the player.
	"shy": {"side": [0.5, 4.0], "up": [1.0, 4.0], "back": [-2.0, 2.0], "glance": [1.0, 120.0]},
	"close": {"side": [0.5, 4.0], "up": [1.0, 4.0], "back": [-2.0, 2.0], "glance": [1.0, 120.0]},
	# lead: before the enemy begins to aim, and more of what it fears, which is all after fear_at falls. Then what a danger
	# is made of; how long it points at one that does nothing, and leaves it alone.
	# better: how much worse another one has to be to leave this one. gap: between two warnings that are told, and again: of the
	# same enemy.
	"warn": {"lead": [0.0, 5.0], "fear_lead": [0.0, 5.0], "fear_at": [1.0, 50.0], "kind": [0.0, 1.0], "soon": [0.0, 1.0],
			"now": [0.0, 1.0], "fear": [0.0, 1.0], "hold": [0.5, 20.0], "rest": [0.0, 60.0],
			"better": [0.0, 1.0], "gap": [0.0, 60.0], "again": [0.0, 60.0], "side": [0.5, 4.0], "up": [1.0, 4.0]},
	# How dangerous each one is.
	"kinds": {"gnat": [0.0, 1.0], "drone": [0.0, 1.0], "escort": [0.0, 1.0], "walker": [0.0, 1.0], "sniper": [0.0, 1.0],
			"hunter": [0.0, 1.0], "miniboss": [0.0, 1.0]},
	# little: the load of who needs it. calm: since anybody pressed. A piece from least to reach, and dare more with a friend.
	"fetch": {"every": [1.0, 600.0], "little": [0.0, 1.0], "calm": [0.0, 30.0], "least": [1.0, 20.0], "reach": [2.0, 30.0],
			"dare": [0.0, 20.0], "heaviest": [1.0, 20.0], "patience": [1.0, 30.0]},
	# plenty: the load that is worth the way, and how much less where they heed it, which is all after sure_at times.
	# most: times on each visit. astray: without getting any nearer to the goal of the story.
	"show": {"plenty": [0.0, 1.0], "sooner": [0.0, 1.0], "sure_at": [1.0, 50.0], "every": [1.0, 600.0], "most": [0.0, 20.0],
			"seconds": [0.5, 20.0], "ahead": [0.5, 4.0], "up": [1.0, 4.0],
			"astray": [1.0, 600.0]},
	# How many things it looks at in a new place, and in one that it knows well. away: from each one.
	"investigate": {"calm": [0.0, 60.0], "seconds": [0.5, 20.0], "patience": [1.0, 30.0], "reach": [2.0, 30.0], "most": [0.0, 50.0],
			"least": [0.0, 50.0], "away": [0.3, 5.0]},
	# reach: over the radius of the blast, and dare less with a friend.
	"hide": {"seconds": [0.1, 10.0], "reach": [0.0, 20.0], "dare": [0.0, 20.0], "behind": [0.3, 3.0], "up": [1.0, 4.0]},
	"rest": {"calm": [1.0, 300.0], "side": [0.5, 4.0], "up": [1.0, 4.0]},
	# What it grows with each thing. cheer: from this bond on it is glad.
	"bond": {"minute": [0.0, 0.1], "run": [0.0, 0.1], "wave": [0.0, 0.1], "warned": [0.0, 0.1], "fetched": [0.0, 0.1],
			"started": [0.0, 0.1], "levels": [1.0, 20.0], "cheer": [0.0, 1.0], "cheer_seconds": [0.1, 10.0]},
	"text": {"every": [1.0, 3600.0], "seconds": [0.5, 10.0]},
}
## In "steps": how it is in each type of step of the story, and in the ones that are not there, by DEFAULT. PRESENT does all it
## can; STILL only goes along, without a gesture or a word; AWAY is not there. A step can say another one: see StoryCheck.
const STEPS: String = "steps"
const DEFAULT: String = "default"
const PRESENT: StringName = &"present"
const STILL: StringName = &"still"
const AWAY: StringName = &"away"
const MANNERS: Array[StringName] = [PRESENT, STILL, AWAY]

var _groups: Dictionary[StringName, Dictionary] = {}


static func load_default() -> CompanionRules:
	return from_data(JSON.parse_string(FileAccess.get_file_as_string(PATH)))


## If anything is wrong there are none, and there is no companion.
static func from_data(data: Variant) -> CompanionRules:
	var rules: CompanionRules = CompanionRules.new()
	var wrong: PackedStringArray = problems(data)
	if not wrong.is_empty():
		push_error("The companion: %s" % "; ".join(wrong))
		return rules
	for group: String in data as Dictionary:
		rules._groups[StringName(group)] = data[group]
	return rules


## What is wrong with the contents of the file; empty if nothing is.
static func problems(data: Variant) -> PackedStringArray:
	if data is not Dictionary:
		return ["it is not a list of groups"]
	var found: PackedStringArray = []
	for group: Variant in data as Dictionary:
		if group is not String or not (FIELDS.has(group) or group == STEPS):
			found.append("%s is no group" % group)
	for group: String in FIELDS:
		if (data as Dictionary).get(group) is not Dictionary:
			found.append("%s is missing" % group)
		else:
			_check(group, data[group], found)
	_check_steps((data as Dictionary).get(STEPS), found)
	return found


static func _check(group: String, values: Dictionary, found: PackedStringArray) -> void:
	var fields: Dictionary = FIELDS[group]
	for field: Variant in values:
		if field is not String or not fields.has(field):
			found.append("%s: %s is not of its group" % [group, field])
	for field: String in fields:
		var value: Variant = values.get(field)
		# NAN is in no range.
		if not (value is float or value is int) or not (value >= fields[field][0] and value <= fields[field][1]):
			found.append("%s: %s has to be from %s to %s" % [group, field, fields[field][0], fields[field][1]])


static func _check_steps(steps: Variant, found: PackedStringArray) -> void:
	if steps is not Dictionary or not (steps as Dictionary).has(DEFAULT):
		found.append("%s is missing, or its %s" % [STEPS, DEFAULT])
		return
	for type: Variant in steps as Dictionary:
		if type is not String or steps[type] is not String or StringName(steps[type] as String) not in MANNERS:
			found.append("%s: %s has to be one of %s" % [STEPS, type, MANNERS])


func is_valid() -> bool:
	return not _groups.is_empty()


## The numbers of a group, by their name; {} if there is none.
func of(group: StringName) -> Dictionary:
	return _groups.get(group, {})


## One of MANNERS, for a type of step of the story.
func manner(type: StringName) -> StringName:
	var steps: Dictionary = of(&"steps")
	return StringName(steps.get(String(type), steps.get(DEFAULT, AWAY)) as String)
