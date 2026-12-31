## Draws one kind of card. Subclasses fill in their scene's nodes.
class_name CardView
extends VBoxContainer

var card: CardData


func handles(_card: CardData) -> bool:
	return false


func show_card(value: CardData) -> void:
	var changed := value != card
	card = value
	visible = card != null
	if card:
		_render()
		if changed and is_inside_tree():
			_flip_in()


func _flip_in() -> void:
	pivot_offset = size / 2
	scale.x = 0.05
	modulate = Color(1.8, 1.8, 2.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale:x", 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate", Color.WHITE, 0.35)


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
