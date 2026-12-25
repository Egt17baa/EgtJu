class_name EndlessDirector
extends Node
## What the endless mode has besides its waves: the upgrades, which a run begins without.
## It listens to the session, which knows nothing about it.

## Somebody has the menu in front, or has just answered.
signal changed

## After the last enemy, so that its end is seen. The break is longer.
const OFFER_SECONDS: float = 1.0
## How long the banner of one that they have not met stays.
const MEETING_SECONDS: float = 4.0
## Its name and how to beat it.
const MEETINGS: Dictionary[StringName, Array] = {
	&"hunter": ["Cazador", "Marca su carga en el suelo: apártate. Si choca, aturdido, recibe el doble"],
	&"escort": ["Escolta", "Su cúpula para lo de frente: rodéala, lanza algo pesado o derríbala antes"],
	&"sniper": ["Tirador", "Apunta con una línea fina: no te quedes quieto, o guarda algo en órbita"],
}
## How long the banner of a special wave stays, and its name and one line of advice.
const EVENT_SECONDS: float = 4.0
const EVENTS: Dictionary[StringName, Array] = {
	&"low_gravity": ["Gravedad baja", "Todo flota y cae despacio: caza la chatarra en el aire"],
	&"blackout": ["Apagón parcial", "Los enemigos brillan: busca sus luces"],
	&"rain": ["Lluvia de chatarra", "Sal de los círculos: lo que cae hiere a todos y es munición"],
	&"swarm": ["Enjambre", "Muchos drones frágiles y rápidos: lanza sin parar"],
}
const BOSS_NAME: String = "Demoledor"
const BOSS_ADVICE: String = "Arráncale las tres placas: debajo está su punto débil"
## Once, when its last plate comes off.
const CORNERED_NAME: String = "Sin placas"
const CORNERED_ADVICE: String = "Se cubre: dale en cuanto acabe de atacar"
## Instead of an upgrade, once they have them all.
const SPARE_HEALTH: float = 50.0

var session: GameSession
var hud: Hud
var upgrades: UpgradeModel = UpgradeModel.new()
var menu: UpgradeMenu = UpgradeMenu.new()
## With nobody to ask: the first one of the offer.
var answers_alone: bool = false
var events: WaveEvents = WaveEvents.new()

## The kinds of this run that have been told, and those that wait to be.
var _met: Array[StringName] = []
var _waiting: Array[StringName] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Until the offer; 0 if there is none to come.
var _offer_in: float = 0.0


func _ready() -> void:
	_rng.randomize()
	menu.is_endless = true
	menu.chosen.connect(_on_chosen)
	events.session = session
	add_child(events)
	session.wave_started.connect(_on_wave_started)
	session.wave_cleared.connect(_on_wave_cleared)
	session.enemy_spawned.connect(_on_enemy_spawned)
	session.restarted.connect(_on_restarted)
	session.pause_changed.connect(func(paused: bool) -> void: menu.visible = session.is_held and not paused)


func _physics_process(delta: float) -> void:
	_tell()
	if _offer_in <= 0.0 or session.is_over:
		return
	_offer_in -= delta
	if _offer_in <= 0.0:
		_offer()


## The first one of each kind of a run.
func _on_enemy_spawned(enemy: Enemy) -> void:
	if enemy is Miniboss and session.is_endless:
		hud.show_boss(enemy, BOSS_NAME, Miniboss.COLOR.lightened(0.3))
		(enemy as Miniboss).cornered.connect(func() -> void:
			hud.announce(CORNERED_NAME, CORNERED_ADVICE, EVENT_SECONDS))
	var kind: StringName = &"escort" if enemy is Escort else &"hunter" if enemy is Hunter \
			else &"sniper" if enemy is Sniper else &""
	if session.is_endless and kind != &"" and kind not in _met:
		_met.append(kind)
		_waiting.append(kind)


## In place of the banner of the wave.
func _on_wave_started(_n: int) -> void:
	var event: StringName = session.director.event
	if session.is_endless and session.director.has_events and WaveDirector.is_boss_wave(session.director.wave):
		hud.announce(BOSS_NAME, BOSS_ADVICE, EVENT_SECONDS)
	elif session.is_endless and EVENTS.has(event):
		hud.announce(EVENTS[event][0], EVENTS[event][1], EVENT_SECONDS)


## After whatever banner is on the screen.
func _tell() -> void:
	if _waiting.is_empty() or session.is_over or hud.is_announcing():
		return
	var about: Array = MEETINGS[_waiting.pop_front()]
	hud.announce(about[0], about[1], MEETING_SECONDS)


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
	_met.clear()
	_waiting.clear()
	menu.close()
	upgrades = UpgradeModel.new()
	if session.is_endless:
		session.equip(upgrades)
