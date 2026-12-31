class_name Patrol
extends Sprite2D

## Stats per level. A patrol levels up each time it is beaten.
const LEVELS: Array[Dictionary] = [
	{"attack": 3, "money": 5},
	{"attack": 5, "fame": 1},
	{"attack": 6, "fame": 1},
	{"invulnerable": true},
]

@export var faction := "A"
@export var home: NodePath

var space: Space
var level := 0


func stats() -> Dictionary:
	return LEVELS[level]


func invulnerable() -> bool:
	return stats().has("invulnerable")


func place(target: Space) -> void:
	space = target
	position = target.position


func description() -> String:
	var parts: PackedStringArray = []
	if stats().has("attack"):
		parts.append("%dS" % stats().attack)
	if stats().has("money"):
		parts.append("%dK" % stats().money)
	if stats().has("fame"):
		parts.append("%dF" % stats().fame)
	parts.append("invulnerable" if invulnerable() else "-1%sR" % faction)
	return "%s: %s" % [Factions.NAMES[faction], " ".join(parts)]
