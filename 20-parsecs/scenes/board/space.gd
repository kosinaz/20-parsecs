## A node on the star map. Planets also have two contacts.
class_name Space
extends Node2D

signal pressed(space: Space)
signal contacted(space: Space, index: int)

## Numbers of the connected spaces (each link only needs to be listed on one end).
@export var links: PackedInt32Array
@export var faction := ""
@export var planet_name := ""
## Can be entered but not flown through (the maelstrom).
@export var hazard := false
## Lower values make patrols prefer routes through this space.
@export var path_weight := 1.0

## Empty until the contact is first met.
var contact_names: Array[String] = ["", ""]

@onready var id := int(name.trim_prefix("Space"))
@onready var _button: TextureButton = $Button
@onready var _contacts: Array[Button] = [$Contact1, $Contact2]


func is_planet() -> bool:
	return planet_name != ""


## 1 to 3, taken from the icon on the contact button.
func contact_level(index: int) -> int:
	return int(_contacts[index].icon.resource_path.get_file().get_basename())


## Tooltips for the planet and its contacts.
func describe() -> void:
	_button.tooltip_text = planet_name if is_planet() else "Deep space"
	if hazard:
		_button.tooltip_text = "Maelstrom: you must stop here"
	for index in 2:
		if _contacts[index].visible:
			var known := contact_names[index] if contact_names[index] else "Unknown"
			_contacts[index].tooltip_text = "%s, level %d contact" % [known, contact_level(index)]
			if _contacts[index].theme_type_variation == &"TargetButton":
				_contacts[index].tooltip_text += "\nTarget of your bounty"
			elif _contacts[index].theme_type_variation == &"MarketTargetButton":
				_contacts[index].tooltip_text += "\nTarget of a bounty on the market"
	var label := get_node_or_null("Label") as RichTextLabel
	if label and faction != "":
		label.tooltip_text = "%s belongs to %s" % [planet_name, Factions.NAMES[faction]]
		label.mouse_filter = Control.MOUSE_FILTER_PASS


## Frames contacts wanted by a revealed bounty: gold if yours, cyan if on the market.
func mark_targets(targets: Dictionary) -> void:
	for index in 2:
		var id := contact_names[index].to_lower()
		var variation := &""
		if targets.has(id):
			variation = &"TargetButton" if targets[id] else &"MarketTargetButton"
		_contacts[index].theme_type_variation = variation


func set_reachable(reachable: bool) -> void:
	_button.disabled = not reachable


func set_contacts_enabled(enabled: bool) -> void:
	for button in _contacts:
		button.disabled = not enabled


## Whether the contact is still there to be met.
func has_contact(index: int) -> bool:
	return is_planet() and _contacts[index].visible


## Whether this contact has been revealed here and is still around.
func knows(contact_name: String) -> bool:
	return range(2).any(func(i: int) -> bool:
		return contact_names[i].to_lower() == contact_name.to_lower() and has_contact(i))


func name_contact(index: int, contact_name: String) -> void:
	contact_names[index] = contact_name
	_contacts[index].text = contact_name


func remove_contact(contact_name: String) -> void:
	for index in 2:
		if contact_names[index].to_lower() == contact_name.to_lower():
			_contacts[index].hide()


func _on_button_pressed() -> void:
	pressed.emit(self)


func _on_contact1_pressed() -> void:
	contacted.emit(self, 0)


func _on_contact2_pressed() -> void:
	contacted.emit(self, 1)
