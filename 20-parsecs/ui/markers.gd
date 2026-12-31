## Flags the destinations of every revealed card, both owned and on the market.
class_name Markers
extends Node2D

var _shown := ""


func refresh(game: Game) -> void:
	# destination -> entries of {icon, text, owned}
	var found := {}
	for slot in game.loadout.all_slots():
		if slot.visible and slot.card:
			_collect(found, slot.card, true, slot.captured)
	for market: MarketDeck in game.get_node("%Market").get_children():
		if market.deck.front():
			_collect(found, market.deck.front(), false, false)
	var spots := {}
	for destination: String in found:
		var space := game.board.find_destination(destination)
		if space:
			spots[destination] = space.position
	var signature := str(found) + str(spots)
	if signature == _shown:
		return
	_shown = signature
	for child in get_children():
		child.queue_free()
	for destination: String in spots:
		_add(game, destination, spots[destination], found[destination])


func _collect(found: Dictionary, card: CardData, owned: bool, captured: bool) -> void:
	var destination := ""
	var icon := ""
	var what := ""
	if card is CargoData:
		destination = card.destination
		icon = "cargo"
		what = "Deliver cargo"
	elif card is BountyData:
		destination = card.destination
		icon = "bounty"
		what = "Deliver %s%s" % [card.title, "" if captured else " (capture first)"]
	elif card is JobData:
		destination = card.destination
		icon = "job"
		what = "Job: " + card.title
	if destination == "":
		return
	if not found.has(destination):
		found[destination] = []
	found[destination].append({"icon": icon, "text": what, "owned": owned})


func _add(game: Game, destination: String, at: Vector2, entries: Array) -> void:
	var owned := entries.any(func(e: Dictionary) -> bool: return e.owned)
	var panel := PanelContainer.new()
	var style := Palette.box(Color(Palette.SPACE, 0.92), Palette.CREDIT if owned else Palette.SIGNAL, 6, 2 if owned else 1)
	style.set_content_margin_all(2)
	panel.add_theme_stylebox_override(&"panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 1)
	panel.add_child(row)
	var lines: PackedStringArray = [destination]
	var icons: Array[String] = []
	for entry: Dictionary in entries:
		lines.append("%s: %s" % ["Yours" if entry.owned else "On the market", entry.text])
		if entry.icon in icons:
			continue
		icons.append(entry.icon)
		var rect := TextureRect.new()
		rect.texture = load("res://images/%s.svg" % entry.icon)
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.modulate = Palette.CREDIT if entry.owned else Palette.TEXT
		row.add_child(rect)
	panel.tooltip_text = "\n".join(lines)
	panel.position = at + Vector2(14, -18)
	# Clicking the flag counts as clicking the space beneath it.
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			game.board.press(game.board.find_destination(destination)))
	add_child(panel)
	panel.scale = Vector2.ZERO
	panel.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(panel, "scale", Vector2.ONE, 0.3)
