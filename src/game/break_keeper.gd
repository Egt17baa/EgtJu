class_name BreakKeeper
extends Node
## Says that a rest would be good, in a line that goes away by itself, after as long as the settings say. Never in a fight
## nor in a scene: it waits for a calm moment, however long it takes.

const TEXT: String = "break.line"
const SECONDS: float = 6.0
## Seen for less than this, it has not been read: it is still to be said.
const READ_SECONDS: float = 4.0
## Nothing has happened for so long.
const CALM_SECONDS: float = 0.8
## More than this between two frames, and the game was away: a phone stops it without a word.
const AWAY_SECONDS: float = 5.0

var session: GameSession
var campaign: CampaignDirector
var endless: EndlessDirector
var hud: Hud
var timer: BreakTimer = BreakTimer.new()
## If they are in a game, with a pause or not, and not in the menu.
var is_in_game: Callable
## In seconds. That of the world, as the one of the engine stops while a phone sleeps. The tests bring their own.
var clock: Callable = Time.get_unix_time_from_system

var _last: float = -1.0
var _calm: float = 0.0
## For how long it has been seen.
var _read: float = 0.0


func _ready() -> void:
	name = "Breaks"
	# The pauses count too.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var now: float = clock.call()
	var away: float = now - _last if _last >= 0.0 else 0.0
	_last = now
	if away >= AWAY_SECONDS:
		timer.rest(away)
	var real: float = RealTime.of(delta)
	if get_tree().paused or session.is_over or not is_in_game.call():
		timer.rest(real)
		_calm = 0.0
		return
	timer.play(real)
	if hud.visible and hud.is_announcing(TEXT):
		_read += real
		if _read >= READ_SECONDS:
			timer.told()
	_calm = _calm + real if is_calm() else 0.0
	if _calm >= CALM_SECONDS and timer.is_due(Settings.data.break_minutes):
		_read = 0.0
		hud.announce(TEXT, "", SECONDS)
		if session.is_endless:
			# The next wave would come over it.
			session.director.give_time(SECONDS)


## Nobody attacks nor is about to, nobody talks, and nothing else has to be read.
func is_calm() -> bool:
	if not hud.visible or hud.is_announcing() or hud.barks.is_busy() or session.is_crossing or session.is_held:
		return false
	if not session.enemies.is_empty() or not session.projectiles.is_empty() or session.reserves > 0:
		return false
	if session.player.is_carried:
		return false
	if session.is_endless:
		return endless.crossing == EndlessDirector.Crossing.NONE and session.director.break_left() > 0.0
	# Of the errands, only a walk leaves time to read.
	return campaign.has_control() and not campaign.combat.is_physics_processing() and not campaign.truce.is_active() \
			and not campaign.marks.is_striking() and campaign.errand() in [null, campaign.stroll]
