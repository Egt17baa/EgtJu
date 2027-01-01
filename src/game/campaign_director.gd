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
const CONTROL_TYPES: Array[StringName] = [&"tutorial", &"combat", &"truce", &"marks", &"tow", &"hover", &"ride", &"tether", &"swarm", &"leap"]
## The places where a lost fight goes on from their start, unless somebody waits for them further in.
## In the rest, from where the story was.
const OPEN_PLACES: Array[StringName] = [&"dock", &"cargo_deck", &"reactor"]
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
var companion: Companion
var companion_stage: CompanionStage = CompanionStage.new()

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
var stroll: Stroll = Stroll.new()
## The player for each kind of step that is only walked. A walk is a step of marks without strikes.
var errands: Dictionary[StringName, Errand] = {
	&"walk": stroll, &"tow": Tow.new(), &"hover": Hover.new(), &"ride": Ride.new(), &"tether": Tether.new(), &"swarm": Bees.new(), &"leap": Leap.new(),
}
var line_keeper: LineKeeper = LineKeeper.new()
var pointer: ThingPointer = ThingPointer.new()
var box: DialogueBox = DialogueBox.new()
var title: ChapterTitle = ChapterTitle.new()
var upgrade_menu: UpgradeMenu = UpgradeMenu.new()
var choice_menu: ChoiceMenu = ChoiceMenu.new()
var credits: Credits = Credits.new()

var _is_active: bool = false
## What the story has changed in the place where the game is.
var _acts: Array[StringName] = []
## The player has just appeared in the place: nobody has walked to where this step begins.
var _is_fresh: bool = false
## The last fight that was lost, its level, and how many times in a row.
var _lost_step: StringName = &""
var _lost_level: int = -1
var _losses: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = randi()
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
	for errand: Errand in errands.values() as Array[Errand]:
		errand.session = session
		errand.player = player
		errand.vortex = vortex
		errand.hud = hud
		errand.story = model.story
		errand.shown = _shown
	line_keeper.session = session
	line_keeper.player = player
	pointer.session = session
	pointer.cutscene = cutscene
	combat.shown = _shown
	truce.shown = _shown
	marks.shown = _shown
	cutscene.session = session
	cutscene.player = player
	cutscene.shown = _shown
	hud.barks.story = model.story
	cutscene.rig = rig
	cutscene.box = box
	box.story = model.story
	upgrade_menu.story = model.story
	for screen: Control in [cutscene.screen, box, upgrade_menu, choice_menu, credits, title] as Array[Control]:
		ui.add_child(screen)
	for part: Node in [cutscene, combat, tutorial, truce, marks, line_keeper, pointer] as Array[Node]:
		add_child(part)
	companion_stage.campaign = self
	companion_stage.companion = companion
	companion_stage.player = player
	companion_stage.session = session
	add_child(companion_stage)
	for errand: Errand in errands.values() as Array[Errand]:
		add_child(errand)
		errand.ended.connect(_next)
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
	session.place_changed.connect(_furnish)
	session.acted.connect(func(id: StringName) -> void: _acts.append(id))
	session.place_changed.connect(_on_place_changed)
	upgrade_menu.chosen.connect(_on_upgrade_chosen)
	choice_menu.chosen.connect(_on_option_chosen)
	credits.closed.connect(_next)
	title.covered.connect(_on_title_covered)
	title.ended.connect(_enter)
	Settings.changed.connect(_drop_lines_for_nexo)


## Leaves the saved game behind.
func start_new() -> void:
	companion.begin_run()
	model = CampaignModel.new(model.story)
	upgrades = UpgradeModel.new()
	_losses = 0
	data.record(model, upgrades)
	_begin(true)


## Goes on from the latest checkpoint.
func resume() -> void:
	companion.begin_run()
	data.resume(model, upgrades)
	_begin(true)


## Back to the latest checkpoint, after dying or by choice.
func retry() -> void:
	data.resume(model, upgrades)
	_begin(false)


## Back to the menu. What was saved stays.
func leave() -> void:
	_is_active = false
	companion_stage.leave()
	companion.leave()
	_stop_all()
	title.stop()
	session.arena.set_story(false)
	_settle_weight()
	player.has_glove = true
	changed.emit()


func is_active() -> bool:
	return _is_active


## If the player can move now. The rest of the time only the story goes on.
func has_control() -> bool:
	return _is_active and not title.is_blocking() \
			and (tutorial.is_active() or combat.is_physics_processing() or truce.is_active() or marks.is_active()
			or errand() != null)


## The one that goes on, or null.
func errand() -> Errand:
	for one: Errand in errands.values() as Array[Errand]:
		if one.is_active():
			return one
	return null


## If ECO is heard through something thick: its loudspeaker of that place, until somebody uncovers it.
func is_muffled() -> bool:
	return _is_active and session.is_at(&"plaza") and &"uncover" not in _acts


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
	return Texts.of("story.place", {"number": at.chapter, "title": Texts.of(at.story.chapter_title(at.chapter))})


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
		_furnish()
		_is_fresh = true
		_enter()


func _show_title() -> void:
	companion_stage.stop()
	companion.behave(CompanionRules.AWAY, false)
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
	_furnish()
	_is_fresh = true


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
	else:
		_stand_in_place(step)
	_update_glove(0)
	if type != &"cutscene":
		_place_guardian()
	var shots: Array = _shown(step.get("shots", []))
	# What was asked over a shot may go on in it.
	_stop_all(type in [&"dialogue", &"upgrade", &"choice", &"credits", &"ask"]
			or (not shots.is_empty() and cutscene.is_showing(shots[0]["id"])))
	_tell_companion(step)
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
			if step.has("strikes"):
				marks.play(step)
			else:
				stroll.play(step, _is_fresh)
			_prepare_after(step)
		&"tow", &"hover", &"ride", &"tether", &"swarm", &"leap":
			errands[type].play(step, _is_fresh)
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
				lines.append(Texts.of(line["text"]))
			credits.present(step["title"], "\n".join(lines),
					"common.continue" if _has_more() else "common.main_menu")
	_is_fresh = false
	if type != &"tether":
		line_keeper.watch()
	changed.emit()


## How Nexo is in this step: what the step says or what goes with its type. A story without any step that says it has Nexo from
## its first fight on; otherwise, from the first step that does not want it away.
func _tell_companion(step: Dictionary) -> void:
	if companion.place.is_empty():
		companion.settle(Place.resolve(_level()))
	companion_stage.enter(step, step.get("nexo", companion.rules.manner(step["type"])) if _has_nexo_come() else CompanionRules.AWAY)


func _has_nexo_come() -> bool:
	var is_told: bool = model.story.steps.any(func(step: Dictionary) -> bool: return step.has("nexo"))
	return model.story.steps.slice(0, model.step + 1).any(func(step: Dictionary) -> bool:
		if step.get("ending", model.ending) != model.ending:
			return false
		return step.get("nexo", CompanionRules.AWAY) != CompanionRules.AWAY if is_told else step["type"] == &"combat")


## Before a step in which they move: they are in its place, and where the story left them if the game
## has just come back to it.
func _stand_in_place(step: Dictionary) -> void:
	if not session.is_at(_level()):
		session.go_to(_level())
		session.place_player()
		_is_fresh = true
	if not _is_fresh or step.has("start") or step["type"] in [&"tutorial", &"truce"] \
			or (_level() in OPEN_PLACES and step["type"] == &"combat" and not step.has("from")):
		return
	var stand: Transform3D = _stand_before(step) if step.has("stand") else _last_stand()
	if stand != Transform3D.IDENTITY:
		player.look_yaw = stand.basis.get_euler().y
		player.look_pitch = Player.START_PITCH
		player.teleport(stand.origin)


## A fight with somebody waiting far from where the story was says from where it is tried again: with
## all of them ahead.
func _stand_before(step: Dictionary) -> Transform3D:
	var at: Vector3 = _spot(step["stand"])
	var middle: Vector3 = Vector3.ZERO
	for post: Variant in step["from"] as Array:
		middle += _spot(post) / (step["from"] as Array).size()
	return Transform3D(Basis.looking_at(middle - at), at)


## By its name or by its numbers. Vector3.INF if the place does not know it.
func _spot(place: Variant) -> Vector3:
	if place is Array:
		return Vector3(place[0], 0.0, place[1])
	return (session.arena as Level).point(place) if session.arena is Level else Vector3.INF


## Beside something that has been left there, and not in it: in front of it, or wherever there is room.
func _beside(at: Vector3, start: Basis) -> Vector3:
	const AWAY: Array[float] = [4.5, 6.0]
	const TURNS: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
	# What has just been put there is told to the physics now, and not at the end of the frame.
	for body: Node in session.arena.find_children("*", "StaticBody3D", true, false):
		(body as StaticBody3D).force_update_transform()
	for away: float in AWAY:
		for turn: float in TURNS:
			var spot: Vector3 = at + start.z.rotated(Vector3.UP, deg_to_rad(turn)) * away
			if _has_room(spot):
				return spot
	return at


func _has_room(at: Vector3) -> bool:
	const ROOM: float = 0.6
	const HEIGHT: float = 1.7
	var level: Level = session.arena as Level
	var ground: Vector2 = Vector2(at.x, at.z)
	if level.edge_distance(ground) < ROOM or level.obstacle_distance(ground) < ROOM or not level.can_reach(ground):
		return false
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = ROOM
	body.height = HEIGHT
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = at + Vector3.UP * (HEIGHT / 2.0 + 0.1)
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Where the steps before this one leave the player, in this place. Transform3D.IDENTITY if they do not say.
func _last_stand() -> Transform3D:
	var start: Basis = session.arena.player_start().basis
	for past: Dictionary in model.before():
		var place: Variant = null
		match past["type"]:
			&"cutscene":
				var shots: Array = _shown(past["shots"])
				shots.reverse()
				for shot: Dictionary in shots:
					var level: StringName = Place.level_of_shot(shot["id"], model.ending, model.story.chapter_level(model.chapter))
					var stand: Transform3D = session.arena.stand(shot["id"])
					if session.is_at(level) and stand != Transform3D.IDENTITY:
						return stand
			&"marks":
				if session.is_at(past.get("level", model.story.chapter_level(model.chapter))):
					place = past["marks"].back()["place"]
			&"tow", &"hover", &"ride":
				place = past["to"]
			&"tether", &"swarm":
				place = past["home"]
			&"leap":
				place = past["jumps"].back()["to"]
		if place == null:
			continue
		var at: Vector3 = _spot(place)
		if at.is_finite():
			return Transform3D(start, _beside(at, start) if past["type"] in [&"tow", &"hover", &"ride"] else at)
	return Transform3D.IDENTITY


## The place is new, or as new: it gets the things of the story, as the steps before left them.
func _furnish() -> void:
	companion.leave()
	_acts.clear()
	_settle_weight()
	if not _is_active:
		return
	_acts = model.acts_before()
	if session.is_at(&"outside") and model.ending == &"release":
		if model.answers.get(&"seat", &"") == &"together":
			_acts.append(&"speaker_on_seat")
		if model.answers.has(&"name"):
			_acts.append(&"bees_aboard")
			if session.arena.find_children("*", "Stowaways", false, false).is_empty():
				var bees: Stowaways = Stowaways.new()
				bees.player = player
				session.arena.add_child(bees)
	session.arena.set_story(true)
	session.arena.restore_acts(_acts)


## Some places have their own weight, and one walks slowly there. The endless mode has its rules for it.
func _settle_weight() -> void:
	var its: Dictionary = (session.arena.get_script() as Script).get_script_constant_map()
	player.ground_limit = its.get("WALK_SPEED", INF) if _is_active else INF
	var part: float = its.get("GRAVITY", 1.0) if _is_active else 1.0
	var space: RID = player.get_world_3d().space
	var usual: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	PhysicsServer3D.area_set_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY, usual * part)
	Enemy.fall = remap(part, WaveEvents.LOW_GRAVITY, 1.0, WaveEvents.LOW_FALL, 1.0)


## Leaves only the game. keeps_camera: the next step uses the same one.
func _stop_all(keeps_camera: bool = false) -> void:
	tutorial.stop()
	combat.stop()
	truce.stop()
	marks.stop()
	for one: Errand in errands.values() as Array[Errand]:
		one.stop()
	line_keeper.stop()
	hud.barks.clear()
	box.stop()
	upgrade_menu.close()
	choice_menu.close()
	credits.close()
	if not keeps_camera or not cutscene.is_active():
		cutscene.stop()


## Of some shots, lines or barks, the ones for this game. The model is another one in each.
func _shown(items: Array) -> Array:
	var is_with_nexo: bool = companion_stage.is_coming()
	return model.shown(items).filter(func(item: Dictionary) -> bool: return is_with_nexo or not item.get("nexo", false))


## Turned off in the middle of a step: what was still going to be said of it is not. The shots see to themselves.
func _drop_lines_for_nexo() -> void:
	if not _is_active or companion_stage.is_coming():
		return
	var step: Dictionary = model.current()
	var barks: Array = (step.get("barks", []) as Array).duplicate()
	for mark: Dictionary in step.get("marks", []) as Array:
		barks.append_array(mark.get("barks", []))
	for bark: Dictionary in barks:
		if bark.get("nexo", false):
			hud.barks.drop(bark["text"])


## The place of the stretch that comes after this step, or the one that comes after a
## stretch, is loaded meanwhile. Never before going to the place of this step: what has been
## asked for and is not that one would be thrown away while it is being taken.
func _prepare_after(step: Dictionary) -> void:
	# A scene without any shot is already over.
	if not _is_active or model.current() != step:
		return
	var next: Dictionary = model.next()
	if next.is_empty() or next["chapter"] != model.chapter:
		# Its title gives time for it.
		return
	var next_level: StringName = model.story.chapter_level(model.chapter)
	if next.get("type", &"") == &"marks":
		_prepare_level(next.get("level", next_level))
	elif step["type"] == &"marks" and next.has("shots"):
		_prepare_level(Place.level_of_shot(next["shots"][0]["id"], model.ending, next_level))


func _prepare_level(level: StringName) -> void:
	if not session.is_at(level):
		Place.prepare(level)


## To close the cage they leave the glove inside, in the first shot of that ending, and they never wear
## it again.
func _update_glove(shot: int) -> void:
	var has_left_it: bool = shot > 0 or model.before().any(func(past: Dictionary) -> bool:
		return past.has("ending") and past["type"] == &"cutscene")
	player.has_glove = model.ending != &"close" or (model.current().has("ending") and not has_left_it)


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
