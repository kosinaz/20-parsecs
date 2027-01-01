## Everything your turn can change before something hidden or random is revealed.
class_name TurnSnapshot
extends RefCounted

const FIELDS := ["money", "fame", "reputation", "goal_done", "tokens", "jobs_completed",
	"illegal_delivered", "combats_won", "bounties_rewarded", "action_used", "focus_used", "skill_used"]

var rolls := 0
var _player := {}
var _slots := {}
var _vitals := {}
var _decks := {}
var _space: Space


static func take(game: Game) -> TurnSnapshot:
	var shot := TurnSnapshot.new()
	shot.rolls = Dice.rolls
	for field: String in FIELDS:
		var value: Variant = game.player.get(field)
		shot._player[field] = value.duplicate() if value is Array or value is Dictionary else value
	for slot in game.loadout.all_slots():
		shot._slots[slot] = [slot.card, slot.captured]
	for vital: VitalSlot in [game.loadout.character, game.loadout.ship]:
		shot._vitals[vital] = [vital.damage, vital.defeated]
	for id: StringName in game._decks:
		shot._decks[id] = game._decks[id].cards()
	shot._space = game.board.player_space
	return shot


func restore(game: Game) -> void:
	for field: String in FIELDS:
		var value: Variant = _player[field]
		if value is Array:
			game.player.get(field).assign(value)
		else:
			game.player.set(field, value.duplicate() if value is Dictionary else value)
	for slot: CardSlot in _slots:
		slot.take()
		if _slots[slot][0]:
			slot.put(_slots[slot][0])
			if _slots[slot][1]:
				slot.capture()
	for id: StringName in _decks:
		game._decks[id]._cards.assign(_decks[id])
	game.loadout.refresh()
	for vital: VitalSlot in _vitals:
		vital.heal()
		vital.suffer(_vitals[vital][0])
		vital.defeated = _vitals[vital][1]
	game.board.move_player(_space)
