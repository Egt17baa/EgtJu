class_name InterfaceSounds
extends Node
## The menus: a soft click for each button, wherever it is, and a lighter one when the keys
## or a gamepad move over them. It goes on during a pause.

const PRESS_DB: float = -17.0
const FOCUS_DB: float = -22.0
const MOVES: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

var _player: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.bus = AudioMix.INTERFACE
	add_child(_player)
	for button: Node in get_tree().root.find_children("*", "Button", true, false):
		_listen(button)
	get_tree().node_added.connect(_listen)


func _listen(node: Node) -> void:
	var button: NeonButton = node as NeonButton
	if button != null and not button.pressed.is_connected(_on_pressed):
		button.pressed.connect(_on_pressed)
		button.focus_entered.connect(_on_focused)


func _on_pressed() -> void:
	_play(&"press", PRESS_DB)


## A menu that opens gives the focus too, and that is not worth a sound.
func _on_focused() -> void:
	if MOVES.any(func(move: StringName) -> bool: return Input.is_action_just_pressed(move)):
		_play(&"focus", FOCUS_DB)


func _play(kind: StringName, volume_db: float) -> void:
	_player.stream = SoundBank.sound(kind)
	_player.volume_db = volume_db
	if _player.stream != null:
		_player.play()
