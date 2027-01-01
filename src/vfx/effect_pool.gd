class_name EffectPool
extends RefCounted
## A fixed number of equal effects. When all of them are busy, the oldest starts over.

var items: Array[Effect] = []


func _init(parent: Node, count: int, create: Callable) -> void:
	for i: int in count:
		var item: Effect = create.call()
		parent.add_child(item)
		items.append(item)


func next() -> Effect:
	var oldest: Effect = items[0]
	for item: Effect in items:
		if not item.is_playing():
			return item
		if item.age / item.seconds > oldest.age / oldest.seconds:
			oldest = item
	return oldest


func playing() -> int:
	return items.filter(func(item: Effect) -> bool: return item.is_playing()).size()


func stop() -> void:
	for item: Effect in items:
		item.stop()
