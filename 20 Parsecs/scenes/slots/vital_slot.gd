## The character or the ship: a card with a health bar.
class_name VitalSlot
extends TextureRect

var card: CardData
var damage := 0
var max_health := 0
var defeated := false

@onready var _view: CardView = find_children("*", "VBoxContainer").filter(
	func(n: Node) -> bool: return n is CardView)[0]
@onready var _bar: TextureProgressBar = find_children("*", "TextureProgressBar")[0]
@onready var _label: Label = _bar.get_child(0)


## Installs a new, undamaged card.
func put(value: CardData) -> void:
	card = value
	damage = 0
	defeated = false
	_view.show_card(card)


func update_health(health: int) -> void:
	max_health = health
	_apply()


func suffer(amount: int) -> void:
	damage += maxi(amount, 0)
	_apply()


## Heals [param amount] damage, or everything when 0.
func heal(amount := 0) -> void:
	defeated = false
	damage = 0 if amount == 0 else maxi(damage - amount, 0)
	_apply()


func _apply() -> void:
	if damage >= max_health:
		defeated = true
		damage = max_health
	_bar.max_value = max_health
	_bar.value = damage
	_label.text = "%d/%d" % [max_health - damage, max_health]
