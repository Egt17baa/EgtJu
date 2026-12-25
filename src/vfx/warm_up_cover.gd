class_name WarmUpCover
extends CanvasLayer
## The loading screen. It is shown alone at first, because the next frame may take many
## seconds: the first time that the game runs, every shader is compiled there. Then it
## hides the frames in which every effect is drawn once, and fades. It goes on during
## a pause: losing the focus must not leave the menus behind it.

## Everything has been drawn.
signal ended
## It covers nothing any more.
signal gone

## Frames with only the text, so that one of them reaches the screen for sure.
const TEXT_FRAMES: int = 3
const FRAMES: int = 4
const FADE_RATE: float = 4.0
## The one of the menu, a little larger.
const TITLE_WIDTH: float = 640.0
## The same as the splash of the engine, in the project settings.
const BACKGROUND: Color = Color(0.02, 0.015, 0.06)

var _screen: ColorRect = ColorRect.new()
var _frames: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen.color = BACKGROUND
	_screen.theme = NeonTheme.get_theme()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(center)
	var column: VBoxContainer = VBoxContainer.new()
	center.add_child(column)
	var title: TitleLogo = TitleLogo.new(TITLE_WIDTH)
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(title)
	for label: Label in [NeonTheme.label("Cargando…", 30, NeonTheme.CYAN),
			NeonTheme.label("La primera vez puede tardar un poco", 22, NeonTheme.DIM_TEXT)] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	get_viewport().disable_3d = true


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _process(delta: float) -> void:
	# Closing during the loading must not start the slow part.
	if AppExit.is_leaving:
		return
	_frames += 1
	if _frames == TEXT_FRAMES + 1:
		get_viewport().disable_3d = false
	elif _frames == TEXT_FRAMES + FRAMES + 1:
		ended.emit()
	elif _frames > TEXT_FRAMES + FRAMES + 1:
		_screen.modulate.a -= FADE_RATE * RealTime.of(delta)
		if _screen.modulate.a <= 0.0:
			hide()
			set_process(false)
			gone.emit()
