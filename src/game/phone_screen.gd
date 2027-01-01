class_name PhoneScreen
extends RefCounted
## How often the screen of an Android phone shows a new picture, and the limit of frames that goes with it.
##
## Android gives games 60 a second unless they ask for more, and the pacing of the engine keeps the rate that the
## screen had when its pictures were made. So for 120 it asks first, waits until the screen says so and makes them
## again; from then on, that pacing asks by itself. Whatever goes wrong, it stays at 60.

const FAST: int = 120
## A screen that gives this many counts as one of 120.
const FAST_RATE: float = 110.0
## Seconds that the screen has to answer, and for all to settle after a change.
const PATIENCE: float = 3.0
const SETTLE: float = 1.0

enum Step { IDLE, WAKING, ASKING, RELEASING }

## For Engine.max_fps.
var limit: int = FramePace.DEFAULT

var _wanted: int = FramePace.DEFAULT
## Of the screen when its pictures were made, and the most that it can give. Less than 1 if they are not known yet.
var _rate: float = 0.0
var _peak: float = 0.0
var _step: Step = Step.IDLE
var _time: float = 0.0


## The most that it can give, rounded. 60 if nobody knows.
func peak() -> int:
	if _peak < 1.0:
		_peak = maxf(_read_peak(), FramePace.DEFAULT)
	return roundi(_peak)


func is_fast() -> bool:
	return peak() >= FAST_RATE


func want(frames: int) -> void:
	if _rate < 1.0:
		_rate = _read_rate()
	_wanted = frames if frames < FAST or is_fast() else FramePace.DEFAULT
	if _step == Step.ASKING and _wanted < FAST:
		_ask(0.0)
		_step = Step.IDLE
	elif _step == Step.IDLE:
		_begin()
	limit = FramePace.phone_limit(_wanted, _rate)


## The frames a second that the game should hold now, or 0 while the screen changes.
func goal() -> float:
	return FramePace.phone_goal(_wanted, _rate) if _step == Step.IDLE else 0.0


## The game comes back: the pictures have been made again, at who knows what rate.
func wake() -> void:
	_go(Step.WAKING)


## Real seconds. True if the limit has to be given to the engine again.
func add(seconds: float) -> bool:
	if _step == Step.IDLE:
		return false
	_time += seconds
	if _step == Step.ASKING:
		if _read_rate() >= FAST_RATE:
			_renew()
			_go(Step.RELEASING)
			return true
		if _time >= PATIENCE:
			_ask(0.0)
			_step = Step.IDLE
	elif _time >= SETTLE:
		if _step == Step.RELEASING:
			_ask(0.0)
			_step = Step.IDLE
		else:
			_renew()
			_step = Step.IDLE
			_begin()
		return true
	return false


func _begin() -> void:
	if _wanted >= FAST and _rate < FAST_RATE:
		_ask(FAST)
		_go(Step.ASKING)


func _go(step: Step) -> void:
	_step = step
	_time = 0.0


func _renew() -> void:
	_rate = _read_rate()
	_remake()
	limit = FramePace.phone_limit(_wanted, _rate)


## The four that follow, alone, so that the tests can stand in for the phone.
func _read_rate() -> float:
	return DisplayServer.screen_get_refresh_rate()


func _read_peak() -> float:
	var activity: Object = _activity()
	var display: Object = activity.call(&"getDisplay") if activity != null else null
	if display == null:
		return 0.0
	var now: Object = display.call(&"getMode")
	var modes: Variant = display.call(&"getSupportedModes")
	var most: float = 0.0
	if now != null and modes is Array:
		for mode: Object in modes as Array:
			if mode.call(&"getPhysicalWidth") == now.call(&"getPhysicalWidth") \
					and mode.call(&"getPhysicalHeight") == now.call(&"getPhysicalHeight"):
				most = maxf(most, mode.call(&"getRefreshRate"))
	return most


## Only the thread of the window may touch it. 0 is to ask for nothing.
func _ask(rate: float) -> void:
	var activity: Object = _activity()
	var window: Object = activity.call(&"getWindow") if activity != null else null
	if window != null:
		var runtime: Object = Engine.get_singleton(&"AndroidRuntime")
		activity.call(&"runOnUiThread", runtime.call(&"createRunnableFromGodotCallable", _set_rate.bind(window, rate)))


## The engine makes them again when it is told the way to wait for the screen, even if it is the same.
func _remake() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.window_get_vsync_mode())


static func _set_rate(window: Object, rate: float) -> void:
	var attributes: Object = window.call(&"getAttributes")
	if attributes != null:
		attributes.set(&"preferredRefreshRate", rate)
		window.call(&"setAttributes", attributes)


static func _activity() -> Object:
	if not Engine.has_singleton(&"AndroidRuntime"):
		return null
	return Engine.get_singleton(&"AndroidRuntime").call(&"getActivity")
