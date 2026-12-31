## Restyles the scenes at startup and adds keyboard shortcuts.
class_name UiSkin
extends Node

const PANELS: Array[String] = ["hud-top", "hud-center", "hud-patrol", "hud-rep", "card", "deck", "prompt", "help"]
const KEYS := {KEY_G: "Gain2K", KEY_R: "Recover", KEY_SPACE: "Finish", KEY_S: "Explore", KEY_J: "Job", KEY_A: "Attack"}
const TIPS := {
	"Gain2K": "Gain 2K instead of moving (G)", "Recover": "Heal yourself and your ship (R)",
	"Finish": "End the action step (Space)", "Explore": "Skip the encounter (S)",
	"Job": "Attempt your job here (J)", "Attack": "Start a fight (A)",
	"Skip": "Skip this card (once per turn)", "Barter": "Trade in for a discount on your next buy",
	"Move": "Move to another slot", "Drop": "Discard this card", "Deliver": "Deliver here",
	"Repair": "Repair 1 ship damage", "Kill": "Claim the kill reward", "Help": "What does this do?",
}
const ACCENTS := {"Buy": Palette.CREDIT, "Take": Palette.CREDIT, "Gain2K": Palette.CREDIT,
	"Finish": Palette.SIGNAL, "Explore": Palette.SIGNAL, "Job": Palette.SIGNAL, "Deliver": Palette.SIGNAL,
	"Attack": Palette.DANGER, "Kill": Palette.DANGER}

var _root: Node


func setup(root: Node) -> void:
	_root = root
	_style(root)


func _style(node: Node) -> void:
	if node is TextureRect:
		_style_panel(node)
	elif node is Button:
		_style_button(node)
	for child in node.get_children():
		_style(child)


## Swaps a bitmap background for a crisp vector panel of the same size.
func _style_panel(rect: TextureRect) -> void:
	if rect.texture == null:
		return
	if rect.get_node_or_null("Window"):
		rect.self_modulate = Color.WHITE
		rect.texture = null
		rect.draw.connect(func() -> void:
			rect.draw_rect(Rect2(Vector2.ZERO, rect.size), Color(Palette.SPACE, 0.78)))
		return
	var id := rect.texture.resource_path.get_file().get_basename()
	if id == "cargo-bg":
		rect.self_modulate.a = 0.0
		return
	if not id in PANELS:
		return
	var popup := rect.name == &"Window"
	var style := Palette.box(Color(Palette.HULL, 0.98 if popup else 0.92),
		Palette.SIGNAL if popup else Palette.EDGE, 8 if popup else 5)
	rect.custom_minimum_size = rect.texture.get_size()
	rect.texture = null
	rect.draw.connect(func() -> void:
		rect.draw_style_box(style, Rect2(Vector2.ONE, rect.size - Vector2(2, 2))))
	rect.queue_redraw()


func _style_button(button: Button) -> void:
	var key := str(button.name).trim_suffix("2")
	if str(button.name) == "Gain2K":
		key = "Gain2K"
	if TIPS.has(key):
		button.tooltip_text = TIPS[key]
	if not ACCENTS.has(key):
		return
	var accent: Color = ACCENTS[key]
	button.add_theme_stylebox_override(&"normal", _padded(Color(accent, 0.18), accent))
	button.add_theme_stylebox_override(&"hover", _padded(Color(accent, 0.38), accent))
	button.add_theme_stylebox_override(&"pressed", _padded(Color(accent, 0.55), Palette.TEXT))


static func _padded(fill: Color, border: Color) -> StyleBoxFlat:
	var style := Palette.box(fill, border, 4)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo or not KEYS.has(key.keycode):
		return
	# Popups are modal: no shortcuts while one is open.
	for popup in _root.get_node("%Dialogs").get_children():
		if popup.has_node("Window") and popup.visible:
			return
	var button: Button = _root.get_node("%" + KEYS[key.keycode])
	if button.is_visible_in_tree() and not button.disabled:
		button.pressed.emit()
