## Base class for every card. Card resources are read-only at runtime:
## per-game state (captured, bartering, ...) lives in the slot holding the card.
class_name CardData
extends Resource

## Fixed identifier used by the game rules. Do not change it when renaming a card.
@export var id: StringName
## Display name.
@export var title := ""
@export var buy := 0
## Starting cards only: the planet you begin on.
@export var start_planet := ""
## Faction letter of the patrol that moves when this card is revealed, or "".
@export var patrol := ""
@export var patrol_move := 0
@export_multiline var help := ""

## Id of the market deck the card returns to when discarded.
var source: StringName
