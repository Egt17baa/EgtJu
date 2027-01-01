class_name Rooms
extends RefCounted
## How each place answers. How much of it is heard is in AudioDirector.PLACES; here, of what kind it is:
## a tin can, a hall whose far wall takes its time, a garden that swallows it all.

## By the name of the class of each place: size, how soon its high notes die, milliseconds until its first
## echo (20 to 500), how much of it comes back again, how thin it is (0 keeps all the bass) and how wide.
const KINDS: Dictionary[StringName, Array] = {
	# Small, of painted metal: it rings and it is over.
	&"Dock": [0.35, 0.22, 20.0, 0.35, 0.35, 0.6],
	# Long, with cargo on one side and glass on the other.
	&"CargoDeck": [0.62, 0.55, 38.0, 0.3, 0.22, 0.8],
	# Round and as deep as it is high: the bass goes down the pit and comes back.
	&"Reactor": [0.76, 0.46, 56.0, 0.3, 0.14, 0.9],
	# The largest, and open to space at one end.
	&"Hangar": [0.94, 0.68, 105.0, 0.25, 0.28, 1.0],
	# High and of glass, but full of leaves.
	&"Yard": [0.7, 0.62, 66.0, 0.2, 0.24, 1.0],
	# Earth, leaves and cloth.
	&"Plaza": [0.5, 0.92, 62.0, 0.1, 0.2, 1.0],
	# There is nothing to answer.
	&"Beach": [0.2, 1.0, 20.0, 0.0, 0.0, 0.0], &"Outside": [0.2, 1.0, 20.0, 0.0, 0.0, 0.0],
}
const ANY: Array = [0.6, 0.6, 30.0, 0.3, 0.25, 0.8]
## With no air, only what goes through the floor is heard.
const AIRLESS: Array[StringName] = [&"Beach", &"Outside"]


class Room:
	var size: float
	var damping: float
	var first_ms: float
	var again: float
	var thin: float
	var spread: float


static func of(place: StringName) -> Room:
	var about: Array = KINDS.get(place, ANY)
	var room: Room = Room.new()
	room.size = about[0]
	room.damping = about[1]
	room.first_ms = about[2]
	room.again = about[3]
	room.thin = about[4]
	room.spread = about[5]
	return room


static func is_airless(place: StringName) -> bool:
	return place in AIRLESS
