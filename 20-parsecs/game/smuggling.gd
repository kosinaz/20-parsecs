## Delivering illegal cargo: roll a hit, or face a random encounter.
class_name Smuggling


class Encounter:
	var text := "Smuggling failed!\nEncounter step will be skipped!"
	## Up to two {"text": String, "action": Callable} entries.
	var choices: Array[Dictionary] = []

	func add(label: String, action: Callable) -> void:
		choices.append({"text": label, "action": action})


static func succeeds(face: Dice.Face, has_compartment: bool) -> bool:
	return face == Dice.Face.HIT or (face == Dice.Face.BLANK and has_compartment)


static func deliver(game: Game, slot: CardSlot, rep_lost := "", penalty := 0) -> void:
	var cargo := slot.card as CargoData
	game.player.illegal_delivered += 1
	game.player.change_rep(rep_lost, -1)
	game.gain_fame(cargo.fame)
	game.player.add_money(cargo.sell - penalty)
	game.loadout.discard(slot)


static func _keep(game: Game, rep_lost: String) -> void:
	game.player.change_rep(rep_lost, -1)


## Builds the encounter for a failed roll. Every choice returns true when the dialog should close.
static func encounter(face: Dice.Face, game: Game, slot: CardSlot) -> Encounter:
	var e := Encounter.new()
	var card := randi() % 4
	match face:
		Dice.Face.CRIT:
			match card:
				0:
					_deliver_or(e, game, slot, "A")
					e.add("Keep Cargo", func() -> bool: return true)
				1:
					_deliver_or(e, game, slot, "B")
					_pay_off(e, game, slot)
				2:
					_attack(e, game, slot, false)
					e.add("Drop", func() -> bool:
						game.loadout.discard(slot)
						return true)
				3:
					_attack(e, game, slot, true)
		Dice.Face.FOCUS:
			match card:
				0:
					_deliver_or(e, game, slot, "D")
					e.add("Keep Cargo", func() -> bool: return true)
				1:
					_deliver_or(e, game, slot, "A")
					_pay_off(e, game, slot)
				2:
					_test(e, game, slot, "stealth", game.board.player_space.faction)
				3:
					_test(e, game, slot, "influence", "C")
		_:
			match card:
				0:
					_deliver_or(e, game, slot, "B")
					e.add("Keep Cargo", func() -> bool: return true)
				1:
					_deliver_or(e, game, slot, "D")
					_pay_off(e, game, slot)
				2:
					_test(e, game, slot, "piloting", game.board.player_space.faction)
				3:
					if game.player.rep("C") == 1:
						e.text += "\nYour Cimp Reputation saved you!"
						_deliver_or(e, game, slot, "")
					else:
						_test(e, game, slot, "stealth", "C")
	return e


static func _deliver_or(e: Encounter, game: Game, slot: CardSlot, rep_lost: String) -> void:
	var label := "Deliver" if rep_lost == "" else "Deliver -1%sR" % rep_lost
	e.add(label, func() -> bool:
		deliver(game, slot, rep_lost)
		return true)


static func _pay_off(e: Encounter, game: Game, slot: CardSlot) -> void:
	e.add("Deliver -6K", func() -> bool:
		deliver(game, slot, "", 6)
		return true)


## A passed test delivers the cargo; a failed one keeps it and may cost reputation.
static func _test(e: Encounter, game: Game, slot: CardSlot, skill: String, rep_lost: String) -> void:
	if game.skill_test(skill):
		e.text += "\n%s Test passed!" % skill.capitalize()
		_deliver_or(e, game, slot, "")
		return
	e.text += "\n%s Test failed!" % skill.capitalize()
	var label := "Keep Cargo" if rep_lost == "" else "Keep Cargo -1%sR" % rep_lost
	e.add(label, func() -> bool:
		_keep(game, rep_lost)
		return true)


## The fight replaces the dialog's contents with its outcome.
static func _attack(e: Encounter, game: Game, slot: CardSlot, on_ship: bool) -> void:
	e.add("Attack 3%s" % ("S" if on_ship else "G"), func() -> bool:
		var loadout := game.loadout
		var target := loadout.ship if on_ship else loadout.character
		var result := Combat.ship(loadout.ship_attack(), 3, loadout) if on_ship \
			else Combat.ground(loadout.ground_attack(), 3, loadout)
		target.suffer(result.taken)
		var next := Encounter.new()
		var end_turn := func() -> bool: return true
		if not result.won:
			next.text = "You failed the combat!"
			next.add("End Turn", end_turn)
		elif target.defeated:
			next.text = "You would have won the combat,\nbut suffered too much damage.\nYou are defeated!"
			next.add("End Turn", end_turn)
		else:
			next.text = "You won the combat!"
			_deliver_or(next, game, slot, "")
		game.show_smuggling(next)
		return false)
