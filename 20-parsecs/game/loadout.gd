## Everything the player is carrying: the character, the ship and all card slots.
## Answers "what do I have?" questions and keeps the slots consistent with the ship.
class_name Loadout
extends RefCounted

signal card_discarded(card: CardData)

## The seat that owns these cards.
var owner: PlayerState
var character: VitalSlot
var ship: VitalSlot
var gear: Array[CardSlot] = []
var contracts: Array[CardSlot] = []
var cargo: Array[CardSlot] = []
var cargo_mod: CardSlot
var mod: CardSlot
var crew: Array[CardSlot] = []


func all_slots() -> Array[CardSlot]:
	var slots: Array[CardSlot] = []
	slots.append_array(gear)
	slots.append_array(contracts)
	slots.append_array(cargo)
	slots.append_array([cargo_mod, mod])
	slots.append_array(crew)
	return slots


## Slots that can carry cargo and mods, in the order the Move button cycles them.
func hold() -> Array[CardSlot]:
	var slots := cargo.duplicate()
	slots.append_array([cargo_mod, mod])
	return slots


func cards() -> Array[CardData]:
	var result: Array[CardData] = []
	for slot in all_slots():
		if slot.visible and slot.card:
			result.append(slot.card)
	return result


func ship_data() -> ShipData:
	return ship.card as ShipData


func has_item(id: StringName) -> bool:
	return cards().any(func(c: CardData) -> bool: return c is ItemData and c.id == id)


func has_crew(id: StringName) -> bool:
	return crew.any(func(s: CardSlot) -> bool: return s.visible and s.card and s.card.id == id)


func crew_count() -> int:
	return crew.filter(func(s: CardSlot) -> bool: return s.card != null).size()


func skill_ranks(skill: String) -> int:
	var members: Array = [character.card]
	members.append_array(cards().filter(func(c: CardData) -> bool: return c is CrewData))
	var ranks := 0
	for member: CrewData in members:
		ranks += member.skills.count(skill)
	return ranks


func has_skill(skill: String) -> bool:
	return skill_ranks(skill) > 0


func ground_attack() -> int:
	var total: int = (character.card as CharacterData).attack
	for card in cards():
		if card is ItemData and card.is_gear:
			total += card.attack
		elif card is CrewData:
			total += card.ground_attack
	if has_item(&"vibroknife") and (has_skill("stealth") or has_skill("strength")):
		total += 1
	return total


func ship_attack() -> int:
	var total := ship_data().attack
	for card in cards():
		if card is ItemData and not card.is_gear:
			total += card.attack
	return total


func speed() -> int:
	var total := ship_data().speed
	if owner and owner.ability == &"jace":
		total += 2
	for card in cards():
		if card is ItemData:
			total += card.speed
	return total


func max_health(for_ship: bool) -> int:
	var total: int = ship_data().armor if for_ship else (character.card as CharacterData).armor
	for card in cards():
		if card is ItemData and card.is_gear != for_ship:
			total += card.armor
		elif card is CrewData:
			total += card.ship_armor if for_ship else card.ground_armor
	return total


## The slot a newly acquired card would go into, or null if there is no room.
## Bartered slots count as free because they are emptied by the purchase.
func find_slot(card: CardData) -> CardSlot:
	var candidates: Array[CardSlot] = []
	if card is BountyData or card is JobData:
		candidates = contracts
	elif card is CrewData:
		candidates = crew
	elif card is ItemData and card.is_gear:
		candidates = gear
	elif card is ItemData:
		candidates = [mod, cargo_mod]
	else:
		candidates = hold()
	for slot in candidates:
		if not slot.visible or not slot.can_hold(card):
			continue
		if slot.card and not slot.bartering:
			continue
		if card is ItemData and card.is_armor and _wears_other_armor(slot):
			continue
		return slot
	return null


## Only one armor item can be worn.
func _wears_other_armor(target: CardSlot) -> bool:
	return gear.any(func(s: CardSlot) -> bool:
		return s != target and not s.bartering and s.card is ItemData and s.card.is_armor)


func free_contract_slot() -> CardSlot:
	for slot in contracts:
		if slot.card == null:
			return slot
	return null


func free_crew_slot() -> CardSlot:
	for slot in crew:
		if slot.visible and slot.card == null:
			return slot
	return null


## The contract slot holding an uncaptured bounty on this contact, if any.
func bounty_slot(contact_name: String) -> CardSlot:
	for slot in contracts:
		if slot.card is BountyData and not slot.captured and slot.card.id == contact_name.to_lower():
			return slot
	return null


## Where the Move button would take the card in [param from], or null.
func move_target(from: CardSlot) -> CardSlot:
	var slots := hold()
	var start := slots.find(from)
	if start < 0 or from.card == null:
		return null
	for offset in range(1, slots.size()):
		var target: CardSlot = slots[(start + offset) % slots.size()]
		if not target.visible or not target.can_hold(from.card):
			continue
		if target.card and not from.can_hold(target.card):
			continue
		return target
	return null


## Moves the card, swapping with whatever is in the target.
func move(from: CardSlot, to: CardSlot) -> void:
	var moving := from.take()
	var other := to.take()
	to.put(moving)
	if other:
		from.put(other)
	refresh()


func discard(slot: CardSlot) -> void:
	var card := slot.take()
	if card:
		card_discarded.emit(card)
	refresh()


func discard_bartered() -> void:
	# Collect first: emptying a compartment can move other cards around.
	var traded := all_slots().filter(func(s: CardSlot) -> bool: return s.bartering)
	for slot: CardSlot in traded:
		var card := slot.take()
		if card:
			card_discarded.emit(card)
	refresh()


func discount() -> int:
	var total := 0
	for slot in all_slots():
		if slot.bartering and slot.card:
			total += slot.card.buy
	return total


## Shows the slots the ship (and its cargo) provide, and rehomes cards from lost slots.
func refresh() -> void:
	var data := ship_data()
	cargo[1].visible = data.cargo > 1
	cargo_mod.visible = data.cargo_mods > 0
	mod.visible = data.mods > 0
	for i in range(1, crew.size()):
		crew[i].visible = data.crew > i
	_rehome([cargo[1], cargo_mod, mod])
	# The third cargo slot exists only while a smuggling compartment is installed.
	cargo[2].visible = hold().any(func(s: CardSlot) -> bool:
		return s.visible and Loadout.is_compartment(s.card))
	_rehome([cargo[2]])
	for slot in crew:
		if not slot.visible and slot.card:
			slot.take()
	character.update_health(max_health(false))
	ship.update_health(max_health(true))


func _rehome(slots: Array) -> void:
	for slot: CardSlot in slots:
		if slot.visible or slot.card == null:
			continue
		var card := slot.take()
		var free := hold().filter(func(s: CardSlot) -> bool:
			return s.visible and s.card == null and s.can_hold(card))
		if free.is_empty():
			card_discarded.emit(card)
		else:
			free[0].put(card)


static func is_compartment(card: CardData) -> bool:
	return card is CargoData and card.special == CargoData.Special.COMPARTMENT
