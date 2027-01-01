class_name FramePace
extends RefCounted
## How many frames a second a computer draws: no more than the player wants, evenly for its screen, and few when
## nobody looks. A phone only has the three limits: see PhoneScreen.

## What can be chosen. 0 is as many as the screen shows.
const LIMITS: Array[int] = [30, 60, 120, 0]
const DEFAULT: int = 60
const PHONE_LIMITS: Array[int] = [30, 60, 120]
## What a phone that is asked for 120 should hold: a smaller picture is worth it to get near, but not to have them all.
const FAST_GOAL: float = 100.0
## In the menus and in the pause, where almost nothing moves.
const STILL: int = 30
## With another window in front. Enough for the clock of the engine: it does no more than 8 ticks of 60 in a frame,
## and with fewer frames than this it would lose time.
const AWAY: int = 10
## The frames may be this much faster than what was asked for, so that the screen shows them evenly.
const EVEN: float = 1.25
## Where the screen itself sets the pace, the limit only watches from a little further. With both of them at the same
## number, one frame would be lost every now and then.
const MARGIN: float = 1.05


## For Engine.max_fps, where 0 is no limit. refresh: of the screen, or less than 1 if it is not known.
static func limit(wanted: int, refresh: float) -> int:
	if wanted <= 0:
		return 0
	if refresh < 1.0:
		return wanted
	var rate: float = even(wanted, refresh)
	return ceili(rate * MARGIN if rate == refresh else rate)


## The frames a second nearest to those that a screen shows with each one staying for as long as the others: of 144
## times a second, 72 and not 60, which would stay two and three times in turns.
static func even(wanted: int, refresh: float) -> float:
	var times: int = maxi(roundi(refresh / wanted), 1)
	if refresh / times > wanted * EVEN:
		times += 1
	return refresh / times


## The frames a second that it should hold, to know if it is late. Never more than 60: the
## picture is not made worse to reach 120.
static func goal(wanted: int, refresh: float) -> float:
	if refresh < 1.0:
		return mini(wanted, DEFAULT) if wanted > 0 else DEFAULT
	return even(mini(wanted, DEFAULT), refresh) if wanted > 0 else minf(refresh, DEFAULT)


## The same for a phone, which changes the rate of its screen by itself. rate: the one that it had when its pictures
## were made.
static func phone_limit(wanted: int, rate: float) -> int:
	return wanted if rate < 1.0 or wanted < rate / MARGIN else ceili(rate * MARGIN)


## What it should hold, to know if it is late: see goal(). Never more than its limit.
static func phone_goal(wanted: int, rate: float) -> float:
	if wanted > DEFAULT and rate >= PhoneScreen.FAST_RATE:
		return FAST_GOAL
	var most: int = mini(wanted, DEFAULT)
	return minf(even(most, rate), most) if rate >= 1.0 else float(most)
