class_name MeterMenu
extends OptionsMenu
## How the game runs on this device, inside the settings: to see it, and to tell it to somebody.

var meter_button: NeonButton
var copy_button: NeonButton
var erase_button: NeonButton

var _meter_text: Label
var _copy_text: Label
var _erase_text: Label


func _ready() -> void:
	super()
	add_title("settings.meter", 40)
	meter_button = add_button("", _toggle_meter)
	_meter_text = _name_row(meter_button, "meter.show")
	copy_button = add_button("", _copy)
	_copy_text = _name_row(copy_button, "meter.copy")
	erase_button = add_button("", _erase)
	_erase_text = _name_row(erase_button, "meter.erase")
	add_text("meter.help", 22, NeonTheme.DIM_TEXT)
	add_button("common.back", go_back, NeonButton.PRIMARY)
	_show_values()


func _show_values() -> void:
	_meter_text.text = _yes(Settings.data.meter)
	_copy_text.text = ""
	_erase_text.text = ""


func _toggle_meter() -> void:
	Settings.data.meter = not Settings.data.meter
	_apply()


func _copy() -> void:
	_show_values()
	_put(Measures.tell(Measures.summarize(Measures.read())))
	_copy_text.text = "meter.copied"


func _erase() -> void:
	_show_values()
	Measures.erase()
	_erase_text.text = "meter.erased"


## Alone, so that the tests can see it: without a screen there is no clipboard.
func _put(text: String) -> void:
	DisplayServer.clipboard_set(text)
