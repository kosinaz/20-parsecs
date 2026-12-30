extends CardView

## Mod name -> node that illustrates its combat effect.
const COMBAT_NODES := {
	&"targeting_computer": "Computer", &"maneuvering_thrusters": "Thruster",
	&"ion_cannon": "Cannon", &"autoblaster": "Blaster",
}


func handles(value: CardData) -> bool:
	return value is ItemData and not value.is_gear


func _render() -> void:
	var c := card as ItemData
	_set_shown("Buff", c.attack > 0 or c.armor > 0 or c.speed > 0)
	_set_shown("Attack", c.attack > 0)
	_set_shown("Armor", c.armor > 0)
	_set_shown("Speed", c.speed > 0)
	_set_shown("Shield", c.id == &"shield_upgrade")
	_set_shown("Combat", c.id in COMBAT_NODES)
	for id: StringName in COMBAT_NODES:
		_set_shown(COMBAT_NODES[id], id == c.id)
	_set_shown("Torpedo", c.id in [&"torpedo", &"chrome"])
	_set_shown("Patrol", c.id == &"torpedo")
	_set_text("BuyLabel", "%dK" % c.buy)
