class_name StationSystems
extends RefCounted
## What the generator of each place makes work there, and its numbers, from data/station.json.
## And what is decided about them without looking at the game.

const PATH: String = "res://data/station.json"
## The fields of each system, besides its name, and the least and the most of each one.
## every: seconds between two times. wait: the same, of the tide. reach, near and far: metres. light and heavy: pieces.
const FIELDS: Dictionary[String, Dictionary] = {
	"defence": {"every": [0.2, 60.0], "damage": [0.0, 60.0], "reach": [1.0, 100.0]},
	"supply": {"every": [0.2, 60.0], "light": [0.0, 6.0], "heavy": [0.0, 3.0], "near": [2.0, 20.0], "far": [2.0, 20.0]},
	"weight": {"pace": [0.3, 1.0]},
	"repair": {"health": [0.0, 20.0]},
	"tide": {"wait": [6.0, 120.0], "damage": [0.0, 60.0]},
	"pulse": {"every": [0.2, 60.0], "reach": [1.0, 100.0], "push": [0.0, 40.0]},
}

## By place. Only what has no problems.
var _systems: Dictionary[StringName, Dictionary] = {}


static func load_default() -> StationSystems:
	return from_data(JSON.parse_string(FileAccess.get_file_as_string(PATH)))


## If anything is wrong, there is no system at all.
static func from_data(data: Variant) -> StationSystems:
	var systems: StationSystems = StationSystems.new()
	var wrong: PackedStringArray = problems(data)
	if not wrong.is_empty():
		push_error("The systems of the station: %s" % "; ".join(wrong))
		return systems
	for place: String in data as Dictionary:
		var system: Dictionary = (data[place] as Dictionary).duplicate()
		system["system"] = StringName(system["system"] as String)
		systems._systems[StringName(place)] = system
	return systems


## What is wrong with the contents of the file; empty if nothing is.
static func problems(data: Variant) -> PackedStringArray:
	var found: PackedStringArray = []
	if data is not Dictionary:
		return ["it is not a list of places"]
	for place: Variant in data as Dictionary:
		if place is not String or not (place as String).is_valid_ascii_identifier():
			found.append("%s is no name of a place" % place)
		elif data[place] is not Dictionary:
			found.append("%s: it says nothing" % place)
		else:
			_check(place, data[place], found)
	return found


static func _check(place: String, system: Dictionary, found: PackedStringArray) -> void:
	if system.get("system") is not String or not FIELDS.has(system["system"]):
		found.append("%s: unknown system" % place)
		return
	var fields: Dictionary = FIELDS[system["system"]]
	for field: Variant in system:
		if field is not String or (field != "system" and not fields.has(field)):
			found.append("%s: %s is not of its system" % [place, field])
	var count: int = found.size()
	for field: String in fields:
		var value: Variant = system.get(field)
		# NAN is in no range.
		if not (value is float or value is int) or not (value >= fields[field][0] and value <= fields[field][1]):
			found.append("%s: %s has to be from %s to %s" % [place, field, fields[field][0], fields[field][1]])
	if found.size() == count and system["system"] == "supply" and system["near"] >= system["far"]:
		found.append("%s: near has to be less than far" % place)


## {} for a place without any. "system" is its name.
func of(place: StringName) -> Dictionary:
	return _systems.get(place, {})


## Where the second door leads: a place that is open, and neither this one nor the one that the
## first door leads to. Empty if there is none. luck: from 0 to 1.
static func second_way(open: Array[StringName], now: StringName, next: StringName, luck: float) -> StringName:
	var others: Array[StringName] = open.filter(func(one: StringName) -> bool: return one != now and one != next)
	return &"" if others.is_empty() else others[clampi(int(luck * others.size()), 0, others.size() - 1)]


## If a generator takes a piece from who stands there. Any until it runs; then only what fits
## whole, so that it does not leave them without a shield for a second more.
static func takes(mass: float, charge: float, need: float, is_running: bool) -> bool:
	return charge < 1.0 and (not is_running or mass <= (1.0 - charge) * need)
