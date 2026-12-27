class_name CampaignDirector
extends Node
## Plays the story: takes each step of the CampaignModel, makes it happen and goes on
## to the next when it ends. There is one player for each type of step, and only the
## one of the current step is at work. All of them can be stopped at any moment, and
## then the camera and the control are back where they were.

## The control has changed hands, or something else that the screens depend on.
signal changed
## The credits are over.
signal finished

## The steps in which the player moves. In the rest nothing turns around them.
const CONTROL_TYPES: Array[StringName] = [&"tutorial", &"combat", &"truce", &"marks"]
## Where the player stands in a conversation, and how far.
const TALK_SIDE: float = 0.0
const TALK_DISTANCE: float = 3.4
const MENU_SIDE: float = 0.62
const MENU_DISTANCE: float = 3.3
## From before their face, a little above the glove: see Cutscene.HOLD_FROM.
const MENU_FROM: Vector3 = Vector3(-0.5, 1.35, 1.28)
## Around them, up to the light on their back.
const MENU_TURN: float = -1.8
## Of the speed that a burst gives to each piece, what is left when it is only let go.
const LET_GO: float = 0.15

var session: GameSession
var player: Player
var vortex: Vortex
var rig: CameraRig
var hud: Hud

var data: CampaignData = CampaignData.new()
var model: CampaignModel = CampaignModel.new()
var upgrades: UpgradeModel = UpgradeModel.new()

## Everything of the story on the screen, over the HUD and under the menus.
var ui: Control = Control.new()
var cutscene: Cutscene = Cutscene.new()
var combat: Combat = Combat.new()
var tutorial: Tutorial = Tutorial.new()
var truce: Truce = Truce.new()
var marks: Marks = Marks.new()
var box: DialogueBox = DialogueBox.new()
var title: ChapterTitle = ChapterTitle.new()
var upgrade_menu: UpgradeMenu = UpgradeMenu.new()
var choice_menu: ChoiceMenu = ChoiceMenu.new()
var credits: Credits = Credits.new()

var _is_active: bool = false
## The last fight that was lost, its level, and how many times in a row.
var _lost_step: StringName = &""
var _lost_level: int = -1
var _losses: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	ui.name = "Story"
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A pause stops the texts too.
	ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	combat.session = session
	combat.hud = hud
	combat.story = model.story
	tutorial.session = session
	tutorial.player = player
	tutorial.vortex = vortex
	tutorial.hud = hud
	truce.session = session
	truce.player = player
	truce.vortex = vortex
	truce.hud = hud
	marks.session = session
	marks.player = player
	marks.vortex = vortex
	marks.hud = hud
	marks.story = model.story
	combat.shown = _shown
	truce.shown = _shown
	marks.shown = _shown
	cutscene.session = session
	cutscene.player = player
	hud.barks.story = model.story
	cutscene.rig = rig
	cutscene.box = box
	box.story = model.story
	upgrade_menu.story = model.story
	for screen: Control in [cutscene.screen, box, upgrade_menu, choice_menu, credits, title] as Array[Control]:
		ui.add_child(screen)
	for part: Node in [cutscene, combat, tutorial, truce, marks] as Array[Node]:
		add_child(part)
	cutscene.ended.connect(_next)
	cutscene.shot_started.connect(_on_shot_started)
	cutscene.settled.connect(_on_settled)
	box.ended.connect(_next)
	tutorial.ended.connect(_next)
	truce.leaving.connect(cutscene.darken)
	truce.ended.connect(_on_answered)
	marks.ended.connect(_next)
	combat.ended.connect(_on_combat_ended)
	session.game_over.connect(_on_game_over)
	session.place_changed.connect(_on_place_changed)
	upgrade_menu.chosen.connect(_on_upgrade_chosen)
	choice_menu.chosen.connect(_on_option_chosen)
	credits.closed.connect(_next)
	title.covered.connect(_on_title_covered)
	title.ended.connect(_enter)


## Leaves the saved game behind.
func start_new() -> void:
	model = CampaignModel.new(model.story)
	upgrades = UpgradeModel.new()
	_losses = 0
	data.record(model, upgrades)
	_begin(true)


## Goes on from the latest checkpoint.
func resume() -> void:
	data.resume(model, upgrades)
	_begin(true)


## Back to the latest checkpoint, after dying or by choice.
func retry() -> void:
	data.resume(model, upgrades)
	_begin(false)


## Back to the menu. What was saved stays.
func leave() -> void:
	_is_active = false
	_stop_all()
	title.stop()
	player.has_glove = true
	changed.emit()


func is_active() -> bool:
	return _is_active


## If the player can move now. The rest of the time only the story goes on.
func has_control() -> bool:
	return _is_active and not title.is_blocking() \
			and (tutorial.is_active() or combat.is_physics_processing() or truce.is_active() or marks.is_active())


## The same fight at the same level, more than once.
func is_stuck() -> bool:
	return _losses >= 2


func is_in_credits() -> bool:
	return _is_active and credits.visible


## For the menu: where Continuar goes. Empty if there is nothing to go on with.
func progress_text() -> String:
	var saved: CampaignModel = CampaignModel.new(model.story)
	if not data.resume(saved, UpgradeModel.new()):
		return ""
	return _chapter_text(saved)


## For the pause: what is going on now.
func place_text() -> String:
	return _chapter_text(model)


## If there is a checkpoint to go back to.
func can_retry() -> bool:
	return data.has_progress()


## The live scene behind the main menu.
func show_backdrop() -> void:
	cutscene.hold(MENU_SIDE, MENU_DISTANCE, false, MENU_FROM, MENU_TURN)


func _chapter_text(at: CampaignModel) -> String:
	return "Capítulo %d · %s" % [at.chapter, at.story.chapter_title(at.chapter)]


## If something comes after this step in this ending.
func _has_more() -> bool:
	return model.story.steps.slice(model.step + 1).any(func(step: Dictionary) -> bool:
		return step.get("ending", model.ending) == model.ending)


## Where the current step happens. Only a stretch may be out of the level of its chapter.
func _level() -> StringName:
	return model.current().get("level", model.story.chapter_level(model.chapter))


## With a title, the place gets ready behind it. Without one, right now.
func _begin(with_title: bool) -> void:
	_is_active = true
	# With a title, the picture stays as it is until it is black.
	_stop_all(with_title)
	# The game is as after being closed: whole, and with nobody around.
	session.is_endless = false
	session.is_harmless = true
	session.equip(upgrades)
	if with_title:
		session.restart()
		_show_title()
	else:
		title.stop()
		session.go_to(_level())
		session.restart()
		_enter()


func _show_title() -> void:
	_let_go()
	# It is loaded while the title is read.
	Place.prepare(_level())
	# Without the camera of the story there is nothing to fade from.
	title.play(model.chapter, model.story.chapter_title(model.chapter), not cutscene.is_active())
	changed.emit()


func _on_title_covered() -> void:
	_stop_all()
	session.go_to(_level())
	session.place_player()


func _next() -> void:
	if not _is_active:
		return
	var before: int = model.chapter
	model.advance()
	_go_on(before)


## After the model has moved on from a step of this chapter.
func _go_on(before: int) -> void:
	data.record(model, upgrades)
	if model.is_finished:
		leave()
		finished.emit()
	elif model.chapter != before:
		_show_title()
	else:
		_enter()


func _enter() -> void:
	if not _is_active:
		return
	var step: Dictionary = model.current()
	var type: StringName = step["type"]
	if type not in CONTROL_TYPES:
		_let_go()
	_update_glove(0)
	if type != &"cutscene":
		_place_guardian()
	var shots: Array = _shown(step.get("shots", []))
	# What was asked over a shot may go on in it.
	_stop_all(type in [&"dialogue", &"upgrade", &"choice", &"credits", &"ask"]
			or (not shots.is_empty() and cutscene.is_showing(shots[0]["id"])))
	match type:
		&"cutscene":
			cutscene.level = model.story.chapter_level(model.chapter)
			cutscene.ending = model.ending
			cutscene.play(shots)
			_prepare_after(step)
		&"ask":
			cutscene.level = model.story.chapter_level(model.chapter)
			cutscene.ending = model.ending
			cutscene.stay_on(step["shot"], step["seconds"])
		&"truce":
			truce.play(step)
		&"marks":
			session.go_to(_level())
			marks.play(step)
			_prepare_after(step)
		&"dialogue":
			_hold()
			box.play(_shown(step["lines"]))
		&"tutorial":
			# The scene leaves them where the camera of the game has no room.
			session.place_player()
			tutorial.play(step["goals"])
		&"combat":
			combat.play(step)
		&"upgrade":
			var offer: Array[StringName] = upgrades.offer(_rng)
			if offer.is_empty():
				_next()
				return
			_hold()
			upgrade_menu.present(offer, upgrades, step["lines"])
		&"choice":
			_hold()
			choice_menu.present(step["prompt"], step["options"])
		&"credits":
			_hold()
			var lines: PackedStringArray = []
			for line: Dictionary in step["lines"] as Array:
				lines.append(line["text"])
			credits.present(step["title"], "\n".join(lines),
					"Continuar" if _has_more() else "Menú principal")
	changed.emit()


## Leaves only the game. keeps_camera: the next step uses the same one.
func _stop_all(keeps_camera: bool = false) -> void:
	tutorial.stop()
	combat.stop()
	truce.stop()
	marks.stop()
	hud.barks.clear()
	box.stop()
	upgrade_menu.close()
	choice_menu.close()
	credits.close()
	if not keeps_camera or not cutscene.is_active():
		cutscene.stop()


## Of some shots, lines or barks, the ones for this game. The model is another one in each.
func _shown(items: Array) -> Array:
	return model.shown(items)


## The place of the stretch that comes after this step, or the one that comes after a
## stretch, is loaded meanwhile. Never before going to the place of this step: what has been
## asked for and is not that one would be thrown away while it is being taken.
func _prepare_after(step: Dictionary) -> void:
	# A scene without any shot is already over.
	if not _is_active or model.current() != step:
		return
	var next: Dictionary = model.next()
	if next.get("type", &"") == &"marks":
		_prepare_level(next["level"])
	elif step["type"] == &"marks" and next.has("shots"):
		_prepare_level(Place.level_of_shot(next["shots"][0]["id"], model.ending,
				model.story.chapter_level(model.chapter)))


func _prepare_level(level: StringName) -> void:
	if not session.is_at(level):
		Place.prepare(level)


## To close the cage they leave the glove inside, in the first shot of that ending.
func _update_glove(shot: int) -> void:
	player.has_glove = model.ending != &"close" or (shot == 0 and model.current().has("ending"))


## The pieces fall where they are, and what was about to burst no longer does.
func _let_go() -> void:
	var held: Array[Debris] = Debris.active.filter(func(piece: Debris) -> bool:
		return piece.state == Debris.State.ORBITING)
	vortex.release_all()
	for piece: Debris in held:
		piece.linear_velocity *= LET_GO


func _on_shot_started(shot: int) -> void:
	_update_glove(shot)
	_place_guardian(cutscene.shot_id(shot), cutscene.is_last_shot(shot))


## The guardian is there from the shot in which it rises until the end of its chapter:
## standing at its post before its combat, and fallen on it until the player has chosen an
## ending. shot is empty out of the cutscenes.
func _place_guardian(shot: StringName = &"", is_last: bool = false) -> void:
	if not model.ending.is_empty():
		# It lies where the endings look at the reactor from.
		session.dismiss_guardian()
		return
	var fight: int = model.story.steps.find_custom(func(one: Dictionary) -> bool: return one.has("boss"))
	if fight == -1 or model.story.steps[fight]["chapter"] != model.chapter \
			or not session.is_at(model.story.chapter_level(model.chapter)):
		return
	if model.step <= fight:
		if shot == &"guardian_rises":
			session.stage_guardian(&"rising")
		elif shot.is_empty():
			session.stage_guardian(&"standing")
	elif shot == &"guardian_down":
		# Its lights go out in the last one.
		session.stage_guardian(&"ending" if is_last else &"down")
	elif session.guardian == null or not session.guardian.has_fallen():
		# The game was closed after its fall.
		session.stage_guardian(&"ending")


func _hold() -> void:
	cutscene.hold(TALK_SIDE, TALK_DISTANCE, true)


## What is asked comes once the shot has been seen.
func _on_settled() -> void:
	var step: Dictionary = model.current()
	choice_menu.present(step["prompt"], step["options"], false)


func _on_combat_ended() -> void:
	_losses = 0
	session.health.heal(upgrades.value(&"repair"))
	_next()


func _on_game_over(_score: int, _best: int) -> void:
	if not _is_active or session.is_endless:
		return
	var id: StringName = model.current()["id"]
	var level: int = session.difficulty.level
	_losses = _losses + 1 if id == _lost_step and level == _lost_level else 1
	_lost_step = id
	_lost_level = level


## The endless mode only shows some places once the story has.
func _on_place_changed() -> void:
	if not _is_active:
		return
	for place: Dictionary in EndlessDirector.PLACES:
		if place["is_secret"] and session.is_at(place["id"]):
			data.visit(place["id"])


func _on_upgrade_chosen(id: StringName) -> void:
	upgrades.take(id)
	session.equip(upgrades)
	if id == &"repair":
		session.health.heal(upgrades.value(&"repair"))
	_next()


func _on_option_chosen(id: StringName) -> void:
	if not _is_active:
		return
	if model.current()["type"] == &"ask":
		_on_answered(id)
		return
	var before: int = model.chapter
	model.choose(id)
	_go_on(before)


func _on_answered(answer: StringName) -> void:
	if not _is_active:
		return
	var before: int = model.chapter
	model.answer(answer)
	_go_on(before)
