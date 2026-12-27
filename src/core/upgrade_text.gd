class_name UpgradeText
extends RefCounted
## What the next level of an upgrade changes, in numbers, for its card. The numbers come
## from UpgradeModel.STATS: only the words around them are here.

## In Texts, {stat} is what the next level gives, and {stat.now}, what they have.
const KEY: String = "upgrade.%s"
## Of what they do not have at all yet, if it is said in another way.
const FIRST_KEY: String = "upgrade.%s_first"
const FIRST: Array[StringName] = [&"blast", &"repair"]
## The rest are shown as they are.
const PERCENTAGES: Array[StringName] = [&"blast_ratio"]


## level: the one that they have, below the cap.
static func numbers(id: StringName, level: int, is_endless: bool = false) -> String:
	var values: Dictionary = {"turn": Texts.of("upgrade.turn_wave" if is_endless else "upgrade.turn_fight")}
	for stat: StringName in UpgradeModel.STATS:
		if UpgradeModel.STATS[stat]["upgrade"] == id:
			var by_level: Array = UpgradeModel.STATS[stat]["values"]
			var scale: float = 100.0 if stat in PERCENTAGES else 1.0
			values["%s.now" % stat] = Texts.number(by_level[level] * scale)
			values[String(stat)] = Texts.number(by_level[level + 1] * scale)
	return Texts.of((FIRST_KEY if level == 0 and id in FIRST else KEY) % id, values)
