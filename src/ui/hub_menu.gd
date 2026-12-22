class_name HubMenu
extends Menu
## A menu that leads to others, such as the settings, which take its place until they
## are closed.

var settings_menu: SettingsMenu = SettingsMenu.new()

var _open_menu: Menu
## Goes back to it when the other menu is closed.
var _opener: NeonButton


## Whatever opens on top of this menu has to be closed here first.
func go_back() -> void:
	if has_submenu():
		_open_menu.go_back()


func close() -> void:
	if has_submenu():
		_open_menu.close()
	_open_menu = null
	_content().show()
	super()


func has_submenu() -> bool:
	return _open_menu != null and _open_menu.visible


## Call it once, when it is the turn of its button.
func add_settings_button() -> void:
	var button: NeonButton = add_button("Ajustes", _open_settings)
	add_submenu(settings_menu, button)


## The menu must have a signal "closed".
func add_submenu(menu: Menu, opener: NeonButton) -> void:
	add_child(menu)
	menu.set_meta(&"opener", opener)
	menu.connect(&"closed", _on_submenu_closed)


func open_submenu(menu: Menu) -> void:
	if has_submenu():
		_open_menu.close()
	_opener = menu.get_meta(&"opener")
	_open_menu = menu
	_content().hide()
	menu.open()


## What the other menus take the place of.
func _content() -> Control:
	return panel


func _open_settings() -> void:
	open_submenu(settings_menu)


func _on_submenu_closed() -> void:
	_open_menu = null
	_content().show()
	open()
	_focus(_opener)
