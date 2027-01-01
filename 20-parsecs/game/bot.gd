## The rival. It plays by the same rules as you: on its turn it takes over
## Game.player, Game.loadout and the board position, so every rule works unchanged.
class_name Bot
extends Node

const NAME := "Rival"

var player := PlayerState.new()
var loadout := Loadout.new()
var space: Space
var token: Sprite2D
## What it did on its latest turn.
var log_lines: PackedStringArray = []

var _game: Game
var _encounter: Smuggling.Encounter
var _skip_encounter := false
## Turns each contract slot has held its current card.
var _ages := {}


func setup(game: Game) -> void:
	_game = game
	# Its own set of card slots, never shown.
	var hidden := Control.new()
	hidden.visible = false
	add_child(hidden)
	var mine: Node = game.get_node("%CharacterSlots").duplicate()
	var ship: Node = game.get_node("%ShipSlots").duplicate()
	hidden.add_child(mine)
	hidden.add_child(ship)
	loadout.character = mine.get_node("Character")
	loadout.ship = ship.get_node("Ship")
	loadout.gear.assign([mine.get_node("GearSlot"), mine.get_node("GearSlot2")])
	loadout.contracts.assign([mine.get_node("BountyJobSlot"), mine.get_node("BountyJobSlot2")])
	loadout.cargo.assign([ship.get_node("CargoSlot"), ship.get_node("CargoSlot2"), ship.get_node("CargoSlot3")])
	loadout.cargo_mod = ship.get_node("CargoModSlot")
	loadout.mod = ship.get_node("ModSlot")
	loadout.crew.assign([ship.get_node("CrewSlot"), ship.get_node("CrewSlot2"), ship.get_node("CrewSlot3")])


## Called once the market exists.
func start(character: CharacterData, ship: CardData, home: Space, money: int) -> void:
	loadout.owner = player
	player.ability = character.ability
	loadout.card_discarded.connect(_game._on_card_discarded)
	loadout.character.put(character)
	loadout.ship.put(ship)
	loadout.refresh()
	player.add_money(money)
	space = home
	var original: Sprite2D = _game.get_node("%Player")
	token = original.duplicate()
	token.unique_name_in_owner = false
	token.modulate = Color(1.0, 0.5, 0.5)
	token.offset = Vector2(9, 9)
	token.scale = Vector2.ONE * 0.8
	original.add_sibling.call_deferred(token)
	token.position = home.position


## The slot dialog that smuggling would show goes to the bot instead.
func receive(encounter: Smuggling.Encounter) -> void:
	_encounter = encounter


func fame() -> int:
	var mine := _game.loadout
	var me := _game.player
	_game.loadout = loadout
	_game.player = player
	var total := _game.total_fame()
	_game.loadout = mine
	_game.player = me
	return total


func summary() -> String:
	var you := loadout.character
	var ship := loadout.ship
	var cards := loadout.cards().map(func(c: CardData) -> String:
		return c.title if c.title != "" else "cargo to " + str(c.get("destination")))
	return "Money %dK\nHealth %d/%d, ship %d/%d\n%s" % [player.money,
		you.max_health - you.damage, you.max_health, ship.max_health - ship.damage, ship.max_health,
		", ".join(cards) if cards else "No cards yet"]


func take_turn() -> void:
	var board := _game.board
	var human := _game.player
	var human_loadout := _game.loadout
	var human_space := board.player_space
	var human_token := board.player_token()
	# The bot's rolls must not play on your screen.
	var pending := Dice.history.duplicate()
	_game.player = player
	_game.loadout = loadout
	_game.bot = self
	_game.bot_active = true
	_game._human_loadout = human_loadout
	_game._human_space = human_space
	board.set_seat(token, space)
	log_lines.clear()
	player.new_turn()

	_drop_stale()
	if _plan():
		_act()
	if _skip_encounter:
		_skip_encounter = false
	else:
		_meet()
	if Heroes.check_goal(_game):
		_log("Reached its personal goal: +1 fame")

	space = board.player_space
	_game.player = human
	_game.loadout = human_loadout
	_game.bot_active = false
	board.set_seat(human_token, human_space)
	Dice.history.assign(pending)


func _log(text: String) -> void:
	log_lines.append(text)


## A card for the log: what it is called, then its type.
func _named(card: CardData) -> String:
	var type := "card"
	if card is ShipData:
		type = "ship"
	elif card is BountyData:
		type = "bounty"
	elif card is JobData:
		type = "job"
	elif card is CrewData:
		type = "crew"
	elif card is ItemData:
		type = "gear" if card.is_gear else "mod"
	elif card is CargoData:
		type = "illegal cargo" if card.special == CargoData.Special.ILLEGAL else "cargo"
	var title := card.title
	if title == "":
		title = "a new vessel" if card is ShipData else "goods for %s" % card.get("destination")
	return "%s (%s)" % [title, type]


func _place(at: Space) -> String:
	return at.planet_name if at.is_planet() else "deep space"


## Gives up on a contract that has led nowhere, to free the slot.
func _drop_stale() -> void:
	for slot in loadout.contracts:
		var held: Array = _ages.get(slot, [null, 0])
		held = [slot.card, held[1] + 1 if held[0] == slot.card else 0]
		_ages[slot] = held
		if slot.card and not slot.captured and held[1] > 12:
			_log("Dropped %s" % _named(slot.card))
			loadout.discard(slot)


# --- Planning ---------------------------------------------------------------

## Returns false if the turn has no action step.
func _plan() -> bool:
	var board := _game.board
	var character := loadout.character
	var ship := loadout.ship
	if character.defeated or ship.defeated:
		player.add_money(-Game.DEFEAT_PENALTY)
		character.heal()
		ship.heal()
		_log("Was defeated: recovered")
		return true
	if character.damage * 2 >= character.max_health or ship.damage * 2 >= ship.max_health:
		character.heal()
		ship.heal()
		_log("Recovered")
		return true
	var blockers := board.patrols.values() \
		.filter(func(p: Patrol) -> bool: return player.rep(p.faction) != 1) \
		.map(func(p: Patrol) -> Space: return p.space)
	var options := board.reachable(loadout.speed(), blockers)
	var goals := _goals()
	var best: Space = board.player_space
	var best_score := -INF
	for option in options:
		var score := randf() * 4.0
		if player.ability == &"rhea" and option.faction == "C" and option.is_planet() \
				and not option.planet_name in player.tokens:
			score += 30.0
		if option.is_planet():
			score += 12.0 if option != board.player_space else 4.0
			for i in 2:
				if option.has_contact(i) and option.contact_names[i] == "":
					score += 3.0
		for goal: Space in goals:
			score += goals[goal] / (1.0 + board.distance(option, goal))
		for patrol: Patrol in board.patrols.values():
			if patrol.space == option and _worth_hunting(patrol):
				score += 20.0
			if patrol.space == option and player.rep(patrol.faction) == -1:
				score -= 40.0
		if score > best_score:
			best = option
			best_score = score
	if player.money < 3 and goals.is_empty():
		player.add_money(2)
		_log("Gained 2K")
		return true
	board.move_player(best)
	_log("Flew to %s" % _place(best))
	return true


func _worth_hunting(patrol: Patrol) -> bool:
	return not patrol.invulnerable() and patrol.stats().has("fame") \
		and loadout.ship_attack() >= patrol.stats().attack - 1 \
		and loadout.ship.max_health - loadout.ship.damage > 3


## Spaces worth heading for, with how much each matters.
func _goals() -> Dictionary:
	var goals := {}
	for slot in loadout.all_slots():
		var card := slot.card
		var destination := ""
		var weight := 0.0
		if card is CargoData:
			destination = card.destination
			weight = 60.0
		elif card is JobData:
			destination = card.destination
			weight = 55.0
		elif card is BountyData:
			if slot.captured:
				destination = card.destination
				weight = 70.0
			else:
				for target in _game.board.spaces():
					if target.knows(card.id):
						goals[target] = 45.0
		if destination != "":
			var at := _game.board.find_destination(destination)
			if at:
				goals[at] = weight
	return goals


# --- Action -----------------------------------------------------------------

func _act() -> void:
	if not _game.board.player_space.is_planet():
		return
	for slot in loadout.all_slots():
		if not slot.visible or slot.card == null:
			continue
		var here := _game.board.player_space.planet_name
		if slot.card is CargoData and slot.card.destination == here:
			_deliver(slot)
			if _skip_encounter:
				return
		elif slot.card is BountyData and slot.captured:
			var delivering: bool = slot.card.destination == here
			if delivering or slot.card.kill_reward >= slot.card.deliver_reward:
				_log("%s %s" % ["Delivered" if delivering else "Claimed", _named(slot.card)])
				_game._complete_bounty(slot, delivering)
	if player.ability != &"dax" and Heroes.can_act(_game):
		_log(Heroes.act(_game))
	var ship := loadout.ship
	if loadout.has_item(&"shield_upgrade") and ship.damage > 0:
		ship.heal(1)
	_buy()


func _deliver(slot: CardSlot) -> void:
	var cargo := slot.card as CargoData
	if cargo.special != CargoData.Special.ILLEGAL:
		player.add_money(cargo.sell)
		player.change_rep(cargo.rep, 1)
		_game.gain_fame(cargo.fame)
		_log("Delivered %s" % _named(cargo))
		loadout.discard(slot)
		return
	var face := Dice.roll()
	if Smuggling.succeeds(face, loadout.cargo[2].visible):
		Smuggling.deliver(_game, slot)
		_log("Smuggled %s" % _named(cargo))
		return
	_skip_encounter = true
	_log("Failed to smuggle %s" % _named(slot.card))
	var encounter := Smuggling.encounter(face, _game, slot)
	while encounter and not encounter.choices.is_empty():
		_encounter = null
		if (encounter.choices[0].action as Callable).call():
			break
		encounter = _encounter


func _buy() -> void:
	var best: MarketDeck = null
	var best_value := 0.0
	for market: MarketDeck in _game.get_node("%Market").get_children():
		var card := market.deck.front()
		if card and _game.can_acquire(card):
			var value := _value(card)
			if value > best_value:
				best = market
				best_value = value
	if best == null:
		return
	var card := best.deck.front()
	if card is ShipData and card.used_yard:
		_buy_used()
		return
	var cost := 0 if card is BountyData or card is JobData else _game.price(card)
	var slot: CardSlot = null if card is ShipData else loadout.find_slot(card)
	best.deck.draw()
	player.add_money(-cost)
	if card is ShipData:
		loadout.ship.put(card)
	else:
		slot.put(card)
	loadout.refresh()
	var next := best.deck.front()
	if next and next.patrol != "":
		_game.board.chase(next.patrol, next.patrol_move)
	best.redraw()
	_log("Took %s%s" % [_named(card), " for %dK" % cost if cost > 0 else ""])


## How much the bot wants a card it can afford.
func _value(card: CardData) -> float:
	var money_left := player.money - (0 if card is BountyData or card is JobData else _game.price(card))
	if card is ShipData:
		if card.used_yard:
			return 6.0 if _best_used() else 0.0
		return 9.0 if card.buy > loadout.ship_data().buy else 0.0
	if card is BountyData:
		return 7.0
	if card is JobData:
		var owned: int = card.skills.size()
		for skill: String in card.skills:
			if not loadout.has_skill(skill):
				owned -= 1
		return 5.0 + 5.0 * owned / maxi(card.skills.size(), 1)
	if card is CargoData:
		if card.destination == "":
			return 4.0
		return 5.0 + card.fame * 3.0 + maxi(card.sell - card.buy, 0)
	if card is CrewData:
		return 6.0
	return 5.0 if money_left >= 1 else 3.0


func _best_used() -> ShipData:
	var best: ShipData = null
	for offer: UsedShip in _game.get_node("%UsedShipMarket").get_children():
		var ship := offer.ship
		if ship.buy > loadout.ship_data().buy and _game.price(ship) <= player.money \
				and ship.armor > Game.USED_SHIP_DAMAGE and (best == null or ship.buy > best.buy):
			best = ship
	return best


func _buy_used() -> void:
	var ship := _best_used()
	player.add_money(-_game.price(ship))
	loadout.ship.put(ship)
	loadout.refresh()
	loadout.ship.suffer(Game.USED_SHIP_DAMAGE)
	var deck: Deck = _game._decks[&"ship"]
	deck.remove(ship)
	deck.shuffle()
	for market: MarketDeck in _game.get_node("%Market").get_children():
		market.redraw()
	_log("Bought used %s" % _named(ship))


# --- Encounter --------------------------------------------------------------

func _meet() -> void:
	var board := _game.board
	var here := board.player_space
	var patrol := _game._patrol_here()
	var hostile := board.patrols.values().any(func(p: Patrol) -> bool:
		return p.space == here and player.rep(p.faction) == -1)
	var target := _game._crewed_bounty()
	var job := _game._job_here(not hostile)
	if job:
		var label := _named(job.card)
		var report := Jobs.attempt(job, _game)
		loadout.refresh()
		_log("%s %s" % ["Completed" if report.completed else "Failed", label])
	elif target:
		_fight_bounty(target)
	elif hostile:
		_game.resolve_patrol_fight(patrol)
		_log("Fought the %s patrol" % Factions.NAMES[patrol.faction])
	elif patrol and (patrol.stats().has("money") or _worth_hunting(patrol)) \
			and loadout.ship_attack() >= patrol.stats().get("attack", 99):
		_game.resolve_patrol_fight(patrol)
		_log("Attacked the %s patrol" % Factions.NAMES[patrol.faction])
	elif here.is_planet():
		_meet_contact()


func _meet_contact() -> void:
	var here := _game.board.player_space
	var choice := -1
	var best := -1
	for i in 2:
		if not here.has_contact(i):
			continue
		var known := here.contact_names[i]
		var score := 1
		if known == "":
			score = 2
		elif loadout.bounty_slot(known):
			score = 3
		if score > best:
			best = score
			choice = i
	if choice < 0:
		return
	var contact := _game.contact_at(here, choice)
	if contact == "":
		return
	var bounty := loadout.bounty_slot(contact)
	if bounty:
		_fight_bounty(bounty)
		return
	var offer := Contacts.meet(contact, _game)
	_log("Met %s" % contact)
	if offer.join_cost >= 0 and offer.join_allowed and player.money >= offer.join_cost:
		_hire(contact, offer.join_cost)
	elif offer.service != "" and player.money >= offer.service_cost:
		_use(contact, offer)


func _hire(contact: String, cost: int) -> void:
	var card: CrewData = _game._crew_cards[contact.to_lower()]
	var slot := loadout.free_crew_slot()
	if slot == null:
		# Only swap someone out for a skill it does not have yet.
		if card.skills.is_empty() or Array(card.skills).all(loadout.has_skill):
			return
		for member in loadout.crew:
			if member.visible and member.card and Array(member.card.skills).all(
					func(s: String) -> bool: return loadout.skill_ranks(s) > 1):
				slot = member
		if slot == null:
			return
	player.add_money(-cost)
	slot.take()
	slot.put(card)
	_game.board.remove_contact(contact)
	loadout.refresh()
	_log("Hired %s" % _named(card))


func _use(contact: String, offer: Contacts.Offer) -> void:
	match offer.service:
		"Anu", "All":
			var faction := "A" if offer.service == "Anu" else "D"
			if player.rep(faction) < 1:
				player.add_money(-offer.service_cost)
				player.change_rep(faction, 1)
				_log("Bought %s reputation" % Factions.NAMES[faction])
		"Nad":
			var patrol := _game.board.patrols["C"]
			_game.board.bring(patrol)
			_game.resolve_patrol_fight(patrol)
			_log("Was ambushed by the Cimp patrol")
		"Nwa", "Ana":
			var slot := loadout.free_contract_slot()
			if slot:
				var job: CardData = _game._job_offers["clot_rebellion" if offer.service == "Nwa" else "prison_break"]
				slot.put(job)
				_game.board.remove_contact(contact)
				_log("Accepted %s" % _named(job))
		"Jom":
			if player.money < 4:
				player.add_money(5)
				player.change_rep("B", -1)
				_log("Traded Basyn reputation for 5K")


func _fight_bounty(slot: CardSlot) -> void:
	var bounty := slot.card as BountyData
	var result: Combat.Result
	if bounty.ship_combat:
		result = Combat.ship(loadout.ship_attack(), bounty.attack, loadout)
		loadout.ship.suffer(result.taken)
	else:
		result = Combat.ground(loadout.ground_attack(), bounty.attack, loadout)
		loadout.character.suffer(result.taken)
	if not result.won:
		_log("Lost a fight with %s" % _named(bounty))
		return
	_game._crew_remove(bounty.id)
	if bounty.deliver_reward > bounty.kill_reward:
		slot.capture()
		_log("Captured %s" % _named(bounty))
	else:
		_game._complete_bounty(slot, false)
		_log("Eliminated %s" % _named(bounty))
