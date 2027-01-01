## Root of the game: runs the turn loop (planning -> action -> encounter)
## and connects the board, the market, the player's cards and the popups.
class_name Game
extends Node2D

enum Phase { PLANNING, ACTION, ENCOUNTER }

## The player who starts gets less money than the other.
const FIRST_MONEY := 4
const SECOND_MONEY := 6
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
var bot: Bot
var bot_active := false
var _rival_panel := RivalPanel.new()
var _undo := Button.new()
var _snapshot: TurnSnapshot
## Something was done this turn that could be taken back.
var _dirty := false
## Hidden information has been revealed: the turn can no longer be undone.
var _locked := false
var _setup := Setup.new()
var _action := Button.new()
## [space, index] -> contact seen secretly.
var _peeked := {}
var _hero_cards: Array = []
var _rival_hero: CharacterData
var _rival_start: CardData
var _my_start: CardData
var _human_first := true
## The human seat while the bot is the current one.
var _human_loadout: Loadout
var _human_space: Space
var juice := Juice.new()
var dice_overlay := DiceOverlay.new()
var _markers := Markers.new()
var _last_money := -1
var _last_fame := 0

@onready var board: Board = %Board
@onready var dialogs: Dialogs = %Dialogs
@onready var _markets: Array[Node] = %Market.get_children()
@onready var _used_ships: Array[Node] = %UsedShipMarket.get_children()


func _ready() -> void:
	_setup_cards()
	_connect_signals()
	var shortcuts := Shortcuts.new()
	add_child(shortcuts)
	shortcuts.setup(self)
	add_child(_markers)
	_setup_hud()
	add_child(juice)
	juice.setup(self)
	Dice.history.clear()
	add_child(dice_overlay)
	_open_setup()


func _setup_cards() -> void:
	loadout.character = %Character
	loadout.ship = %Ship
	loadout.gear.assign([%GearSlot, %GearSlot2])
	loadout.contracts.assign([%BountyJobSlot, %BountyJobSlot2])
	loadout.cargo.assign([%CargoSlot, %CargoSlot2, %CargoSlot3])
	loadout.cargo_mod = %CargoModSlot
	loadout.mod = %ModSlot
	loadout.crew.assign([%CrewSlot, %CrewSlot2, %CrewSlot3])
	_setup_bot()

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

	loadout.owner = player
	loadout.character.put(_load_cards("characters")[0])
	loadout.ship.put(_load_cards("starter_ships")[0])
	loadout.refresh()

	var yard := _load_cards("ships").filter(func(c: ShipData) -> bool: return not c.used_yard)
	yard.sort_custom(func(a: ShipData, b: ShipData) -> bool: return a.buy < b.buy)
	for i in _used_ships.size():
		_used_ships[i].put(yard[i])


func _setup_hud() -> void:
	_action.theme_type_variation = &"ActionButton"
	_action.tooltip_text = "Your character's action"
	_action.visible = false
	_action.pressed.connect(_on_action_pressed)
	%Attack.add_sibling(_action)
	_undo.name = "UndoTurn"
	_undo.text = "Undo turn"
	_undo.tooltip_text = "Start this turn over (Z). Not possible after a roll, a new card or a contact."
	_undo.disabled = true
	_undo.pressed.connect(_on_undo_pressed)
	# Top right corner of the turn panel.
	_undo.position = Vector2(234, 3)
	_undo.size = Vector2(62, 18)
	var turn_panel: Node = %TurnIndicator
	while turn_panel.get_parent() != %Dialogs:
		turn_panel = turn_panel.get_parent()
	turn_panel.add_child(_undo)
	_undo.owner = self
	_undo.unique_name_in_owner = true
	%Dialogs.add_child(_rival_panel)
	%Dialogs.move_child(_rival_panel, %LoadoutToggle.get_index() + 1)
	# Patrol stats now live under the patrols themselves.
	var patrol_panel: Control = %Patrols.get_parent()
	var reputation_panel: Control = %Reputations.get_parent()
	patrol_panel.hide()
	reputation_panel.hide()


## Contact ids wanted by revealed bounties; true when you hold the card.
func _bounty_targets() -> Dictionary:
	var targets := {}
	for market: MarketDeck in _markets:
		if market.deck.front() is BountyData:
			targets[String(market.deck.front().id)] = false
	for slot in loadout.contracts:
		if slot.card is BountyData and not slot.captured:
			targets[String(slot.card.id)] = true
	return targets


## Points at whatever can be done right now.
func _guide() -> void:
	var ready := loadout.all_slots().filter(func(s: CardSlot) -> bool: return s.visible and s.can_deliver())
	var drawer: LoadoutDrawer = %LoadoutToggle
	drawer.set_ready(not ready.is_empty() and not drawer.is_open)
	for button: Button in [drawer, %Job]:
		var wanted: bool = not button.disabled and (button == %Job or (not ready.is_empty() and not drawer.is_open))
		if wanted:
			button.add_to_group(Juice.ATTENTION)
		else:
			juice.calm(button)


func _process(_delta: float) -> void:
	_undo.disabled = not _can_undo()
	# Patrols move on their own tweens, so their badges and flags follow here.
	var seen := {}
	for patrol: Patrol in board.patrols.values():
		var stacked: int = seen.get(patrol.space, 0)
		seen[patrol.space] = stacked + 1
		patrol.update_badge(patrol.space.is_planet(), stacked)
	_markers.refresh(self)
	board.mark_targets(_bounty_targets())
	_guide()


func _setup_bot() -> void:
	bot = Bot.new()
	add_child(bot)
	bot.setup(self)


func _load_cards(list: String) -> Array[CardData]:
	return (load("res://data/%s.tres" % list) as CardList).cards


# --- New game ---------------------------------------------------------------

func _open_setup() -> void:
	var heroes := _load_cards("characters").duplicate()
	heroes.shuffle()
	var starting := _load_cards("starting_cards").duplicate()
	starting.shuffle()
	_hero_cards = starting
	_rival_hero = heroes[2 + randi() % 2]
	_human_first = randi() % 2 == 0
	var intro := "You go %s and start with %dK." % [
		"first" if _human_first else "second", FIRST_MONEY if _human_first else SECOND_MONEY]
	%Dialogs.add_child(_setup)
	%Dialogs.move_child(_setup, %Intro.get_index())
	_setup.finished.connect(_begin)
	_setup.open(heroes.slice(0, 2), _load_cards("starter_ships"), intro)
	# Wait until the welcome panel has been dismissed.
	_setup.hide()
	%Intro.visibility_changed.connect(func() -> void:
		if not %Intro.visible:
			_setup.show(), CONNECT_ONE_SHOT)
	%Gain2K.disabled = true


## Draws a starting card of the character's databank number.
func _draw_start(hero: CharacterData) -> CardData:
	var script: Script = {90: BountyData, 91: CargoData, 92: JobData}[hero.databank]
	for card: CardData in _hero_cards:
		if card.get_script() == script:
			_hero_cards.erase(card)
			return card
	return null


func _home(card: CardData) -> Space:
	return board.find_destination(card.start_planet)


func _equip(seat: Loadout, card: CardData) -> void:
	seat.find_slot(card).put(card)
	seat.refresh()
	# Nobody else should get a second bounty on the same target.
	if card is BountyData:
		var bounties := _decks[&"bounty"]
		for other in bounties.cards():
			if other.id == card.id:
				bounties.remove(other)
		for market: MarketDeck in _markets:
			market.redraw()


func _apply_reputation(who: PlayerState, hero: CharacterData, extra: String) -> void:
	for faction: String in hero.reputation:
		who.change_rep(faction, hero.reputation[faction])
	who.change_rep(extra, 1)


func _begin(hero: CharacterData, ship: ShipData, faction: String) -> void:
	player.ability = hero.ability
	loadout.character.put(hero)
	loadout.ship.put(ship)
	loadout.refresh()
	_my_start = _draw_start(hero)
	_rival_start = _draw_start(_rival_hero)
	_apply_reputation(player, hero, faction)
	player.add_money(FIRST_MONEY if _human_first else SECOND_MONEY)
	var ships := _load_cards("starter_ships")
	bot.start(_rival_hero, ships[randi() % ships.size()], _home(_rival_start),
		SECOND_MONEY if _human_first else FIRST_MONEY)
	_apply_reputation(bot.player, _rival_hero,
		Factions.ALL.pick_random() if _rival_hero.choose_reputation else "")
	_equip(loadout, _my_start)
	_equip(bot.loadout, _rival_start)
	board.move_player(_home(_my_start))
	_rival_panel.hero = _rival_hero.title
	if not _human_first:
		_run_bot_turn()
	_start_planning()


# --- Character abilities ----------------------------------------------------

func other_loadout() -> Loadout:
	return _human_loadout if bot_active else bot.loadout


func other_space() -> Space:
	return _human_space if bot_active else bot.space


## Looks at a contact without revealing it to anyone else.
func peek(space: Space, index: int) -> String:
	if not _peeked.has([space, index]):
		var pool: Array = _contact_pools[space.contact_level(index) - 1]
		if pool.is_empty():
			return "nobody"
		_peeked[[space, index]] = pool.pop_front()
	return _peeked[[space, index]]


func _on_action_pressed() -> void:
	_dirty = true
	# Peeking reveals a secret, and taking a droid changes the rival.
	if player.ability in [&"dax", &"ax7"]:
		_locked = true
	var text := Heroes.act(self)
	loadout.refresh()
	refresh()
	dialogs.show_note(text)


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
	dialogs.replacement_chosen.connect(_join_crew)
	dialogs.replacement_cancelled.connect(_show_offer)
	dialogs.service_chosen.connect(_on_service_chosen)
	dialogs.offer_dismissed.connect(_end_encounter)
	dialogs.smuggling_resolved.connect(_start_encounter)


# --- Turn loop -------------------------------------------------------------

func _on_undo_pressed() -> void:
	if not _can_undo():
		return
	_show_used_yard(false)
	%Finish.disabled = true
	%Explore.disabled = true
	%Attack.disabled = true
	%Job.disabled = true
	board.set_contacts_enabled(false)
	_skip_encounter = false
	_dirty = false
	_snapshot.restore(self)
	for market: MarketDeck in _markets:
		market.redraw()
	_show_planning()


func _can_undo() -> bool:
	return _snapshot != null and _dirty and not _locked and Dice.rolls == _snapshot.rolls


func _start_planning() -> void:
	player.new_turn()
	if loadout.character.defeated or loadout.ship.defeated:
		player.add_money(-DEFEAT_PENALTY)
	_dirty = false
	_locked = false
	_show_planning()
	_snapshot = TurnSnapshot.take(self)


func _show_planning() -> void:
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
	# Arrived with something to hand over: show it.
	if loadout.all_slots().any(func(s: CardSlot) -> bool: return s.visible and s.can_deliver()):
		%LoadoutToggle.set_open(true)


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
	var contacts := not hostile and (here.is_planet() or player.ability == &"vexa")

	%Explore.disabled = hostile
	%Attack.disabled = patrol == null and crew_target == null
	%Job.disabled = _job_slot == null
	board.set_contacts_enabled(contacts, Heroes.VEXA_RANGE if player.ability == &"vexa" else 0)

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
	if not _won:
		_run_bot_turn()
	turn += 1
	_start_planning()


func _run_bot_turn() -> void:
	bot.take_turn()
	for market: MarketDeck in _markets:
		market.redraw()
	if bot.fame() >= FAME_TO_WIN:
		_won = true
		dialogs.show_defeat(turn)


func _announce(step: String, message: String) -> void:
	if juice.is_inside_tree() and not dialogs.get_node("%Intro").visible:
		var colors := {"Planning": Palette.SIGNAL, "Action": Palette.CREDIT, "Encounter": Palette.DANGER}
		if step == "Planning":
			juice.announce("TURN %d" % turn, "Planning step", colors[step])
		else:
			juice.announce("%s STEP" % step.to_upper(), "", colors[step])
	%TurnIndicator.text = "Turn %d, %s Step\n%s" % [turn, step, message]


## Re-evaluates every button and label. Call after anything changes.
func refresh() -> void:
	if Heroes.check_goal(self):
		juice.announce("PERSONAL GOAL", "+1 fame", Palette.CREDIT)
	_action.visible = player.ability in Heroes.ACTIVE
	_action.text = Heroes.action_name(player)
	_action.disabled = phase != Phase.ACTION or not Heroes.can_act(self)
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
	_tint_job_skills()


func _tint_job_skills() -> void:
	for holder: Node in _markets + loadout.contracts:
		for view in holder.find_children("*", "VBoxContainer", true, false):
			if view.visible and view.has_method(&"tint_skills") and view.card:
				view.tint_skills(loadout)


func _update_hud() -> void:
	%LoadoutToggle.update_summary(loadout)
	%Money.text = "Money: %dK" % player.money
	var fame := total_fame()
	%Fame.text = "Fame: %d/%d" % [fame, FAME_TO_WIN]
	%LoadoutToggle.update_reputation(player)
	%LoadoutToggle.update_skills(loadout)
	_rival_panel.refresh(bot)
	if _last_money >= 0:
		if player.money != _last_money:
			juice.float_text(%Money.global_position + Vector2(20, 14), "%+dK" % (player.money - _last_money),
				Palette.CREDIT if player.money > _last_money else Palette.DANGER)
		if fame != _last_fame:
			juice.float_text(%Fame.global_position + Vector2(20, 14), "%+d Fame" % (fame - _last_fame), Palette.SIGNAL)
	_last_money = player.money
	_last_fame = fame
	if fame >= FAME_TO_WIN and not _won:
		_won = true
		dialogs.show_victory(turn)


# --- Rules shared with jobs, contacts and smuggling -------------------------

func skill_test(skill: String) -> bool:
	return Dice.skill_test(loadout.skill_ranks(skill), skill, player)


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
	if bot_active:
		bot.receive(encounter)
		return
	dialogs.show_smuggling(encounter)


# --- Planning ---------------------------------------------------------------

func _on_space_pressed(space: Space) -> void:
	_dirty = true
	board.move_player(space)
	_start_action()


func _on_gain_money_pressed() -> void:
	_dirty = true
	player.add_money(2)
	_start_action()


func _on_recover_pressed() -> void:
	_dirty = true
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
	var from: Vector2 = market.global_position
	var into: Control = slot if slot and slot.is_visible_in_tree() else %LoadoutToggle
	juice.fly(from, into.global_position + into.size / 2)
	_locked = true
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
	_locked = true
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
	_locked = true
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
	_dirty = true
	match action:
		&"Deliver":
			%LoadoutToggle.set_open(false)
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
	# Dropping a contract can remove the job or target the buttons were offering.
	if phase == Phase.ENCOUNTER:
		var hostile := board.patrols.values().any(func(p: Patrol) -> bool:
			return p.space == board.player_space and player.rep(p.faction) == -1)
		_job_slot = _job_here(not hostile)
		%Job.disabled = _job_slot == null
		%Attack.disabled = _patrol_here() == null and _crewed_bounty() == null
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
	var safe := Smuggling.succeeds(face, loadout.cargo[2].visible)
	Dice.record("Smuggling run", [["You", [face]]],
		PackedStringArray(["Needs a Hit%s" % (" or Blank (compartment)" if loadout.cargo[2].visible else "")]),
		"Delivered" if safe else "Caught", safe)
	if safe:
		Smuggling.deliver(self, slot)
		return
	_skip_encounter = true
	show_smuggling(Smuggling.encounter(face, self, slot))


func _complete_bounty(slot: CardSlot, delivered: bool) -> void:
	var bounty := slot.card as BountyData
	player.bounties_rewarded += 1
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
			return patrol
		if player.ability == &"vexa" and board.distance(board.player_space, patrol.space) <= Heroes.VEXA_RANGE:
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
	var text := resolve_patrol_fight(patrol)
	refresh()
	dialogs.show_alert(text)


func resolve_patrol_fight(patrol: Patrol) -> String:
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
	return text


func _on_contact_pressed(space: Space, index: int) -> void:
	_locked = true
	var found := contact_at(space, index)
	if found == "":
		return
	_contact = found
	_target = loadout.bounty_slot(_contact)
	if _target:
		dialogs.show_bounty_choice(_target.card)
	else:
		_meet_contact()


## The contact on this spot, revealing it on first visit.
func contact_at(space: Space, index: int) -> String:
	if space.contact_names[index] == "":
		var pool: Array = _contact_pools[space.contact_level(index) - 1]
		if pool.is_empty() and not _peeked.has([space, index]):
			return ""
		var seen: String = _peeked.get([space, index], "")
		space.name_contact(index, seen if seen else pool.pop_front())
	return space.contact_names[index]


func _meet_contact() -> void:
	_offer = Contacts.meet(_contact, self)
	refresh()
	var crew := _occupied_crew()
	if _offer.join_cost >= 0 and loadout.free_crew_slot() == null and not crew.is_empty():
		_offer.text += "\nCrew full: joining replaces %s." % (
			crew[0].card.title if crew.size() == 1 else "one of your crew")
	_show_offer()


func _show_offer() -> void:
	var can_join := _offer.join_allowed and player.money >= _offer.join_cost \
		and (loadout.free_crew_slot() != null or not _occupied_crew().is_empty())
	var can_use := player.money >= _offer.service_cost
	if _offer.service in ["Nwa", "Ana"]:
		can_use = can_use and loadout.free_contract_slot() != null
	dialogs.show_offer(_offer, can_join, can_use)


func _occupied_crew() -> Array[CardSlot]:
	var slots: Array[CardSlot] = []
	slots.assign(loadout.crew.filter(func(s: CardSlot) -> bool: return s.visible and s.card != null))
	return slots


func _on_join_chosen() -> void:
	var free := loadout.free_crew_slot()
	if free:
		_join_crew(free)
		return
	var crew := _occupied_crew()
	if crew.size() == 1:
		_join_crew(crew[0])
	else:
		dialogs.show_replacement(_contact, crew)


## Puts the contact in the slot; anyone already there leaves the game.
func _join_crew(slot: CardSlot) -> void:
	player.add_money(-_offer.join_cost)
	slot.take()
	slot.put(_crew_cards[_contact.to_lower()])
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
			board.bring(patrol)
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
