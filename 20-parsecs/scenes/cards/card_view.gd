## Draws one kind of card. Subclasses fill in their scene's nodes.
class_name CardView
extends VBoxContainer

var card: CardData


func handles(_card: CardData) -> bool:
	return false


func show_card(value: CardData) -> void:
	card = value
	visible = card != null
	if card:
		_render()


func _render() -> void:
	pass


func help_text() -> String:
	return card.help


## Connected to the "?" button in each card scene.
func _on_help_pressed() -> void:
	get_tree().call_group(&"help_dialog", &"open", help_text())


func _set_shown(node_name: String, shown: bool) -> void:
	(get_node("%" + node_name) as CanvasItem).visible = shown


func _set_text(node_name: String, text: Variant) -> void:
	get_node("%" + node_name).set("text", str(text))


func _show_skills(skills: PackedStringArray) -> void:
	for icon: CanvasItem in get_node("%Skills").get_children():
		icon.visible = icon.name.to_lower() in skills


static func join_skills(skills: PackedStringArray) -> String:
	return ", ".join(skills)
