## New game: pick one of two characters, then a ship.
class_name Setup
extends Panel

signal finished(character: CharacterData, ship: ShipData, faction: String)

var _list := VBoxContainer.new()
var _characters: Array = []
var _ships: Array = []
var _character: CharacterData
var _faction := ""
var _intro := ""


func open(characters: Array, ships: Array, intro: String) -> void:
	_characters = characters
	_ships = ships
	_intro = intro
	theme_type_variation = &"Backdrop"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var window := PanelContainer.new()
	window.name = "Window"
	var style := Palette.box(Palette.HULL, Palette.SIGNAL, 8)
	style.set_content_margin_all(12)
	window.add_theme_stylebox_override(&"panel", style)
	window.set_anchors_preset(Control.PRESET_CENTER)
	window.grow_horizontal = Control.GROW_DIRECTION_BOTH
	window.grow_vertical = Control.GROW_DIRECTION_BOTH
	window.add_child(_list)
	_list.add_theme_constant_override(&"separation", 8)
	add_child(window)
	var options: Array = _characters.map(func(c: CharacterData) -> Array:
		var rep: PackedStringArray = []
		for f: String in c.reputation:
			rep.append("%+d %s" % [c.reputation[f], Factions.NAMES[f]])
		if c.choose_reputation:
			rep.append("+1 faction of choice")
		return ["%s\nAttack %d, health %d\n%s\n\n%s\n\nGoal: %s\nReputation: %s\nStarts with: %s" % [
			c.title, c.attack, c.armor, ", ".join(c.skills).capitalize(), c.ability_text, c.goal_text,
			", ".join(rep) if rep else "none", {90: "a bounty", 91: "cargo", 92: "a job"}[c.databank]], c])
	_ask("Choose your character\n" + _intro, options, false, func(c: CharacterData) -> void:
		_character = c
		if c.choose_reputation:
			var factions: Array = Factions.ALL.map(func(f: String) -> Array: return [Factions.NAMES[f], f])
			_ask("Gain 1 reputation with", factions, false, func(f: String) -> void:
				_faction = f
				_ask_ship())
		else:
			_ask_ship())


func _ask_ship() -> void:
	var options: Array = _ships.map(func(s: ShipData) -> Array:
		return ["%s\nSpeed %d\nAttack %d\nHull %d\n1 cargo, 1 mod, 1 crew" % [s.title, s.speed, s.attack, s.armor], s])
	_ask("Choose your starting ship", options, false, func(s: ShipData) -> void:
		hide()
		finished.emit(_character, s, _faction))


func _ask(title: String, options: Array, _vertical: bool, chosen: Callable) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", 14)
	_list.add_child(label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.add_child(row)
	for option: Array in options:
		var button := Button.new()
		button.text = option[0]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(200, 70)
		var value: Variant = option[1]
		button.pressed.connect(func() -> void: chosen.call(value))
		row.add_child(button)
