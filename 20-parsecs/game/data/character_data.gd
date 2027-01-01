class_name CharacterData
extends CrewData

@export var attack := 0
@export var armor := 0

## Id the rules use for this character's ability and personal goal.
@export var ability: StringName
@export_multiline var ability_text := ""
@export_multiline var goal_text := ""
## Databank number of the starting card: 90 bounty, 91 cargo, 92 job.
@export var databank := 90
## Faction letter -> starting reputation.
@export var reputation: Dictionary = {}
## Also gets +1 reputation with a faction of the player's choice.
@export var choose_reputation := false
