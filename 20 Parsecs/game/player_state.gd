class_name PlayerState
extends RefCounted

var money := 0
var fame := 0
## Faction letter -> -1, 0 or 1.
var reputation := {"A": 0, "B": 0, "C": 0, "D": 0}


func add_money(amount: int) -> void:
	money = maxi(money + amount, 0)


func rep(faction: String) -> int:
	return reputation[faction]


func change_rep(faction: String, delta: int) -> void:
	if faction != "":
		reputation[faction] = clampi(reputation[faction] + delta, -1, 1)
