class_name SettingsData
extends RefCounted
## The settings a player can change, always within their limits.

enum Quality { LOW, MEDIUM, HIGH }
## What the player plays with. With only one, or with both on the keys and no mouse, the game does the rest: see Assist.
enum Hands { BOTH, LEFT, RIGHT, KEYS }

const MIN_SENSITIVITY: float = 0.2
const MAX_SENSITIVITY: float = 3.0
const DEFAULT_VOLUME: float = 0.8
const MIN_BUTTON_SCALE: float = 0.8
const MAX_BUTTON_SCALE: float = 1.5

var quality: int = default_quality():
	set(value):
		quality = clampi(value, Quality.LOW, Quality.HIGH)
var reduce_flashes: bool = false
var sensitivity: float = 1.0:
	set(value):
		if is_finite(value):
			sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
var volume: float = DEFAULT_VOLUME:
	set(value):
		if is_finite(value):
			volume = clampf(value, 0.0, 1.0)
## Of the music and of the voices, on top of the other one.
var music_volume: float = 1.0:
	set(value):
		if is_finite(value):
			music_volume = clampf(value, 0.0, 1.0)
var voice_volume: float = 1.0:
	set(value):
		if is_finite(value):
			voice_volume = clampf(value, 0.0, 1.0)

## One of Texts.LANGUAGES: Spanish until they say so, whatever the system speaks.
var language: String = Texts.LANGUAGES[0]:
	set(value):
		if value in Texts.LANGUAGES:
			language = value
var hands: int = Hands.BOTH:
	set(value):
		hands = clampi(value, Hands.BOTH, Hands.KEYS)
## They have already said which ones.
var hands_asked: bool = false
var auto_launch: bool = false
## Of the touch buttons, with both hands.
var button_scale: float = 1.0:
	set(value):
		if is_finite(value):
			button_scale = clampf(value, MIN_BUTTON_SCALE, MAX_BUTTON_SCALE)
## The touch buttons on the left, and moving on the right.
var swap_sides: bool = false
## Of a phone. Not until they say so.
var vibration: bool = false
## A Difficulty.Level: the last one that they chose, in any mode.
var difficulty: int = Difficulty.Level.MEDIUM:
	set(value):
		difficulty = clampi(value, Difficulty.Level.EASY, Difficulty.Level.HARD)
## Only on a computer: the whole screen, one of FramePace.LIMITS, and if the game may draw itself smaller when it is late.
var full_screen: bool = true
var frame_limit: int = default_frame_limit():
	set(value):
		if value in FramePace.LIMITS:
			frame_limit = value
var auto_resolution: bool = default_auto_resolution()


static func default_quality() -> Quality:
	if OS.has_feature("mobile"):
		return Quality.MEDIUM
	return quality_for(RenderingServer.get_video_adapter_type(), RenderingServer.get_current_rendering_driver_name())


## The first time on a computer: high is only for graphics of their own. What Direct3D 12 says is not trusted: it
## takes for one of those any that has some memory apart, and that is nearly all the ones that come in a processor.
## It is what is left when Vulkan does not work.
static func quality_for(graphics: RenderingDevice.DeviceType, driver: String) -> Quality:
	return Quality.HIGH if graphics == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU and driver != "d3d12" else Quality.MEDIUM


## The first time on a computer: with graphics of their own, as many as the screen shows.
static func default_frame_limit() -> int:
	if OS.has_feature("mobile"):
		return FramePace.DEFAULT
	return limit_for(RenderingServer.get_video_adapter_type(), RenderingServer.get_current_rendering_driver_name())


## The same graphics are the ones that get high and the ones that need no limit.
static func limit_for(graphics: RenderingDevice.DeviceType, driver: String) -> int:
	return 0 if quality_for(graphics, driver) == Quality.HIGH else FramePace.DEFAULT


static func default_auto_resolution() -> bool:
	return not OS.has_feature("mobile") and default_quality() != Quality.HIGH


## Nothing but moving and launching, with one hand or with the two of them on the keys.
func is_one_handed() -> bool:
	return hands != Hands.BOTH


## What the player plays with, as DialogueScript.hint() names it.
func controls(is_touch: bool) -> String:
	if is_one_handed():
		return "one_finger" if is_touch else {Hands.LEFT: "keys_left", Hands.RIGHT: "keys_right", Hands.KEYS: "keys"}[hands]
	if is_touch:
		return "touch_swapped" if swap_sides else "touch"
	return "desktop"


func to_dict() -> Dictionary:
	return {
		"language": language,
		"quality": quality,
		"reduce_flashes": reduce_flashes,
		"sensitivity": sensitivity,
		"volume": volume,
		"music_volume": music_volume,
		"voice_volume": voice_volume,
		"hands": hands,
		"hands_asked": hands_asked,
		"auto_launch": auto_launch,
		"button_scale": button_scale,
		"swap_sides": swap_sides,
		"vibration": vibration,
		"difficulty": difficulty,
		"full_screen": full_screen,
		"frame_limit": frame_limit,
		"auto_resolution": auto_resolution,
	}


## Whatever is missing, of another type or out of range keeps its default.
static func from_dict(d: Dictionary) -> SettingsData:
	var data: SettingsData = SettingsData.new()
	if d.get("language") is String:
		data.language = d["language"]
	var saved_quality: Variant = d.get("quality")
	if saved_quality is int and saved_quality >= Quality.LOW and saved_quality <= Quality.HIGH:
		data.quality = saved_quality
	var saved_hands: Variant = d.get("hands")
	if saved_hands is int and saved_hands >= Hands.BOTH and saved_hands <= Hands.KEYS:
		data.hands = saved_hands
	var saved_difficulty: Variant = d.get("difficulty")
	if saved_difficulty is int and saved_difficulty >= Difficulty.Level.EASY and saved_difficulty <= Difficulty.Level.HARD:
		data.difficulty = saved_difficulty
	var saved_limit: Variant = d.get("frame_limit")
	if saved_limit is int:
		data.frame_limit = saved_limit
	for key: String in ["reduce_flashes", "hands_asked", "auto_launch", "swap_sides", "vibration",
			"full_screen", "auto_resolution"]:
		if d.get(key) is bool:
			data.set(key, d[key])
	data.sensitivity = _number(d.get("sensitivity"), MIN_SENSITIVITY, MAX_SENSITIVITY, data.sensitivity)
	data.volume = _number(d.get("volume"), 0.0, 1.0, data.volume)
	data.music_volume = _number(d.get("music_volume"), 0.0, 1.0, data.music_volume)
	data.voice_volume = _number(d.get("voice_volume"), 0.0, 1.0, data.voice_volume)
	data.button_scale = _number(d.get("button_scale"), MIN_BUTTON_SCALE, MAX_BUTTON_SCALE, data.button_scale)
	return data


static func _number(value: Variant, least: float, most: float, otherwise: float) -> float:
	if not (value is float or value is int):
		return otherwise
	var number: float = value
	return number if number >= least and number <= most else otherwise
