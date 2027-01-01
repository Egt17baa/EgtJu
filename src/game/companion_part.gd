class_name CompanionPart
extends RefCounted
## What the companion is told to do for a while, in place of what it would want: see Companion.take_part(). Whoever gives it
## keeps it, and changes it as it goes.

## Where to go, straight and through anything, and how fast whatever it goes along with moves.
var at: Vector3 = Vector3.ZERO
var carried: Vector3 = Vector3.ZERO
## As in CompanionBody. Vector3.INF for nowhere.
var look: Vector3 = Vector3.INF
var point: Vector3 = Vector3.INF
var mood: StringName = &"calm"
## It is there, and it is not seen yet.
var is_hidden: bool = false
## Instead of taking its time.
var is_hurried: bool = false
