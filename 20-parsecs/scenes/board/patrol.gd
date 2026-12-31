class_name Patrol
extends Sprite2D

## Stats per level. A patrol levels up each time it is beaten.
const LEVELS: Array[Dictionary] = [
	{"attack": 3, "money": 5},
	{"attack": 5, "fame": 1},
	{"attack": 6, "fame": 1},
	{"invulnerable": true},
]

@export var faction := "A"
@export var home: NodePath

var space: Space
var level := 0


func stats() -> Dictionary:
	return LEVELS[level]


func invulnerable() -> bool:
	return stats().has("invulnerable")


func place(target: Space) -> void:
	space = target
	position = target.position


func description() -> String:
	var parts: PackedStringArray = []
	if stats().has("attack"):
		parts.append("%dS" % stats().attack)
	if stats().has("money"):
		parts.append("%dK" % stats().money)
	if stats().has("fame"):
		parts.append("%dF" % stats().fame)
	parts.append("invulnerable" if invulnerable() else "-1%sR" % faction)
	return "%s: %s" % [Factions.NAMES[faction], " ".join(parts)]


var _badge: PanelContainer


## A compact stat line that travels with the ship.
func update_badge(on_planet: bool, stacked: int) -> void:
	if _badge == null:
		_badge = PanelContainer.new()
		var style := Palette.box(Color(Palette.SPACE, 0.85), Palette.EDGE, 3)
		style.set_content_margin_all(1)
		_badge.add_theme_stylebox_override(&"panel", style)
		_badge.add_child(HBoxContainer.new())
		add_child(_badge)
	var row := _badge.get_child(0)
	var key := "%d%s%d" % [level, on_planet, stacked]
	if _badge.get_meta(&"key", "") != key:
		_badge.set_meta(&"key", key)
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
		var who: String = Factions.NAMES[faction]
		var data := stats()
		if invulnerable():
			_stat(row, "ship-attack", "MAX", "%s patrol cannot be beaten: fighting it costs 10 damage" % who)
		else:
			_stat(row, "ship-attack", str(data.attack), "%s patrol rolls %d attack dice" % [who, data.attack])
			if data.has("money"):
				_stat(row, "", "%dK" % data.money, "Beat it to gain %dK" % data.money)
			if data.has("fame"):
				_stat(row, "fame", str(data.fame), "Beat it to gain %d fame" % data.fame)
		_badge.reset_size()
	# Sit under the ship; beside it on planets, where contacts are underneath.
	_badge.position = Vector2(20, -6 + stacked * 13) if on_planet \
		else Vector2(-_badge.size.x / 2, 16 + stacked * 13)
	# Keep it on screen.
	_badge.position.x = clampf(_badge.position.x, 2 - position.x, 1022 - _badge.size.x - position.x)


func _stat(row: Node, icon: String, value: String, tip: String) -> void:
	var item := HBoxContainer.new()
	item.tooltip_text = tip
	item.add_theme_constant_override(&"separation", 0)
	if icon != "":
		var rect := TextureRect.new()
		rect.texture = load("res://images/%s.svg" % icon)
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.custom_minimum_size = Vector2(9, 9)
		rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(rect)
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override(&"font_size", 8)
	item.add_child(label)
	row.add_child(item)
