class_name Dice

enum Face { HIT, CRIT, BLANK, FOCUS }

const DIE: Array[Face] = [Face.HIT, Face.HIT, Face.HIT, Face.CRIT, Face.BLANK, Face.BLANK, Face.FOCUS, Face.FOCUS]


static func roll() -> Face:
	return DIE.pick_random()


## Two dice. A crit always passes, a hit needs one rank in the skill, a focus needs two.
static func skill_test(ranks: int) -> bool:
	var faces := [roll(), roll()]
	return Face.CRIT in faces \
		or (Face.HIT in faces and ranks >= 1) \
		or (Face.FOCUS in faces and ranks >= 2)
