## One offer in the used ship yard.
class_name UsedShip
extends TextureRect

signal buy_pressed(ship: ShipData)

var ship: ShipData

@onready var _view: CardView = find_children("*", "VBoxContainer").filter(
	func(n: Node) -> bool: return n is CardView)[0]
@onready var _buy: Button = %Buy


func _ready() -> void:
	_buy.pressed.connect(func() -> void: buy_pressed.emit(ship))


func put(value: ShipData) -> void:
	ship = value
	_view.show_card(ship)


func refresh(game: Game) -> void:
	_buy.text = "%dK" % game.price(ship)
	if game.loadout.discount() > 0 or game.loadout.ship_data().buy > 0:
		_buy.text += "*"
	_buy.disabled = game.acted or game.player.money < game.price(ship)
