class_name HubMenu
extends Menu
## A menu that leads to the settings, which take its place until they are closed.

var settings_menu: SettingsMenu = SettingsMenu.new()

var _settings_button: NeonButton


## Whatever opens on top of this menu has to be closed here first.
func go_back() -> void:
	if settings_menu.visible:
		settings_menu.go_back()


func close() -> void:
	settings_menu.close()
	column.show()
	super()


## Call it once, when it is the turn of its button.
func add_settings_button() -> void:
	_settings_button = add_button("Ajustes", _open_settings)
	add_child(settings_menu)
	settings_menu.closed.connect(_on_settings_closed)


func _open_settings() -> void:
	column.hide()
	settings_menu.open()


func _on_settings_closed() -> void:
	column.show()
	open()
	_settings_button.grab_focus()
