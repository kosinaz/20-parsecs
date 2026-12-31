## Root of the game: runs the turn loop (planning -> action -> encounter)
## and connects the board, the market, the player's cards and the popups.
class_name Game
extends Node2D

enum Phase { PLANNING, ACTION, ENCOUNTER }

const STARTING_MONEY := 4
const FAME_TO_WIN := 10
const USED_YARD_FEE := 5
const USED_SHIP_DAMAGE := 3
const DEFEAT_PENALTY := 3

var phase := Phase.PLANNING
var turn := 1
var player := PlayerState.new()
var loadout := Loadout.new()
## Market limits for the current action step.
var acted := false
var skipped := false
var repaired := false

var _skip_encounter := false
var _decks: Dictionary[StringName, Deck] = {}
var _contact_pools: Array = []
var _crew_cards: Dictionary[String, CardData] = {}
var _job_offers: Dictionary[String, CardData] = {}
## Contract slot of the bounty being confronted.
var _target: CardSlot
## Contract the Job button will start.
var _job_slot: CardSlot
var _contact := ""
var _offer: Contacts.Offer
var _won := false

@onready var board: Board = %Board
@onready var dialogs: Dialogs = %Dialogs
@onready var _markets: Array[Node] = %Market.get_children()
@onready var _used_ships: Array[Node] = %UsedShipMarket.get_children()


func _ready() -> void:
	_setup_cards()
	_connect_signals()
	player.add_money(STARTING_MONEY)
	var shortcuts := Shortcuts.new()
	add_child(shortcuts)
	shortcuts.setup(self)
	_start_planning()


func _setup_cards() -> void:
	loadout.character = %Character
	loadout.ship = %Ship
	loadout.gear.assign([%GearSlot, %GearSlot2])
	loadout.contracts.assign([%BountyJobSlot, %BountyJobSlot2])
	loadout.cargo.assign([%CargoSlot, %CargoSlot2, %CargoSlot3])
	loadout.cargo_mod = %CargoModSlot
	loadout.mod = %ModSlot
	loadout.crew.assign([%CrewSlot, %CrewSlot2, %CrewSlot3])

	for market: MarketDeck in _markets:
		_decks[market.deck_id] = market.deck
	for card: CardData in _load_cards("contact_jobs"):
		card.source = &"job"
		_job_offers[card.id] = card
	for card: CardData in _load_cards("crew"):
		_crew_cards[card.id] = card
	for pool: Array in Contacts.POOLS:
		var shuffled := pool.duplicate()
		shuffled.shuffle()
		_contact_pools.append(shuffled)

	loadout.character.put(_load_cards("characters")[0])
	loadout.ship.put(_load_cards("starter_ships")[0])
	loadout.refresh()

	var yard := _load_cards("ships").filter(func(c: ShipData) -> bool: return not c.used_yard)
	yard.sort_custom(func(a: ShipData, b: ShipData) -> bool: return a.buy < b.buy)
	for i in _used_ships.size():
		_used_ships[i].put(yard[i])


func _load_cards(list: String) -> Array[CardData]:
	return (load("res://data/%s.tres" % list) as CardList).cards


func _connect_signals() -> void:
	%Gain2K.pressed.connect(_on_gain_money_pressed)
	%Recover.pressed.connect(_on_recover_pressed)
	%Finish.pressed.connect(_start_encounter)
	%Explore.pressed.connect(_end_encounter)
	%Job.pressed.connect(_on_job_pressed)
	%Attack.pressed.connect(_on_attack_pressed)

	board.space_pressed.connect(_on_space_pressed)
	board.contact_pressed.connect(_on_contact_pressed)
	loadout.card_discarded.connect(_on_card_discarded)
	for slot in loadout.all_slots():
		slot.action_pressed.connect(_on_slot_action)
	for market: MarketDeck in _markets:
		market.buy_pressed.connect(_on_buy_pressed)
		market.skip_pressed.connect(_on_skip_pressed)
	for offer: UsedShip in _used_ships:
		offer.buy_pressed.connect(_on_used_ship_pressed)

	dialogs.encounter_closed.connect(_end_encounter)
	dialogs.bounty_attack_chosen.connect(_fight_bounty)
	dialogs.bounty_talk_chosen.connect(_meet_contact)
	dialogs.bounty_kill_chosen.connect(_on_bounty_killed)
	dialogs.bounty_capture_chosen.connect(_on_bounty_captured)
	dialogs.join_chosen.connect(_on_join_chosen)
	dialogs.service_chosen.connect(_on_service_chosen)
	dialogs.offer_dismissed.connect(_end_encounter)
	dialogs.smuggling_resolved.connect(_start_encounter)


# --- Turn loop -------------------------------------------------------------

func _start_planning() -> void:
	# The map is needed now.
	%LoadoutToggle.set_open(false)
	phase = Phase.PLANNING
	var character := loadout.character
	var ship := loadout.ship
	%Gain2K.disabled = false
	%Recover.disabled = false
	var message := ""
	if character.defeated or ship.defeated:
		message = "You are defeated and lost %dK! Recover!" % DEFEAT_PENALTY
		%Gain2K.disabled = true
		player.add_money(-DEFEAT_PENALTY)
		board.hide_moves()
	else:
		if character.damage > 0 or ship.damage > 0:
			message = "Move or Gain 2K or Recover!"
		else:
			message = "Move to a highlighted space or planet or Gain 2K!"
			%Recover.disabled = true
		var blockers := board.patrols.values() \
			.filter(func(p: Patrol) -> bool: return player.rep(p.faction) != 1) \
			.map(func(p: Patrol) -> Space: return p.space)
		board.show_moves(board.reachable(loadout.speed(), blockers))
	_announce("Planning", message)
	refresh()


func _start_action() -> void:
	phase = Phase.ACTION
	board.hide_moves()
	%Gain2K.disabled = true
	%Recover.disabled = true
	%Finish.disabled = false
	acted = false
	skipped = false
	repaired = false
	_announce("Action", "Perform any number or no actions, then press Finish!")
	refresh()


func _start_encounter() -> void:
	phase = Phase.ENCOUNTER
	%Finish.disabled = true
	refresh()
	if _skip_encounter:
		_skip_encounter = false
		_end_encounter()
		return

	var here := board.player_space
	var patrol := _patrol_here()
	var hostile := board.patrols.values().any(func(p: Patrol) -> bool:
		return p.space == here and player.rep(p.faction) == -1)
	var crew_target := _crewed_bounty()
	_job_slot = _job_here(not hostile)
	var contacts := here.is_planet() and not hostile

	%Explore.disabled = hostile
	%Attack.disabled = patrol == null and crew_target == null
	%Job.disabled = _job_slot == null
	board.set_contacts_enabled(contacts)

	var options: PackedStringArray = []
	if not hostile:
		options.append("Skip")
	if not %Attack.disabled:
		options.append("Attack the patrol" if patrol else "Attack your target")
	if _job_slot:
		options.append("Start your job")
	if contacts:
		options.append("Interact with a contact")
	var text := options[-1]
	if options.size() > 1:
		text = ", ".join(options.slice(0, -1)) + " or " + text
	_announce("Encounter", text + ".")


func _end_encounter() -> void:
	%Explore.disabled = true
	%Attack.disabled = true
	%Job.disabled = true
	board.set_contacts_enabled(false)
	turn += 1
	_start_planning()


func _announce(step: String, message: String) -> void:
	%TurnIndicator.text = "Turn %d, %s Step\n%s" % [turn, step, message]


## Re-evaluates every button and label. Call after anything changes.
func refresh() -> void:
	var active := phase == Phase.ACTION and board.player_space.is_planet()
	for market: MarketDeck in _markets:
		market.refresh(active, self)
	for slot in loadout.all_slots():
		slot.refresh(active, self)
	for offer: UsedShip in _used_ships:
		offer.visible = offer.ship.buy > loadout.ship_data().buy
		offer.refresh(self)
	var dim := Color.WHITE if phase == Phase.ACTION else Color(0.72, 0.72, 0.78)
	for row: CanvasItem in [%Market, %CharacterSlots, %ShipSlots]:
		row.modulate = dim
	_update_hud()


func _update_hud() -> void:
	%LoadoutToggle.update_summary(loadout)
	%Money.text = "Money: %dK" % player.money
	var fame := total_fame()
	%Fame.text = "Fame: %d/%d" % [fame, FAME_TO_WIN]
	var reputations: PackedStringArray = ["Reputations:"]
	var patrol_lines: PackedStringArray = ["Patrols:"]
	for faction in Factions.ALL:
		reputations.append("%s: %d%sR" % [Factions.NAMES[faction], player.rep(faction), faction])
		patrol_lines.append(board.patrols[faction].description())
	%Reputations.text = "\n".join(reputations)
	%Patrols.text = "\n".join(patrol_lines)
	if fame >= FAME_TO_WIN and not _won:
		_won = true
		dialogs.show_victory(turn)


# --- Rules shared with jobs, contacts and smuggling -------------------------

func skill_test(skill: String) -> bool:
	return Dice.skill_test(loadout.skill_ranks(skill))


func hurt_character(amount: int) -> void:
	loadout.character.suffer(amount)


func gain_fame(amount: int) -> void:
	if amount <= 0:
		return
	if loadout.has_item(&"chrome"):
		amount += 1
	player.fame += amount


## Earned fame plus the bonuses that only last while you hold the card.
func total_fame() -> int:
	var total := player.fame
	if loadout.crew_count() > 1 and loadout.cards().any(func(c: CardData) -> bool:
			return c is CargoData and c.special == CargoData.Special.HOLOTABLE):
		total += 1
	if loadout.has_item(&"robe"):
		var fans := Factions.ALL.filter(func(f: String) -> bool: return player.rep(f) == 1).size()
		if fans > 1:
			total += 1
		if fans == 4:
			total += 2
	return total


func show_smuggling(encounter: Smuggling.Encounter) -> void:
	dialogs.show_smuggling(encounter)


# --- Planning ---------------------------------------------------------------

func _on_space_pressed(space: Space) -> void:
	board.move_player(space)
	_start_action()


func _on_gain_money_pressed() -> void:
	player.add_money(2)
	_start_action()


func _on_recover_pressed() -> void:
	loadout.character.heal()
	loadout.ship.heal()
	_start_action()


# --- Market -----------------------------------------------------------------

func price(card: CardData) -> int:
	if card is ShipData:
		if card.used_yard:
			return USED_YARD_FEE
		return maxi(card.buy - loadout.ship_data().buy - loadout.discount(), 0)
	return maxi(card.buy - loadout.discount(), 0)


## Why the card cannot be bought right now, for the button's tooltip.
func block_reason(card: CardData) -> String:
	if phase != Phase.ACTION:
		return "Available during the action step"
	if not board.player_space.is_planet():
		return "Land on a planet to trade"
	if acted:
		return "Already bought a card this turn"
	if can_acquire(card):
		return ""
	if (card is JobData or card is CargoData) and card.destination == board.player_space.planet_name:
		return "This is already its destination"
	if not card is BountyData and not card is JobData and player.money < price(card):
		return "Not enough money"
	if card is ShipData and card.used_yard:
		return "No affordable used ship"
	return "No free slot"


func can_acquire(card: CardData) -> bool:
	if card is BountyData:
		return loadout.find_slot(card) != null
	if card is ShipData:
		if player.money < price(card):
			return false
		# Don't open a used yard the player could not leave.
		return not card.used_yard or _used_ships.any(func(o: UsedShip) -> bool:
			return o.ship.buy > loadout.ship_data().buy and price(o.ship) <= player.money)
	var here := board.player_space.planet_name
	if (card is JobData or card is CargoData) and card.destination == here:
		return false
	if not card is JobData and player.money < price(card):
		return false
	return loadout.find_slot(card) != null


func _on_buy_pressed(market: MarketDeck) -> void:
	var card := market.deck.front()
	if card is ShipData and card.used_yard:
		_show_used_yard(true)
		return
	var contract := card is BountyData or card is JobData
	var cost := 0 if contract else price(card)
	var slot: CardSlot = null if card is ShipData else loadout.find_slot(card)
	market.deck.draw()
	player.add_money(-cost)
	loadout.discard_bartered()
	if card is ShipData:
		loadout.ship.put(card)
	else:
		# Trading in a compartment can shuffle cards around, so look again.
		var fresh := loadout.find_slot(card)
		(fresh if fresh else slot).put(card)
	loadout.refresh()

	# The newly revealed card may draw a patrol towards you.
	var next := market.deck.front()
	if next and next.patrol != "":
		board.chase(next.patrol, next.patrol_move)
	acted = true
	%LoadoutToggle.flash()
	market.redraw()
	refresh()


func _on_skip_pressed(market: MarketDeck) -> void:
	skipped = true
	market.deck.skip()
	market.redraw()
	refresh()


func _show_used_yard(shown: bool) -> void:
	%UsedShipMarket.visible = shown
	%Market.visible = not shown
	%Finish.disabled = shown
	refresh()


func _on_used_ship_pressed(ship: ShipData) -> void:
	player.add_money(-price(ship))
	loadout.discard_bartered()
	loadout.ship.put(ship)
	loadout.refresh()
	loadout.ship.suffer(USED_SHIP_DAMAGE)
	_decks[&"ship"].remove(ship)
	_decks[&"ship"].shuffle()
	for market: MarketDeck in _markets:
		market.redraw()
	acted = true
	_show_used_yard(false)


# --- Player cards -----------------------------------------------------------

func _on_slot_action(slot: CardSlot, action: StringName) -> void:
	match action:
		&"Deliver":
			if slot.card is CargoData:
				_deliver_cargo(slot)
			else:
				_complete_bounty(slot, true)
		&"Kill":
			_complete_bounty(slot, false)
		&"Drop":
			# Crew leave and captured bounties are gone; anything else returns to its deck.
			if slot.kind == CardSlot.Kind.CREW or slot.captured:
				slot.take()
				loadout.refresh()
			else:
				loadout.discard(slot)
		&"Move":
			var target := loadout.move_target(slot)
			if target:
				loadout.move(slot, target)
		&"Repair":
			loadout.ship.heal(1)
			repaired = true
	refresh()


func _on_card_discarded(card: CardData) -> void:
	if card.source in _decks:
		var deck := _decks[card.source]
		var was_empty := deck.front() == null
		deck.put_back(card)
		if was_empty:
			for market: MarketDeck in _markets:
				market.redraw()


func _deliver_cargo(slot: CardSlot) -> void:
	var cargo := slot.card as CargoData
	if cargo.special != CargoData.Special.ILLEGAL:
		player.add_money(cargo.sell)
		player.change_rep(cargo.rep, 1)
		gain_fame(cargo.fame)
		loadout.discard(slot)
		return
	var face := Dice.roll()
	if Smuggling.succeeds(face, loadout.cargo[2].visible):
		Smuggling.deliver(self, slot)
		return
	_skip_encounter = true
	show_smuggling(Smuggling.encounter(face, self, slot))


func _complete_bounty(slot: CardSlot, delivered: bool) -> void:
	var bounty := slot.card as BountyData
	player.add_money(bounty.deliver_reward if delivered else bounty.kill_reward)
	gain_fame(bounty.deliver_fame if delivered else bounty.kill_fame)
	player.change_rep(bounty.rep_lost, -1)
	if delivered:
		player.change_rep(bounty.rep_gained, 1)
	slot.take()


# --- Encounters -------------------------------------------------------------

func _patrol_here() -> Patrol:
	var found: Patrol = null
	for patrol: Patrol in board.patrols.values():
		if patrol.space == board.player_space:
			found = patrol
	return found


## A contract whose bounty target happens to be on your own crew.
func _crewed_bounty() -> CardSlot:
	for slot in loadout.contracts:
		if slot.card is BountyData and not slot.captured and loadout.has_crew(slot.card.id):
			return slot
	return null


func _job_here(planet_jobs_allowed: bool) -> CardSlot:
	for slot in loadout.contracts:
		var job := slot.card as JobData
		if job == null:
			continue
		if job.destination == "Cimp Patrol":
			if board.patrols["C"].space == board.player_space:
				return slot
		elif planet_jobs_allowed and job.destination == board.player_space.planet_name:
			return slot
	return null


func _on_job_pressed() -> void:
	var report := Jobs.attempt(_job_slot, self)
	loadout.refresh()
	refresh()
	dialogs.show_job_report(report)


func _on_attack_pressed() -> void:
	_target = _crewed_bounty()
	if _target:
		_fight_bounty()
	else:
		_fight_patrol(_patrol_here())


func _fight_bounty() -> void:
	var bounty := _target.card as BountyData
	var result: Combat.Result
	if bounty.ship_combat:
		result = Combat.ship(loadout.ship_attack(), bounty.attack, loadout)
		loadout.ship.suffer(result.taken)
	else:
		result = Combat.ground(loadout.ground_attack(), bounty.attack, loadout)
		loadout.character.suffer(result.taken)
	refresh()
	if result.won:
		dialogs.show_defeated_bounty(bounty, result)
	else:
		dialogs.show_lost_fight(result)


func _fight_patrol(patrol: Patrol) -> void:
	var text := ""
	if patrol.invulnerable():
		text = "You failed the combat against\nthe undefeatable patrol!"
		board.retreat(patrol)
		loadout.ship.suffer(10)
	else:
		var stats := patrol.stats()
		var result := Combat.ship(loadout.ship_attack(), stats.attack, loadout)
		loadout.ship.suffer(result.taken)
		var score := "(%d vs %d)" % [result.dealt, result.taken]
		if result.won:
			text = "You won the combat against the patrol!\n" + score
			if loadout.ship.defeated:
				text += "\nYou suffered too much damage.\nYou are defeated!"
			player.add_money(stats.get("money", 0))
			if stats.has("fame"):
				gain_fame(stats.fame)
				if loadout.has_item(&"torpedo"):
					gain_fame(1)
			player.change_rep(patrol.faction, -1)
			board.promote(patrol)
		else:
			text = "You failed the combat against the patrol!\n" + score
			board.retreat(patrol)
	refresh()
	dialogs.show_alert(text)


func _on_contact_pressed(space: Space, index: int) -> void:
	if space.contact_names[index] == "":
		var pool: Array = _contact_pools[space.contact_level(index) - 1]
		if pool.is_empty():
			return
		space.name_contact(index, pool.pop_front())
	_contact = space.contact_names[index]
	_target = loadout.bounty_slot(_contact)
	if _target:
		dialogs.show_bounty_choice(_target.card)
	else:
		_meet_contact()


func _meet_contact() -> void:
	_offer = Contacts.meet(_contact, self)
	refresh()
	var can_join := _offer.join_allowed and player.money >= _offer.join_cost \
		and loadout.free_crew_slot() != null
	var can_use := player.money >= _offer.service_cost
	if _offer.service in ["Nwa", "Ana"]:
		can_use = can_use and loadout.free_contract_slot() != null
	dialogs.show_offer(_offer, can_join, can_use)


func _on_join_chosen() -> void:
	player.add_money(-_offer.join_cost)
	loadout.free_crew_slot().put(_crew_cards[_contact.to_lower()])
	board.remove_contact(_contact)
	loadout.refresh()
	_end_encounter()


func _on_service_chosen(service: String) -> void:
	player.add_money(-_offer.service_cost)
	match service:
		"Anu":
			player.change_rep("A", 1)
		"All":
			player.change_rep("D", 1)
		"Nad":
			var patrol := board.patrols["C"]
			patrol.place(board.player_space)
			_fight_patrol(patrol)
			return
		"Nwa":
			_accept_job(&"clot_rebellion")
		"Ana":
			_accept_job(&"prison_break")
		"Jom":
			player.add_money(5)
			player.change_rep("B", -1)
	_end_encounter()


func _accept_job(id: StringName) -> void:
	loadout.free_contract_slot().put(_job_offers[id])
	board.remove_contact(_contact)


func _crew_remove(contact_name: String) -> void:
	for slot in loadout.crew:
		if slot.card and slot.card.id == contact_name.to_lower():
			slot.take()
			break
	board.remove_contact(contact_name)
	loadout.refresh()


func _on_bounty_killed() -> void:
	_crew_remove(_target.card.id)
	_complete_bounty(_target, false)
	_end_encounter()


func _on_bounty_captured() -> void:
	_crew_remove(_target.card.id)
	_target.capture()
	_end_encounter()
