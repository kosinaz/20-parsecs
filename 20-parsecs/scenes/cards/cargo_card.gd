extends CardView


func handles(value: CardData) -> bool:
	return value is CargoData


func _render() -> void:
	var c := card as CargoData
	var illegal := c.special == CargoData.Special.ILLEGAL
	var compartment := c.special == CargoData.Special.COMPARTMENT
	_set_shown("Holotable", c.special == CargoData.Special.HOLOTABLE)
	for node_name: String in ["Trait", "RollContainer", "FailContainer"]:
		_set_shown(node_name, illegal)
	_set_shown("Cargo", not compartment)
	for node_name: String in ["CargoMod", "BuffContainer", "BuffContainer2"]:
		_set_shown(node_name, compartment)
	_set_text("BuyLabel", "%dK" % c.buy)
	_set_shown("ToContainer", c.destination != "")
	_set_text("To", c.destination)
	_set_shown("SuccessContainer", c.destination != "")
	_set_shown("Sell", c.sell > 0)
	_set_text("Sell", "%dK" % c.sell)
	_set_shown("Rep", c.rep != "")
	for faction: String in Factions.ALL:
		_set_shown(faction, faction == c.rep)
	_set_shown("Fame", c.fame > 0)
	_set_text("FameLabel", c.fame)


func help_text() -> String:
	var c := card as CargoData
	match c.special:
		CargoData.Special.HOLOTABLE:
			return "Cargo\nAs long as you have at least 2 crews, have 1 more fame."
		CargoData.Special.COMPARTMENT:
			return "Cargo/Mod\nGain an extra cargo slot. When delivering illegal cargo, if you roll blank, you successfully deliver the cargo."
	var illegal := c.special == CargoData.Special.ILLEGAL
	var rewards: PackedStringArray = []
	if c.fame > 0:
		rewards.append("%d fame" % c.fame)
	if c.sell > 0:
		rewards.append("%dK" % c.sell)
	if c.rep != "":
		rewards.append("1 %s reputation" % Factions.NAMES[c.rep])
	var text := "%sCargo\nDeliver it to %s to gain %s." % [
		"Illegal " if illegal else "", c.destination, " and ".join(rewards)]
	if illegal:
		text += " To successfully deliver it, roll a hit. Otherwise face a random encounter."
	return text
