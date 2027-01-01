class_name GravityField
extends RefCounted
## What each kind of gravity does to a speed, without knowing whose it is.

## LIFT holds up in the air whatever comes into it. ZERO leaves everything adrift. HEAVY presses it down.
enum Kind { LIFT, ZERO, HEAVY }

## How fast it takes somebody up, and lets them come down to where it holds them, in m/s.
const RISE: float = 6.5
const SINK: float = 3.0
## How soon it gets to that speed, in m/s for each second.
const PUSH: float = 24.0
## For each metre that is left, in m/s.
const EASE: float = 2.4
## Whoever is held goes up and down a little, in metres and in turns for each second.
const BOB: float = 0.14
const BOB_RATE: float = 0.35
## Of something loose: how it is held to its height, without swinging for long.
const SPRING: float = 5.0
const DAMPING: float = 3.2
## What HEAVY adds to the fall, in times the usual one, and to what a launch from above does.
const HEAVY_FALL: float = 2.2
const HEAVY_BLOW: float = 1.5
## How steep a launch has to be for it.
const FROM_ABOVE: float = 0.12

## The BOB of now: the comfort mode takes it away.
static var bob: float = BOB


## The vertical speed of somebody in a LIFT or in ZERO after this tick. height: over the floor; hold: where it keeps them.
static func held_speed(speed: float, height: float, hold: float, strength: float, time: float, delta: float) -> float:
	var wanted: float = clampf((hold + bob * sin(time * TAU * BOB_RATE) - height) * EASE, -SINK, RISE)
	return move_toward(speed, wanted, PUSH * strength * delta)


## The vertical acceleration that holds a loose thing there, besides what cancels its weight.
static func hang(speed: float, height: float, hold: float) -> float:
	return clampf((hold - height) * SPRING - speed * DAMPING, -12.0, 12.0)


## What a launch through HEAVY is worth, by its way.
static func blow(way: Vector3) -> float:
	return HEAVY_BLOW if way.y < -FROM_ABOVE else 1.0


## The height at which one of those that hang stays, between two: its own, and always the same.
static func own_height(id: int, least: float, most: float) -> float:
	return lerpf(least, most, fposmod(id * 0.618034, 1.0))
