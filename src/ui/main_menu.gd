class_name MainMenu
extends HubMenu
## The first thing that a player sees, over the game itself. What there is to choose is
## on the left, and the character can be seen on the right.

signal continue_pressed
signal new_pressed
signal endless_pressed

const WIDTH: float = 500.0
const MARGIN: float = 56.0
const CORNER: float = 26.0
## How far the dark side reaches.
const SHADE: float = 0.6
const SHADE_COLOR: Color = Color(0.02, 0.03, 0.1)
const PRIMARY_HEIGHT: float = 100.0

var credits: Credits = Credits.new()
## In sight from the first start: who reads no Spanish has to find it.
var language_button: LanguageButton = LanguageButton.new("", NeonButton.QUIET)

var _continue: NeonButton
var _new: NeonButton
var _endless: NeonButton
var _confirm: ConfirmMenu = ConfirmMenu.new()
var _notice: NoticeMenu = NoticeMenu.new()
var _hands: HandsMenu = HandsMenu.new()
var _difficulty: DifficultyMenu = DifficultyMenu.new()
## What comes once they have said which hands they play with, and how hard it should be.
var _wanted: Signal
var _can_continue: bool = false
var _progress: String = ""
var _is_endless_unlocked: bool = false


func _ready() -> void:
	super()
	var center: Control = panel.get_parent()
	center.remove_child(panel)
	area.add_child(panel)
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = MARGIN
	panel.offset_right = MARGIN + WIDTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(TitleLogo.new(WIDTH))
	var tagline: Label = add_text("menu.tagline", 23, NeonTheme.TEXT)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_continue = add_button("", _start.bind(continue_pressed), NeonButton.PRIMARY)
	_new = add_button("", _on_new_pressed)
	_endless = add_button("", _start.bind(endless_pressed))
	for button: NeonButton in buttons:
		button.size_flags_horizontal = Control.SIZE_FILL
	_continue.custom_minimum_size.y = PRIMARY_HEIGHT
	_continue.set_sign(NeonButton.Sign.PLAY)
	_new.set_sign(NeonButton.Sign.NEW)
	_endless.set_sign(NeonButton.Sign.ENDLESS)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 10.0
	column.add_child(gap)
	column.move_child(gap, _continue.get_index())
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", GAP)
	column.add_child(row)
	var settings_button: NeonButton = _add_small(row, "common.settings", _open_settings)
	var credits_button: NeonButton = _add_small(row, "menu.credits", func() -> void: open_submenu(credits))
	var exit_button: NeonButton = _add_small(row, "menu.quit", AppExit.quit.bind(get_tree()))
	# By itself, the focus would jump from Créditos to the wide buttons above.
	var small: Array[NeonButton] = [settings_button, credits_button, exit_button]
	for i: int in small.size():
		small[i].focus_neighbor_left = small[i].get_path_to(small[maxi(i - 1, 0)])
		small[i].focus_neighbor_right = small[i].get_path_to(small[mini(i + 1, small.size() - 1)])
	area.add_child(language_button)
	SafeArea.place_on_top(language_button, false, CORNER)
	register(language_button, func() -> void: pass)
	add_settings(settings_button)
	add_submenu(credits, credits_button)
	add_submenu(_confirm, _new)
	add_submenu(_notice, _new)
	add_submenu(_hands, _new)
	add_submenu(_difficulty, _new)
	_confirm.accepted.connect(_start.bind(new_pressed))
	_notice.answered.connect(_ask_hands)
	_hands.answered.connect(_ask_difficulty)
	_difficulty.chosen.connect(func() -> void: _wanted.emit())


## Dark on the side of the buttons, and clear where the character is.
func _draw() -> void:
	var edge: float = size.x * SHADE
	var dark: Color = Color(SHADE_COLOR, 0.8)
	var clear: Color = Color(SHADE_COLOR, 0.0)
	if has_submenu():
		draw_rect(Rect2(Vector2.ZERO, size), VEIL)
		return
	var middle: float = edge * 0.4
	draw_rect(Rect2(0, 0, middle, size.y), dark)
	draw_polygon([Vector2(middle, 0), Vector2(edge, 0), Vector2(edge, size.y), Vector2(middle, size.y)],
			[dark, clear, clear, dark])


## progress: the chapter to go on with, or empty if there is nothing to continue.
func describe(progress: String, is_endless_unlocked: bool, best: int) -> void:
	_can_continue = not progress.is_empty()
	_continue.visible = _can_continue
	_progress = progress
	_new.set_note("menu.new_game", "menu.new_game_note")
	_new.set_primary(not _can_continue)
	_is_endless_unlocked = is_endless_unlocked
	show_record(best)
	_endless.set_locked(not is_endless_unlocked)


## With the level that they chose the last time, in either mode: the story goes on with it.
func show_record(best: int) -> void:
	_continue.set_note("common.continue", "%s · %s" % [_progress, Texts.of(Difficulty.NAMES[Settings.data.difficulty])])
	_endless.set_note("menu.endless", (Texts.of("menu.endless_record", {"level": Texts.of(Difficulty.NAMES[Settings.data.difficulty]), "points": best})
			if best > 0 else "menu.endless_note") if _is_endless_unlocked else "menu.endless_locked")


func open() -> void:
	language_button.show()
	super()


func open_submenu(menu: Menu) -> void:
	super(menu)
	language_button.hide()
	queue_redraw()


func _on_submenu_closed() -> void:
	super()
	queue_redraw()


func _on_new_pressed() -> void:
	if _can_continue:
		open_submenu(_confirm)
	else:
		_start(new_pressed)


## Only the first time, also for who already played before there was any of it, it tells them what the game may do to them
## and asks how they play.
func _start(wanted: Signal) -> void:
	_wanted = wanted
	for question: Menu in [_notice, _hands, _difficulty] as Array[Menu]:
		question.set_meta(&"opener", _continue if wanted == continue_pressed else _endless if wanted == endless_pressed else _new)
	if Settings.data.notice_read:
		_ask_hands()
	else:
		open_submenu(_notice)


func _ask_hands() -> void:
	if Settings.data.hands_asked:
		_ask_difficulty()
	else:
		open_submenu(_hands)


## The saved story goes on as it was.
func _ask_difficulty() -> void:
	if _wanted == continue_pressed:
		_wanted.emit()
	else:
		open_submenu(_difficulty)


func _add_small(row: HBoxContainer, text: String, action: Callable) -> NeonButton:
	var button: NeonButton = NeonButton.new(text, NeonButton.QUIET)
	button.custom_minimum_size.x = 0.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	register(button, action)
	return button
