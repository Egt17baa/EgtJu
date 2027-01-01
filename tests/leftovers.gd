class_name Leftovers
extends RefCounted
## What a test leaves behind, above all one that is aborted, must not make the next ones fail. It remembers how
## everything was before the first test, and puts it back after each one.

## Of the autoload Settings, without its data. The order counts: the pace comes from the first ones.
const SETTINGS: Array[StringName] = [&"path", &"is_pc", &"phone", &"is_paced", &"is_still", &"view_share"]
const ENGINE: Array[StringName] = [&"time_scale", &"max_fps", &"physics_ticks_per_second", &"print_error_messages"]
const GRAVITY: Array[PhysicsServer3D.AreaParameter] = [PhysicsServer3D.AREA_PARAM_GRAVITY, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR]

var _tree: SceneTree
## The autoloads.
var _nodes: Array[Node] = []
var _engine: Dictionary[StringName, Variant] = {}
var _gravity: Array = []
var _settings: Dictionary[StringName, Variant] = {}
var _data: Dictionary = {}
var _size: Vector2i
var _mouse: Input.MouseMode = Input.mouse_mode


func _init(tree: SceneTree) -> void:
	_tree = tree
	_nodes = tree.root.get_children()
	for key: StringName in ENGINE:
		_engine[key] = Engine.get(key)
	_gravity = _read_gravity()
	for key: StringName in SETTINGS:
		_settings[key] = Settings.get(key)
	_data = Settings.data.to_dict()
	_size = tree.root.size


## Puts everything back, and returns what was not as it was.
func sweep() -> PackedStringArray:
	var found: PackedStringArray = []
	await _free_nodes(found)
	if _tree.paused:
		_tree.paused = false
		found.append("a pause")
	if _tree.root.size != _size:
		found.append("a window of %s" % _tree.root.size)
		_tree.root.size = _size
	_release_input(found)
	for key: StringName in ENGINE:
		if Engine.get(key) != _engine[key]:
			found.append("Engine.%s = %s" % [key, Engine.get(key)])
			Engine.set(key, _engine[key])
	var gravity: Array = _read_gravity()
	if gravity != _gravity:
		found.append("gravity = %s" % [gravity])
		for i: int in GRAVITY.size():
			PhysicsServer3D.area_set_param(_tree.root.world_3d.space, GRAVITY[i], _gravity[i])
	_restore_settings(found)
	return found


func _free_nodes(found: PackedStringArray) -> void:
	var is_waiting: bool = false
	for node: Node in _tree.root.get_children():
		if node in _nodes:
			continue
		is_waiting = true
		# One that is already on its way out only needs its frame.
		if not node.is_queued_for_deletion():
			found.append("node %s (%s)" % [node.name, _kind(node)])
			node.queue_free()
	if is_waiting:
		await _tree.process_frame
		await _tree.process_frame


static func _kind(node: Node) -> String:
	var script: Script = node.get_script()
	if script == null:
		return node.get_class()
	return script.get_global_name() if not script.get_global_name().is_empty() else script.resource_path.get_file()


## What is held down, first as it was pressed and then by its action, which can be pressed on its own.
func _release_input(found: PackedStringArray) -> void:
	Input.flush_buffered_events()
	var held: PackedStringArray = []
	for action: StringName in InputMap.get_actions():
		if Input.is_action_pressed(action):
			held.append(action)
	for key: int in _keys():
		if Input.is_physical_key_pressed(key) or Input.is_key_pressed(key):
			found.append("key %s" % OS.get_keycode_string(key))
			var event: InputEventKey = InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			Input.parse_input_event(event)
	for button: int in range(MOUSE_BUTTON_LEFT, MOUSE_BUTTON_XBUTTON2 + 1):
		if Input.is_mouse_button_pressed(button):
			found.append("mouse button %d" % button)
			var event: InputEventMouseButton = InputEventMouseButton.new()
			event.button_index = button
			Input.parse_input_event(event)
	Input.flush_buffered_events()
	for action: StringName in held:
		found.append("action %s" % action)
		Input.action_release(action)
	if Input.mouse_mode != _mouse:
		found.append("Input.mouse_mode = %d" % Input.mouse_mode)
		Input.mouse_mode = _mouse


static func _keys() -> Array:
	return range(KEY_SPACE, KEY_ASCIITILDE + 1) + range(KEY_ESCAPE, KEY_F12 + 1)


func _read_gravity() -> Array:
	return GRAVITY.map(func(which: PhysicsServer3D.AreaParameter) -> Variant:
		return PhysicsServer3D.area_get_param(_tree.root.world_3d.space, which))


func _restore_settings(found: PackedStringArray) -> void:
	var is_changed: bool = false
	for key: StringName in SETTINGS:
		if Settings.get(key) != _settings[key]:
			found.append("Settings.%s = %s" % [key, Settings.get(key)])
			Settings.set(key, _settings[key])
			is_changed = true
	var data: Dictionary = Settings.data.to_dict()
	for key: String in data:
		if data[key] != _data[key]:
			found.append("Settings.data.%s = %s" % [key, data[key]])
			is_changed = true
	if is_changed:
		Settings.data = SettingsData.from_dict(_data)
		Settings.apply()
		DesktopInput.map_keys(Settings.data.hands)
