## Character abilities and personal goals. Everything acts on the current seat:
## Game.player, Game.loadout and the board position.
class_name Heroes

const DROIDS: Array[StringName] = [&"dio", &"os2", &"el1"]
const ACTIVE: Array[StringName] = [&"rhea", &"korr", &"ax7", &"dax"]
const VEXA_RANGE := 3


static func action_name(player: PlayerState) -> String:
	return {&"rhea": "Token", &"korr": "Recover 2", &"ax7": "Take droid", &"dax": "Peek"}.get(player.ability, "")


static func droids(loadout: Loadout) -> int:
	return DROIDS.filter(loadout.has_crew).size()


static func can_act(game: Game) -> bool:
	var me := game.player
	if me.action_used:
		return false
	var here := game.board.player_space
	match me.ability:
		&"rhea":
			return here.is_planet() and here.faction == "C" and not here.planet_name in me.tokens
		&"korr":
			return game.loadout.character.damage > 0 or game.loadout.ship.damage > 0
		&"ax7":
			return _droid_to_take(game) != null and game.loadout.free_crew_slot() != null
		&"dax":
			return here.is_planet() and range(2).any(func(i: int) -> bool:
				return here.has_contact(i) and here.contact_names[i] == "")
	return false


## Performs the character's action and describes what happened.
static func act(game: Game) -> String:
	var me := game.player
	var here := game.board.player_space
	me.action_used = true
	match me.ability:
		&"rhea":
			if not game.skill_test("stealth"):
				return "Stealth test failed: no token placed."
			me.tokens.append(here.planet_name)
			return "Token placed on %s." % here.planet_name
		&"korr":
			game.loadout.character.heal(2)
			game.loadout.ship.heal(2)
			return "Recovered 2 damage."
		&"ax7":
			var from := _droid_to_take(game)
			var card := from.take()
			game.loadout.free_crew_slot().put(card)
			game.loadout.refresh()
			game.other_loadout().refresh()
			return "%s now serves you." % card.title
		&"dax":
			for i in 2:
				if here.has_contact(i) and here.contact_names[i] == "":
					return "You secretly saw: %s" % game.peek(here, i)
	return ""


static func _droid_to_take(game: Game) -> CardSlot:
	if game.other_space() != game.board.player_space:
		return null
	for slot in game.other_loadout().crew:
		if slot.visible and slot.card and slot.card.id in DROIDS:
			return slot
	return null


static func goal_met(me: PlayerState, loadout: Loadout) -> bool:
	match me.ability:
		&"rhea": return me.tokens.size() >= 2
		&"nyra": return me.jobs_completed >= 2
		&"jace": return loadout.ship_data().buy >= 15
		&"silas": return me.illegal_delivered >= 2
		&"vexa": return me.combats_won >= 3
		&"ax7": return droids(loadout) >= 2
		&"dax": return me.bounties_rewarded >= 2
		&"korr":
			var items := loadout.cards().filter(func(c: CardData) -> bool: return c is ItemData)
			var mods := items.filter(func(c: ItemData) -> bool: return not c.is_gear)
			var gear := items.filter(func(c: ItemData) -> bool: return c.is_gear)
			var worth := items.reduce(func(sum: int, c: CardData) -> int: return sum + c.buy, 0) as int
			return mods.size() >= 1 and gear.size() >= 2 and worth >= 15
	return false


## Awards the personal goal the first time it is met.
static func check_goal(game: Game) -> bool:
	if game.player.goal_done or not goal_met(game.player, game.loadout):
		return false
	game.player.goal_done = true
	game.gain_fame(1)
	return true
