class_name UpgradeRow
extends HBoxContainer
## The upgrades that they have, small: the drawing of each one, with a mark for each level.

const ICON_SIZE: float = 44.0
const MARK_SIZE: Vector2 = Vector2(16, 5)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", 20)


## Nothing at all without any.
func show_upgrades(upgrades: UpgradeModel) -> void:
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	for id: StringName in UpgradeModel.IDS:
		if upgrades.level(id) == 0:
			continue
		var one: VBoxContainer = VBoxContainer.new()
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon: UpgradeIcon = UpgradeIcon.new()
		icon.upgrade = id
		icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
		one.add_child(icon)
		one.add_child(marks(upgrades.level(id), UpgradeModel.max_level(id), MARK_SIZE, icon.color))
		add_child(one)
	visible = get_child_count() > 0


## A lamp for each level: lit, the ones that the player has; with its edge lit, the next one;
## and off, the rest.
static func marks(level: int, most: int, mark_size: Vector2, color: Color) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i: int in most:
		var mark: Panel = Panel.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.custom_minimum_size = mark_size
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = color if i < level else Color(color, 0.16)
		style.skew = Vector2(0.4, 0.0)
		if i < level:
			style.shadow_color = Color(color, 0.35)
			style.shadow_size = roundi(mark_size.y * 0.8)
		elif i == level:
			style.border_color = color
			style.set_border_width_all(2 if mark_size.y >= 8.0 else 1)
		mark.add_theme_stylebox_override(&"panel", style)
		row.add_child(mark)
	return row
