extends CardView

## Item name -> node that illustrates its combat effect.
const COMBAT_NODES := {
	&"vibroknife": "Knife", &"blaster_rifle": "Rifle", &"vibroax": "Ax",
	&"jetpack": "Jet", &"plastoid_armor": "Plast",
}


func handles(value: CardData) -> bool:
	return value is ItemData and value.is_gear


func _render() -> void:
	var c := card as ItemData
	for node_name: String in ["Trait", "Armor", "Info", "ArmorInfo"]:
		_set_shown(node_name, c.is_armor)
	_set_text("ArmorLabel", c.armor)
	_set_shown("Buff", c.attack > 0 or c.is_armor)
	_set_shown("Robe", c.id == &"robe")
	_set_shown("Combat", c.id in COMBAT_NODES)
	for id: StringName in COMBAT_NODES:
		_set_shown(COMBAT_NODES[id], id == c.id)
	_set_shown("KnifeSkill", c.id == &"vibroknife")
	_set_text("BuyLabel", "%dK" % c.buy)
	_set_shown("Attack", c.attack > 0)
	_set_text("AttackLabel", c.attack)
