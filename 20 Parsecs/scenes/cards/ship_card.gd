extends CardView


func handles(value: CardData) -> bool:
	return value is ShipData


func _render() -> void:
	var c := card as ShipData
	_set_shown("Used", c.used_yard)
	_set_shown("Data", not c.used_yard)
	if c.used_yard:
		return
	_set_text("BuyLabel", "%dK" % c.buy)
	_set_text("Speed", c.speed)
	_set_text("Attack", c.attack)
	_set_text("Armor", c.armor)
	_set_text("Cargo", c.cargo)
	_set_shown("CargoModContainer", c.cargo_mods > 0)
	_set_text("CargoMod", c.cargo_mods)
	_set_shown("ModContainer", c.mods > 0)
	_set_text("Mod", c.mods)
	_set_text("Crew", c.crew)


func help_text() -> String:
	var c := card as ShipData
	if c.used_yard:
		return "Ship\nBuy any ship that is more expensive than the one you have, but suffer 3 damage."
	var text := "Ship\n%d speed\n%d ship attack\n%d ship armor\n%d cargo slot\n" % [
		c.speed, c.attack, c.armor, c.cargo]
	if c.cargo_mods > 0:
		text += "1 cargo/mod slot\n"
	if c.mods > 0:
		text += "1 mod slot\n"
	return text + "%d crew slot\n" % c.crew
