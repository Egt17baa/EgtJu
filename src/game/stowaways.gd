class_name Stowaways
extends BeeCloud
## A few bees that stayed around the glove, and go wherever it goes.

const AMOUNT: int = 9

var player: Player


func _ready() -> void:
	join(add_group(AMOUNT, player.glove_position()), true)


func _process(delta: float) -> void:
	target = player.glove_position() + Vector3.UP * 0.15
	speed = 30.0
	super(delta)
