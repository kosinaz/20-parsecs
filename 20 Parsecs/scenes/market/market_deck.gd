## One of the six face-up market decks, with Buy (or Take) and Skip buttons.
class_name MarketDeck
extends TextureRect

signal buy_pressed(market: MarketDeck)
signal skip_pressed(market: MarketDeck)

@export var card_list: CardList
@export var deck_id: StringName

var deck: Deck

@onready var _views: Array[Node] = find_children("*", "VBoxContainer").filter(
	func(n: Node) -> bool: return n is CardView)
@onready var _buy: Button = get_node("%Buy" if has_node("%Buy") else "%Take")
@onready var _skip: Button = %Skip


func _ready() -> void:
	deck = Deck.new(card_list, deck_id)
	_buy.pressed.connect(buy_pressed.emit.bind(self))
	_skip.pressed.connect(skip_pressed.emit.bind(self))
	redraw()


func redraw() -> void:
	var card := deck.front()
	for view: CardView in _views:
		view.show_card(card if card and view.handles(card) else null)


func refresh(active: bool, game: Game) -> void:
	var card := deck.front()
	_skip.disabled = not active or card == null or game.acted or game.skipped
	_buy.disabled = not active or card == null or game.acted or not game.can_acquire(card)
	if card:
		var reason := game.block_reason(card)
		_buy.tooltip_text = reason if reason else "Buy this card"
	# Contracts are free and their button shows only an icon.
	if card == null or card is BountyData or card is JobData:
		return
	var yard := card is ShipData and (card as ShipData).used_yard
	_buy.text = "5K+" if yard else "%dK" % game.price(card)
	var ship_credit := card is ShipData and game.loadout.ship_data().buy > 0
	if game.loadout.discount() > 0 or ship_credit:
		_buy.text += "*"
