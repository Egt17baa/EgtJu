class_name UpgradeText
extends RefCounted
## What the next level of an upgrade changes, in numbers, for its card. The numbers come
## from UpgradeModel.STATS: only the words around them are here.

## {stat} is what the next level gives, and {stat.now}, what they have.
const LINES: Dictionary[StringName, String] = {
	&"capacity": "Capacidad {capacity.now} → {capacity}",
	&"wide_magnet": "Imán {pull_radius.now} m → {pull_radius} m",
	&"double_launch": "Piezas por lanzamiento {launch_count.now} → {launch_count}",
	&"blast": "Onda {blast_radius.now} m → {blast_radius} m, {blast_ratio.now} % → {blast_ratio} % del daño",
	&"tough_shield": "Aguanta {shield_hits.now} → {shield_hits} disparos",
	&"repair": "+{repair.now} → +{repair} de vida ahora y tras cada {turn}",
	&"fast_legs": "Velocidad {move_speed.now} → {move_speed} m/s",
	&"late_overload": "Sobrecarga {overload_seconds.now} s → {overload_seconds} s",
}
## Of what they do not have at all yet.
const FIRST: Dictionary[StringName, String] = {
	&"blast": "Onda {blast_radius} m, {blast_ratio} % del daño",
	&"repair": "+{repair} de vida ahora y tras cada {turn}",
}
## The rest are shown as they are.
const PERCENTAGES: Array[StringName] = [&"blast_ratio"]


## level: the one that they have, below the cap.
static func numbers(id: StringName, level: int, is_endless: bool = false) -> String:
	var values: Dictionary = {"turn": "oleada" if is_endless else "combate"}
	for stat: StringName in UpgradeModel.STATS:
		if UpgradeModel.STATS[stat]["upgrade"] == id:
			var by_level: Array = UpgradeModel.STATS[stat]["values"]
			var scale: float = 100.0 if stat in PERCENTAGES else 1.0
			values["%s.now" % stat] = number(by_level[level] * scale)
			values[String(stat)] = number(by_level[level + 1] * scale)
	return (FIRST[id] if level == 0 and FIRST.has(id) else LINES[id]).format(values)


## With a comma, and only if it is needed.
static func number(value: float) -> String:
	return String.num(snappedf(value, 0.01), 2).trim_suffix(".0").replace(".", ",")
