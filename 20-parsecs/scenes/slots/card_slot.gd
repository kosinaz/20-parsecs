## A place on the player board that holds one card. Its buttons are whatever
## subset of Deliver, Repair, Barter, Move, Drop and Kill the scene contains.
class_name CardSlot
extends Panel

signal action_pressed(slot: CardSlot, action: StringName)

enum Kind { GEAR, CARGO, CARGO_MOD, MOD, CREW, CONTRACT }

@export var kind := Kind.CARGO

var card: CardData
## A captured bounty, waiting to be delivered or killed.
var captured := false
var bartering: bool:
	get:
		var button := _button(&"Barter")
		return button != null and button.button_pressed

@onready var _views: Array[Node] = find_children("*", "VBoxContainer").filter(
	func(n: Node) -> bool: return n is CardView)
@onready var _buttons_row: Control = get_node_or_null("%Buttons")


func _ready() -> void:
	for action: StringName in [&"Deliver", &"Repair", &"Move", &"Drop", &"Kill"]:
		var button := _button(action)
		if button:
			button.pressed.connect(action_pressed.emit.bind(self, action))
	var barter := _button(&"Barter")
	if barter:
		barter.toggled.connect(func(_on: bool) -> void: action_pressed.emit(self, &"Barter"))


func can_hold(value: CardData) -> bool:
	match kind:
		Kind.GEAR:
			return value is ItemData and value.is_gear
		Kind.CARGO:
			return value is CargoData
		Kind.CARGO_MOD:
			return value is CargoData or (value is ItemData and not value.is_gear)
		Kind.MOD:
			return (value is ItemData and not value.is_gear) or Loadout.is_compartment(value)
		Kind.CREW:
			return value is CrewData
		Kind.CONTRACT:
			return value is BountyData or value is JobData
	return false


func put(value: CardData) -> void:
	card = value
	captured = false
	_redraw()


## Empties the slot and returns what was in it.
func take() -> CardData:
	var taken := card
	card = null
	captured = false
	var barter := _button(&"Barter")
	if barter:
		barter.set_pressed_no_signal(false)
	_redraw()
	return taken


func capture() -> void:
	captured = true
	_redraw()


## Enables the buttons. [param active] is true during the action step on a planet.
func refresh(active: bool, game: Game) -> void:
	if card == null:
		theme_type_variation = &"CardPanel"
		return
	var cargo := card as CargoData
	var bounty := card as BountyData
	var deliver := _button(&"Deliver")
	if deliver:
		var destination := ""
		if cargo:
			destination = cargo.destination
		elif bounty and captured:
			destination = bounty.destination
		deliver.visible = destination != ""
		deliver.disabled = not (active and destination == game.board.player_space.planet_name)
		_highlight(deliver, game)
	var kill := _button(&"Kill")
	if kill:
		kill.visible = captured
		kill.disabled = not active
	var repair := _button(&"Repair")
	if repair:
		repair.visible = card.id == &"shield_upgrade"
		repair.disabled = not active or game.repaired or game.loadout.ship.damage == 0
	var barter := _button(&"Barter")
	if barter:
		barter.disabled = not active or game.acted
	var move := _button(&"Move")
	if move:
		move.disabled = not active or game.loadout.move_target(self) == null
	# The whole card turns green when its delivery is ready.
	theme_type_variation = &"ReadyCard" if can_deliver() else &"CardPanel"


func _highlight(button: Button, game: Game) -> void:
	if button.visible and not button.disabled:
		button.theme_type_variation = &"ReadyButton"
		button.add_to_group(Juice.ATTENTION)
	else:
		button.theme_type_variation = &"ActionButton"
		game.juice.calm(button)


## True when this card can be delivered here and now.
func can_deliver() -> bool:
	var button := _button(&"Deliver")
	return card != null and button != null and button.visible and not button.disabled


func _button(action: StringName) -> Button:
	return get_node_or_null("%" + action) as Button


func _redraw() -> void:
	for view: CardView in _views:
		if &"captured" in view:
			view.set(&"captured", captured)
		view.show_card(card if card and view.handles(card) else null)
	if _buttons_row:
		_buttons_row.visible = card != null
