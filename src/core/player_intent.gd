class_name PlayerIntent
extends RefCounted
## What a player wants to do this tick, whoever decides it: touch, keyboard, bot or network.

## x is right and y is forward; its length is at most 1.
var move: Vector2 = Vector2.ZERO
## Camera turn of this tick, in radians.
var look: Vector2 = Vector2.ZERO
## Turn made since this tick, which the next one will bring in its look. Only
## for showing it right away: the rules of the game must not use it.
var pending_look: Vector2 = Vector2.ZERO
var absorb: bool = false
var launch: bool = false


func clear() -> void:
	move = Vector2.ZERO
	look = Vector2.ZERO
	pending_look = Vector2.ZERO
	absorb = false
	launch = false
