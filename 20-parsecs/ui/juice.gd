## Motion and feedback: hover and click effects, attention pulses, popups,
## flying cards, floating numbers and icon tooltips.
class_name Juice
extends CanvasLayer

## Buttons in this group pulse until the player deals with them.
const ATTENTION := &"attention"
## Tooltip for every icon, by image file name.
const ICONS := {
	"action": "Action step", "armor": "Ground armor", "barter": "Trade in for a discount",
	"blank": "Blank die face", "bounty": "Bounty", "bounty-job": "Contract slot: bounty or job",
	"buff": "Bonus while you own this", "buy": "Price", "cargo": "Cargo", "cargo plus": "Extra cargo slot",
	"cargomod": "Cargo or mod slot", "cirt": "Crit die face (2 damage)", "convert": "Turns into",
	"encounter": "Random encounter", "fame": "Fame", "focus": "Focus die face", "gear": "Character gear",
	"gear-mod": "Gear and ship mods", "ground-attack": "Ground attack", "ground-combat": "Ground combat",
	"hit": "Hit die face (1 damage)", "illegal cargo": "Illegal cargo", "info": "Restriction",
	"job": "Job", "mod": "Ship mod", "no": "If you fail", "patrol": "Reputation",
	"patrol a": "Ahut", "patrol b": "Basyn", "patrol c": "Cimp", "patrol d": "Dreb",
	"person": "Crew", "person1": "Level 1 contact", "person2": "Level 2 contact", "person3": "Level 3 contact",
	"piloting": "Piloting skill", "planning": "Planning step", "positive-rep": "If you already have this reputation",
	"positive-rep-a": "If you already have Ahut reputation", "positive-rep-b": "If you already have Basyn reputation",
	"positive-rep-c": "If you already have Cimp reputation", "positive-rep-d": "If you already have Dreb reputation",
	"rep": "Reputation", "repair": "Repair", "roll": "Skill test: roll the dice", "ship": "Ship",
	"ship-armor": "Ship armor", "ship-attack": "Ship attack", "ship-combat": "Ship combat",
	"skill-influence": "Influence skill", "skill-knowledge": "Knowledge skill", "skill-tech": "Tech skill",
	"skip": "Skip", "speed": "Speed: spaces you can move", "stealth": "Stealth skill",
	"strength": "Strength skill", "tactics": "Tactics skill", "to": "Destination", "yes": "Reward on success",
}

var _root: Node
var _buttons: Array[BaseButton] = []
var _was_disabled := {}
var _time := 0.0
var _until_scan := 0.0


func setup(root: Node) -> void:
	_root = root
	layer = 5
	_adopt(root)
	get_tree().node_added.connect(_on_node_added)
	for popup in root.get_node("%Dialogs").get_children():
		var window := popup.get_node_or_null("Window") as Control
		if window:
			popup.visibility_changed.connect(_open_popup.bind(popup, window))


func _on_node_added(node: Node) -> void:
	if node is BaseButton and _root.is_ancestor_of(node):
		_hook(node)


func _adopt(node: Node) -> void:
	if node is BaseButton:
		_hook(node)
	for child in node.get_children():
		_adopt(child)


func _hook(button: BaseButton) -> void:
	_buttons.append(button)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			_scale(button, 1.07, 0.1))
	button.mouse_exited.connect(_scale.bind(button, 1.0, 0.15))
	button.button_down.connect(_scale.bind(button, 0.9, 0.05))
	button.button_up.connect(_scale.bind(button, 1.0, 0.25))
	button.pressed.connect(func() -> void: ripple(button.get_global_mouse_position()))


func _scale(control: Control, to: float, time: float) -> void:
	control.pivot_offset = control.size / 2
	control.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(control, "scale", Vector2.ONE * to, time)


func ripple(at: Vector2) -> void:
	var ring := Ring.new()
	ring.position = at
	add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector2.ONE * 3.0, 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, 0.35)
	tween.chain().tween_callback(ring.queue_free)


func float_text(at: Vector2, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Palette.SPACE)
	label.add_theme_constant_override(&"outline_size", 4)
	label.add_theme_font_size_override(&"font_size", 14)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", at.y + 26.0, 0.9).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


var _announcement: Control


## A band sweeping across the screen when the step or turn changes.
func announce(title: String, subtitle: String, color: Color) -> void:
	if is_instance_valid(_announcement):
		_announcement.queue_free()
	var band := PanelContainer.new()
	_announcement = band
	var style := Palette.box(Color(Palette.SPACE, 0.88), color, 0, 0)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.set_content_margin_all(6)
	band.add_theme_stylebox_override(&"panel", style)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(column)
	for line: Array in [[title, 22, color], [subtitle, 11, Palette.TEXT]]:
		if line[0] == "":
			continue
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", line[1])
		label.add_theme_color_override(&"font_color", line[2])
		column.add_child(label)
	band.custom_minimum_size.x = 1024
	band.position = Vector2(-1024, 250)
	add_child(band)
	var tween := band.create_tween().set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(band, "position:x", 0.0, 0.25).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.55)
	tween.tween_property(band, "position:x", 1024.0, 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(band.queue_free)


## A ghost of a card travelling from the market to where it now lives.
func fly(from: Vector2, to: Vector2) -> void:
	var ghost := Panel.new()
	ghost.theme_type_variation = &"DialogWindow"
	ghost.size = Vector2(96, 128)
	ghost.pivot_offset = ghost.size / 2
	ghost.position = from
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ghost)
	var tween := ghost.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(ghost, "position", to - ghost.size / 2, 0.45)
	tween.tween_property(ghost, "scale", Vector2.ONE * 0.15, 0.45)
	tween.tween_property(ghost, "modulate:a", 0.2, 0.45)
	tween.chain().tween_callback(ghost.queue_free)


func _fit_buttons(node: Node) -> void:
	if node is Button:
		var height := 0.0
		for child in node.get_children():
			if child is Control and child.visible:
				height = maxf(height, child.get_combined_minimum_size().y)
		if height > 0.0:
			node.custom_minimum_size.y = height + 6.0
	for child in node.get_children():
		_fit_buttons(child)


func _open_popup(popup: CanvasItem, window: Control) -> void:
	if not popup.visible:
		return
	_fit_buttons(window)
	window.pivot_offset = window.size / 2
	window.scale = Vector2.ONE * 0.85
	popup.modulate.a = 0.0
	var tween := popup.create_tween().set_parallel()
	tween.tween_property(window, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 1.0, 0.15)


func _process(delta: float) -> void:
	_time += delta
	var glow := absf(sin(_time * 4.0))
	for button in _buttons.duplicate():
		if not is_instance_valid(button):
			_buttons.erase(button)
			continue
		# Flash a button the moment it becomes usable.
		if _was_disabled.get(button, false) and not button.disabled:
			button.modulate = Color(2, 2, 2)
			button.create_tween().tween_property(button, "modulate", Color.WHITE, 0.35)
		_was_disabled[button] = button.disabled
		if button.is_in_group(ATTENTION):
			button.pivot_offset = button.size / 2
			button.scale = Vector2.ONE * (1.0 + 0.1 * glow)
			button.modulate = Color.WHITE.lerp(Color(1.6, 1.6, 1.6), glow)
	_until_scan -= delta
	if _until_scan <= 0.0:
		_until_scan = 0.3
		_describe(_root)


func calm(button: BaseButton) -> void:
	if button.is_in_group(ATTENTION):
		button.remove_from_group(ATTENTION)
		button.scale = Vector2.ONE
		button.modulate = Color.WHITE


## Gives every icon a tooltip. Repeated because cards swap their icons.
func _describe(node: Node) -> void:
	if node is TextureRect and node.texture:
		var id: String = node.texture.resource_path.get_file().get_basename()
		if ICONS.has(id):
			node.tooltip_text = ICONS[id]
			node.mouse_filter = Control.MOUSE_FILTER_PASS
	elif node is TextureProgressBar:
		node.tooltip_text = "Health: defeated when damage fills the bar"
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	elif node is Space:
		node.describe()
	for child in node.get_children():
		_describe(child)


class Ring:
	extends Node2D

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 6.0, Palette.SIGNAL, false, 1.0, true)
