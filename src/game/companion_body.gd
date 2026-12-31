@abstract
class_name CompanionBody
extends Node3D
## What is seen of the companion. It decides nothing: Companion moves it and tells it these four things. Its origin is
## the middle of its body, and it looks to its -Z.

## How it feels: calm, alert, eager, proud, curious, scared, sleepy or happy.
@abstract func show_mood(mood: StringName) -> void


## A point to look at. Vector3.INF for nowhere in particular.
@abstract func look_at_point(at: Vector3) -> void


## A point to show to the player. Vector3.INF for none.
@abstract func point_at(at: Vector3) -> void


## The piece that hangs from it, which the companion moves. null for none.
@abstract func carry(piece: Debris) -> void
