class_name EndlessDirector
extends Node
## What the endless mode has besides its waves: the upgrades, which a run begins without.
## It listens to the session, which knows nothing about it.

## Somebody has the menu in front, or has just answered.
signal changed

## After the last enemy, so that its end is seen. The break is longer.
const OFFER_SECONDS: float = 1.0
## Instead of an upgrade, once they have them all.
const SPARE_HEALTH: float = 50.0

var session: GameSession
var hud: Hud
var upgrades: UpgradeModel = UpgradeModel.new()
var menu: UpgradeMenu = UpgradeMenu.new()
## With nobody to ask: the first one of the offer.
var answers_alone: bool = false

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Until the offer; 0 if there is none to come.
var _offer_in: float = 0.0


func _ready() -> void:
	_rng.randomize()
	menu.is_endless = true
	menu.chosen.connect(_on_chosen)
	session.wave_cleared.connect(_on_wave_cleared)
	session.restarted.connect(_on_restarted)
	session.pause_changed.connect(func(paused: bool) -> void: menu.visible = session.is_held and not paused)


func _physics_process(delta: float) -> void:
	if _offer_in <= 0.0 or session.is_over:
		return
	_offer_in -= delta
	if _offer_in <= 0.0:
		_offer()


func _on_wave_cleared(wave: int) -> void:
	session.health.heal(upgrades.value(&"repair"))
	if WaveDirector.gives_upgrade(wave):
		_offer_in = OFFER_SECONDS


func _offer() -> void:
	var offer: Array[StringName] = upgrades.offer(_rng)
	if offer.is_empty():
		session.health.heal(SPARE_HEALTH)
		hud.announce("+%s de vida" % UpgradeText.number(SPARE_HEALTH), "Ya tienes todas las mejoras")
	elif answers_alone:
		_take(offer[0])
	else:
		session.hold(true)
		menu.present(offer, upgrades, [], "Oleada %d superada" % session.director.wave)
		changed.emit()


func _on_chosen(id: StringName) -> void:
	_take(id)
	menu.close()
	session.hold(false)
	changed.emit()


func _take(id: StringName) -> void:
	upgrades.take(id)
	session.equip(upgrades)
	if id == &"repair":
		session.health.heal(upgrades.value(&"repair"))


## Another run, or no run at all.
func _on_restarted() -> void:
	_offer_in = 0.0
	menu.close()
	upgrades = UpgradeModel.new()
	if session.is_endless:
		session.equip(upgrades)
