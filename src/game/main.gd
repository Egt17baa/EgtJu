extends Node3D
## Entry point of the game.

const SHOT_ARG: String = "--shot="
const SHOT_AFTER_ARG: String = "--shot-after="
const SHOT_DEFAULT_DELAY: float = 3.0


func _ready() -> void:
	_handle_shot_args(OS.get_cmdline_user_args())


## Development aid for tools/shot.sh: saves a screenshot and quits.
func _handle_shot_args(args: PackedStringArray) -> void:
	var path: String = ""
	var delay: float = SHOT_DEFAULT_DELAY
	for arg: String in args:
		if arg.begins_with(SHOT_ARG):
			path = arg.trim_prefix(SHOT_ARG)
		elif arg.begins_with(SHOT_AFTER_ARG):
			delay = arg.trim_prefix(SHOT_AFTER_ARG).to_float()
	if path.is_empty():
		return
	# Real time: slow motion or a pause must not delay the screenshot.
	await get_tree().create_timer(delay, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Could not save the screenshot to %s: %s" % [path, error_string(error)])
	get_tree().quit(0 if error == OK else 1)
