class_name JobData
extends CardData

@export var skills: PackedStringArray
@export var destination := ""
@export var reward := 0
@export var fame := 0
@export var rep_gained := ""
@export var rep_lost := ""
## "Favor" jobs: reputation lost instead when you already have rep_gained.
@export var overclock_rep_lost := ""
@export var overclock_fame := 0
