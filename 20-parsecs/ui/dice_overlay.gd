## Plays back the dice behind the latest result, over the popup that reports it.
## Each roll waits for Continue; clicking while the dice tumble reveals them at once.
class_name DiceOverlay
extends CanvasLayer

const ROLL_TIME := 0.5

var _shade := ColorRect.new()
var _box := VBoxContainer.new()
var _queue: Array[Dictionary] = []
var _tween: Tween


func _ready() -> void:
	layer = 6
	visible = false
	_shade.color = Color(Palette.SPACE, 0.82)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_reveal())
	add_child(_shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(centre)
	var window := PanelContainer.new()
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.custom_minimum_size.x = 340
	var style := Palette.box(Palette.HULL, Palette.SIGNAL, 8)
	style.set_content_margin_all(14)
	window.add_theme_stylebox_override(&"panel", style)
	_box.add_theme_constant_override(&"separation", 8)
	window.add_child(_box)
	centre.add_child(window)


# Everything rolled during one action is resolved within a single frame.
func _process(_delta: float) -> void:
	if Dice.history.is_empty():
		return
	_queue.append_array(Dice.history)
	Dice.history.clear()
	if not visible:
		visible = true
		_next()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		if not _reveal():
			_next()


## Finishes a running roll. Returns false if there was nothing left to reveal.
func _reveal() -> bool:
	if _tween == null or not _tween.is_running():
		return false
	_tween.custom_step(10.0)
	return true


func _close() -> void:
	if _tween:
		_tween.kill()
	_queue.clear()
	visible = false


func _next() -> void:
	if _queue.is_empty():
		_close()
		return
	var entry: Dictionary = _queue.pop_front()
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_text(entry.title, 16, Palette.SIGNAL)
	var dice: Array[Die] = []
	for row: Array in entry.rows:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override(&"separation", 5)
		var who := Label.new()
		who.text = row[0]
		who.custom_minimum_size.x = 42
		line.add_child(who)
		for face: Dice.Face in row[1]:
			var die := Die.new()
			die.face = face
			line.add_child(die)
			dice.append(die)
		_box.add_child(line)
	var after: Array[Label] = []
	for note: String in entry.notes:
		after.append(_text(note, 10, Palette.CREDIT))
	after.append(_text(entry.outcome, 18, Color("5dffa0") if entry.good else Palette.DANGER))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 8)
	_box.add_child(buttons)
	var proceed := _button(buttons, "Next roll (%d left)" % _queue.size() if _queue else "Continue", _next)
	proceed.theme_type_variation = &"ActionButton"
	if _queue:
		_button(buttons, "Skip all", _close)
	buttons.modulate.a = 0.0
	for button: Button in buttons.get_children():
		button.disabled = true
	for label in after:
		label.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_method(func(t: float) -> void:
		for die in dice:
			die.tumble(t), 0.0, 1.0, ROLL_TIME)
	for label in after:
		_tween.tween_property(label, "modulate:a", 1.0, 0.12)
	_tween.tween_callback(func() -> void:
		for button: Button in buttons.get_children():
			button.disabled = false)
	_tween.tween_property(buttons, "modulate:a", 1.0, 0.12)


func _button(row: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.x = 110
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _text(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	_box.add_child(label)
	return label


class Die:
	extends Control

	const ICONS := {Dice.Face.HIT: "hit", Dice.Face.CRIT: "cirt", Dice.Face.BLANK: "blank", Dice.Face.FOCUS: "focus"}
	const COLORS := {Dice.Face.HIT: Palette.TEXT, Dice.Face.CRIT: Palette.CREDIT,
		Dice.Face.BLANK: Palette.MUTED, Dice.Face.FOCUS: Palette.SIGNAL}

	var face := Dice.Face.BLANK
	var _shown := Dice.Face.BLANK

	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	## [param t] runs from 0 to 1; the die settles on its face at the end.
	func tumble(t: float) -> void:
		_shown = face if t >= 1.0 else ((int(t * 12.0) + get_index()) % 4) as Dice.Face
		pivot_offset = size / 2
		rotation = 0.0 if t >= 1.0 else sin(t * 25.0 + get_index()) * 0.35 * (1.0 - t)
		queue_redraw()

	## An eight-sided die seen face on: a hexagon around the upward triangle.
	func _draw() -> void:
		var color: Color = COLORS[_shown]
		var centre := size / 2
		var corners := PackedVector2Array()
		for i in 6:
			corners.append(centre + Vector2.from_angle(TAU * i / 6.0 - PI / 2) * size.x / 2)
		var front := PackedVector2Array([corners[0], corners[2], corners[4]])
		draw_colored_polygon(corners, Palette.SPACE.lerp(color, 0.18))
		draw_colored_polygon(front, Palette.HULL_LIGHT.lerp(color, 0.12))
		var outline := corners.duplicate()
		outline.append(corners[0])
		draw_polyline(outline, color, 1.5, true)
		front.append(corners[0])
		draw_polyline(front, Color(color, 0.7), 1.0, true)
		var icon: Texture2D = load("res://images/%s.svg" % ICONS[_shown])
		draw_texture_rect(icon, Rect2(centre - Vector2(6.5, 6.5), Vector2(13, 13)), false, color)
