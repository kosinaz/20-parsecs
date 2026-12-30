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


func set_reachable(reachable: bool) -> void:
	_button.disabled = not reachable


func set_contacts_enabled(enabled: bool) -> void:
	for button in _contacts:
		button.disabled = not enabled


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
