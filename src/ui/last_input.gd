class_name LastInput
extends RefCounted
## What the player is using now, on any device: a phone can have a gamepad. The menus
## show the focus, and some buttons their key, only to those who use keys.

enum Kind { TOUCH, KEYBOARD, GAMEPAD }

## How far a stick has to go to count as used.
const STICK: float = 0.5
## A phone has these too, and they are not for the game.
const SYSTEM_KEYS: Array[Key] = [KEY_BACK, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE]

static var kind: Kind = Kind.KEYBOARD
## The one that leaves a scene: it depends on the hand.
static var skip_key: String = "Tab"


## True if it has changed with this event.
static func note(event: InputEvent) -> bool:
	var before: Kind = kind
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	var key: InputEventKey = event as InputEventKey
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if event is InputEventScreenTouch:
		kind = Kind.TOUCH
	elif event is InputEventMouseButton or key != null and key.keycode not in SYSTEM_KEYS:
		kind = Kind.KEYBOARD
	elif event is InputEventJoypadButton or stick != null and absf(stick.axis_value) > STICK:
		kind = Kind.GAMEPAD
	return kind != before


## A finger does not need to see which button a key would press.
static func hides_focus() -> bool:
	return kind == Kind.TOUCH


## A text with the key that does the same, for those who use keys.
static func with_key(text: String, key: String, button: String) -> String:
	match kind:
		Kind.KEYBOARD:
			return "%s  [%s]" % [text, Texts.of(key)]
		Kind.GAMEPAD:
			return "%s  [%s]" % [text, button]
	return text
