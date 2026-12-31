class_name Dice

enum Face { HIT, CRIT, BLANK, FOCUS }

const DIE: Array[Face] = [Face.HIT, Face.HIT, Face.HIT, Face.CRIT, Face.BLANK, Face.BLANK, Face.FOCUS, Face.FOCUS]


static func roll() -> Face:
	return DIE.pick_random()


## Rolls waiting to be shown to the player, oldest first. Each entry is
## {title, rows: [[label, faces]], notes, outcome, good}.
static var history: Array[Dictionary] = []


static func record(title: String, rows: Array, notes: PackedStringArray, outcome: String, good: bool) -> void:
	history.append({"title": title, "rows": rows, "notes": notes, "outcome": outcome, "good": good})
	if history.size() > 30:
		history.pop_front()


## Two dice. A crit always passes, a hit needs one rank in the skill, a focus needs two.
static func skill_test(ranks: int, skill := "") -> bool:
	var faces := [roll(), roll()]
	var passed := Face.CRIT in faces \
		or (Face.HIT in faces and ranks >= 1) \
		or (Face.FOCUS in faces and ranks >= 2)
	var needs: String = ["Crit", "Crit or Hit", "Crit, Hit or Focus"][mini(ranks, 2)]
	record("%s test" % skill.capitalize(), [["You", faces]],
		PackedStringArray(["Rank %d: needs %s" % [ranks, needs]]), "Passed" if passed else "Failed", passed)
	return passed
