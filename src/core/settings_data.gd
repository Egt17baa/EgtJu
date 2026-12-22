class_name SettingsData
extends RefCounted
## The settings a player can change, always within their limits.

enum Quality { LOW, MEDIUM, HIGH }

const MIN_SENSITIVITY: float = 0.2
const MAX_SENSITIVITY: float = 3.0
const DEFAULT_VOLUME: float = 0.8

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


static func default_quality() -> int:
	return Quality.MEDIUM if OS.has_feature("mobile") else Quality.HIGH


func to_dict() -> Dictionary:
	return {
		"quality": quality,
		"reduce_flashes": reduce_flashes,
		"sensitivity": sensitivity,
		"volume": volume,
		"music_volume": music_volume,
		"voice_volume": voice_volume,
	}


## Whatever is missing, of another type or out of range keeps its default.
static func from_dict(d: Dictionary) -> SettingsData:
	var data: SettingsData = SettingsData.new()
	var saved_quality: Variant = d.get("quality")
	if saved_quality is int and saved_quality >= Quality.LOW and saved_quality <= Quality.HIGH:
		data.quality = saved_quality
	var saved_flashes: Variant = d.get("reduce_flashes")
	if saved_flashes is bool:
		data.reduce_flashes = saved_flashes
	data.sensitivity = _number(d.get("sensitivity"), MIN_SENSITIVITY, MAX_SENSITIVITY, data.sensitivity)
	data.volume = _number(d.get("volume"), 0.0, 1.0, data.volume)
	data.music_volume = _number(d.get("music_volume"), 0.0, 1.0, data.music_volume)
	data.voice_volume = _number(d.get("voice_volume"), 0.0, 1.0, data.voice_volume)
	return data


static func _number(value: Variant, least: float, most: float, otherwise: float) -> float:
	if not (value is float or value is int):
		return otherwise
	var number: float = value
	return number if number >= least and number <= most else otherwise
