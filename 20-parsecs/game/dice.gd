class_name Dice

enum Face { HIT, CRIT, BLANK, FOCUS }

const DIE: Array[Face] = [Face.HIT, Face.HIT, Face.HIT, Face.CRIT, Face.BLANK, Face.BLANK, Face.FOCUS, Face.FOCUS]


## Counts every die rolled, so that undo knows when luck has been tested.
static var rolls := 0


static func roll() -> Face:
	rolls += 1
	return DIE.pick_random()


## Rolls waiting to be shown to the player, oldest first. Each entry is
## {title, rows: [[label, faces]], notes, outcome, good}.
static var history: Array[Dictionary] = []


static func record(title: String, rows: Array, notes: PackedStringArray, outcome: String, good: bool) -> void:
	history.append({"title": title, "rows": rows, "notes": notes, "outcome": outcome, "good": good})
	if history.size() > 30:
		history.pop_front()


## Two dice. A crit always passes, a hit needs one rank in the skill, a focus needs two.
static func _passes(faces: Array, ranks: int) -> bool:
	return Face.CRIT in faces or (Face.HIT in faces and ranks >= 1) or (Face.FOCUS in faces and ranks >= 2)


static func skill_test(ranks: int, skill := "", me: PlayerState = null) -> bool:
	var notes := PackedStringArray()
	if me and me.ability == &"nyra" and not me.skill_used and ranks < 2:
		me.skill_used = true
		ranks += 1
		notes.append("Doctor Nyra added a %s rank" % skill.capitalize())
	var faces := [roll(), roll()]
	if me and me.ability == &"silas" and not _passes(faces, ranks):
		faces[0 if faces[0] == Face.BLANK else 1] = roll()
		notes.append("Silas rerolled a die")
	if me and me.ability == &"rhea" and not me.focus_used and not _passes(faces, ranks) and Face.FOCUS in faces:
		me.focus_used = true
		faces[faces.find(Face.FOCUS)] = Face.CRIT
		notes.append("Rhea turned a Focus into a Crit")
	var passed := _passes(faces, ranks)
	var needs: String = ["Crit", "Crit or Hit", "Crit, Hit or Focus"][mini(ranks, 2)]
	notes.append("Rank %d: needs %s" % [ranks, needs])
	record("%s test" % skill.capitalize(), [["You", faces]], notes, "Passed" if passed else "Failed", passed)
	return passed
