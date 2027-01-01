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


# --- Character --------------------------------------------------------------

var ability: StringName
var goal_done := false
var tokens: Array[String] = []
var jobs_completed := 0
var illegal_delivered := 0
var combats_won := 0
var bounties_rewarded := 0
## Once-per-turn uses.
var action_used := false
var focus_used := false
var skill_used := false


func new_turn() -> void:
	action_used = false
	focus_used = false
	skill_used = false
