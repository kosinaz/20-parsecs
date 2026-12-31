## Button that shows and hides the character and ship slots. While they are
## open the market slides up, so bartering still works with both in view.
class_name LoadoutDrawer
extends Button

const MARKET_SHIFT := Vector2(0, -158)
## Button positions, relative to the screen centre.
const CLOSED_AT := Vector2(-262, 254)
## Reputation sits after the health readout; inside the panel while it is open.
const REPUTATION_CLOSED_AT := Vector2(-36, 254)
const REPUTATION_OPEN_AT := Vector2(-446, 18)
const SKILLS_CLOSED_AT := Vector2(110, 254)
const SKILLS_OPEN_AT := Vector2(-446, 48)
const SKILLS := ["influence", "knowledge", "piloting", "stealth", "strength", "tactics", "tech"]
const OPEN_AT := Vector2(346, 18)

var is_open := false

var _summary := ""
var _reputation := PanelContainer.new()
var _values: Array[Label] = []
var _skills := PanelContainer.new()
var _skill_row := HBoxContainer.new()
var _skill_key := ""
var _hurt := false
var _movers: Array[Control] = []
var _home: Array[Vector2] = []
var _tween: Tween
var _flash: Tween


func _ready() -> void:
	_movers.assign([%Market, %UsedShipMarket, %Fame.get_parent(), %Money.get_parent()])
	for mover in _movers:
		_home.append(Vector2(mover.offset_left, mover.offset_top))
	pressed.connect(func() -> void: set_open(not is_open))
	_build_skills()
	_build_reputation()
	set_open(false, false)


func set_open(open: bool, animate := true) -> void:
	var changed := open != is_open
	is_open = open
	for node: CanvasItem in [%LoadoutPanel, %CharacterSlots, %ShipSlots]:
		node.visible = open
	_relabel()
	_move_to(OPEN_AT if open else CLOSED_AT, self)
	_move_to(REPUTATION_OPEN_AT if open else REPUTATION_CLOSED_AT, _reputation)
	_move_to(SKILLS_OPEN_AT if open else SKILLS_CLOSED_AT, _skills)
	if _tween:
		_tween.kill()
	if animate and changed:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in _movers.size():
		var target := _home[i] + (MARKET_SHIFT if open else Vector2.ZERO)
		var control := _movers[i]
		if animate and changed:
			_tween.tween_method(_move_to.bind(control), Vector2(control.offset_left, control.offset_top), target, 0.18)
		else:
			_move_to(target, control)


## Keeps health readable while the slots are hidden.
func update_summary(loadout: Loadout) -> void:
	var you := loadout.character
	var ship := loadout.ship
	_summary = "You %d/%d   Ship %d/%d" % [
		you.max_health - you.damage, you.max_health, ship.max_health - ship.damage, ship.max_health]
	_hurt = you.damage > 0 or ship.damage > 0
	set_ready(false)
	_relabel()


func update_reputation(player: PlayerState) -> void:
	for i in Factions.ALL.size():
		var faction := Factions.ALL[i]
		var value := player.rep(faction)
		var label := _values[i]
		label.text = "%d%sR" % [value, faction]
		label.tooltip_text = "%s reputation: %d" % [Factions.NAMES[faction], value]
		var color := Palette.TEXT
		if value != 0:
			color = Color("5dffa0") if value > 0 else Palette.DANGER
		label.add_theme_color_override(&"font_color", color)


## Lists the skills of your character and crew, with how often you have each.
func update_skills(loadout: Loadout) -> void:
	var ranks: Array = SKILLS.map(func(s: String) -> int: return loadout.skill_ranks(s))
	if str(ranks) == _skill_key:
		return
	_skill_key = str(ranks)
	for child in _skill_row.get_children():
		_skill_row.remove_child(child)
		child.queue_free()
	for i in SKILLS.size():
		if ranks[i] == 0:
			continue
		var item := HBoxContainer.new()
		item.add_theme_constant_override(&"separation", 1)
		item.tooltip_text = "%s skill x%d" % [SKILLS[i].capitalize(), ranks[i]]
		var icon := TextureRect.new()
		var file: String = SKILLS[i] if SKILLS[i] in ["piloting", "stealth", "strength", "tactics"] else "skill-" + SKILLS[i]
		icon.texture = load("res://images/%s.svg" % file)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Palette.skill_color(ranks[i])
		item.add_child(icon)
		if ranks[i] > 1:
			var count := Label.new()
			count.text = "x%d" % ranks[i]
			count.add_theme_color_override(&"font_color", Palette.skill_color(ranks[i]))
			item.add_child(count)
		_skill_row.add_child(item)
	_skills.visible = _skill_row.get_child_count() > 0
	_skills.size = Vector2.ZERO


func _build_skills() -> void:
	_skills.theme_type_variation = &"HudPanel"
	for side: StringName in [&"anchor_left", &"anchor_right", &"anchor_top", &"anchor_bottom"]:
		_skills.set(side, 0.5)
	_skills.custom_minimum_size = Vector2(0, 24)
	_skill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_skill_row.add_theme_constant_override(&"separation", 8)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 8)
	margin.add_theme_constant_override(&"margin_right", 8)
	margin.add_child(_skill_row)
	_skills.add_child(margin)
	var parent := get_parent()
	(func() -> void:
		parent.add_child(_skills)
		parent.move_child(_skills, get_index() + 1)).call_deferred()


func _build_reputation() -> void:
	_reputation.theme_type_variation = &"HudPanel"
	_reputation.anchor_left = 0.5
	_reputation.anchor_right = 0.5
	_reputation.anchor_top = 0.5
	_reputation.anchor_bottom = 0.5
	_reputation.size = Vector2(140, 24)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	_reputation.add_child(row)
	for faction in Factions.ALL:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(label)
		_values.append(label)
	# Right after this button, so popups still cover it.
	var parent := get_parent()
	(func() -> void:
		parent.add_child(_reputation)
		parent.move_child(_reputation, get_index() + 1)).call_deferred()


## Green while a delivery waits inside.
func set_ready(ready: bool) -> void:
	theme_type_variation = &"ReadyButton" if ready else (&"DangerButton" if _hurt else &"")


## Draws the eye after a new card lands in a hidden slot.
func flash() -> void:
	if is_open:
		return
	if _flash:
		_flash.kill()
	_flash = create_tween().set_loops(3)
	_flash.tween_property(self, "modulate", Color(1.8, 1.8, 1.8), 0.15)
	_flash.tween_property(self, "modulate", Color.WHITE, 0.25)


func _relabel() -> void:
	text = "Close (Esc)" if is_open else "Loadout (I)     " + _summary
	size = Vector2(100 if is_open else 220, 24)


func _move_to(to: Vector2, control: Control) -> void:
	var extent := control.size
	control.offset_left = to.x
	control.offset_top = to.y
	control.offset_right = to.x + extent.x
	control.offset_bottom = to.y + extent.y
