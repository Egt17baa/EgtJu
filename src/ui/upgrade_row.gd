class_name UpgradeRow
extends HBoxContainer
## The upgrades that they have, small: the drawing of each one, with a mark for each level.

const ICON_SIZE: float = 34.0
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
		icon.line = 2.5
		icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
		one.add_child(icon)
		one.add_child(marks(upgrades.level(id), UpgradeModel.max_level(id), MARK_SIZE))
		add_child(one)
	visible = get_child_count() > 0


## A mark for each level: the ones that the player has, the next one, and the rest.
static func marks(level: int, most: int, mark_size: Vector2) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i: int in most:
		var mark: Panel = Panel.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.custom_minimum_size = mark_size
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = NeonTheme.CYAN if i < level else Color(NeonTheme.CYAN, 0.55 if i == level else 0.15)
		mark.add_theme_stylebox_override(&"panel", style)
		row.add_child(mark)
	return row
