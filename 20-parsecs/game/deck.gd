## A shuffled draw pile.
class_name Deck
extends RefCounted

var _cards: Array[CardData] = []


func _init(list: CardList, id: StringName, shuffled := true) -> void:
	_cards.assign(list.cards)
	for card in _cards:
		card.source = id
	if shuffled:
		_cards.shuffle()


## The revealed card, or null when the pile is empty.
func front() -> CardData:
	return null if _cards.is_empty() else _cards[0]


func draw() -> CardData:
	return null if _cards.is_empty() else _cards.pop_front()


func put_back(card: CardData) -> void:
	_cards.append(card)


func skip() -> void:
	if not _cards.is_empty():
		put_back(draw())


func remove(card: CardData) -> void:
	_cards.erase(card)


func shuffle() -> void:
	_cards.shuffle()


func cards() -> Array[CardData]:
	return _cards.duplicate()
