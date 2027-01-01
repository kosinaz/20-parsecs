class_name Combat


class Result:
	var won: bool
	## Damage the player suffers.
	var taken: int
	## Damage dealt to the enemy.
	var dealt: int


static func _attack_roll(reroll_blank: bool, notes: PackedStringArray) -> Dice.Face:
	var face := Dice.roll()
	if face == Dice.Face.BLANK and reroll_blank:
		face = Dice.roll()
		notes.append("Targeting computer rerolled a blank")
	return face


static func _damage(face: Dice.Face) -> int:
	match face:
		Dice.Face.HIT:
			return 1
		Dice.Face.CRIT:
			return 2
	return 0


## Returns [damage, rolled_a_hit, rolled_a_crit, faces].
static func _enemy_roll(dice: int) -> Array:
	var faces: Array = range(dice).map(func(_i: int) -> Dice.Face: return Dice.roll())
	var total := 0
	for face: Dice.Face in faces:
		total += _damage(face)
	return [total, Dice.Face.HIT in faces, Dice.Face.CRIT in faces, faces]


## Character abilities that change your dice after the roll.
static func _abilities(mine: Array, me: PlayerState, notes: PackedStringArray) -> void:
	if me == null:
		return
	match me.ability:
		&"silas":
			var worst := mine.find(Dice.Face.BLANK)
			if worst >= 0:
				mine[worst] = Dice.roll()
				notes.append("Silas rerolled a blank")
		&"ax7":
			var rerolled := 0
			for i in mine.size():
				if mine[i] == Dice.Face.BLANK:
					mine[i] = Dice.roll()
					rerolled += 1
			if rerolled:
				notes.append("AX-7 rerolled %d dice" % rerolled)
		&"rhea":
			var focus := mine.find(Dice.Face.FOCUS)
			if focus >= 0 and not me.focus_used:
				me.focus_used = true
				mine[focus] = Dice.Face.CRIT
				notes.append("Rhea turned a Focus into a Crit")


static func _show(title: String, mine: Array, enemy: Array, notes: PackedStringArray, result: Result) -> void:
	Dice.record(title, [["You", mine], ["Enemy", enemy]], notes,
		"%s  %d vs %d damage" % ["Victory" if result.won else "Defeat", result.dealt, result.taken], result.won)


static func _result(dealt: int, taken: int) -> Result:
	var result := Result.new()
	result.dealt = dealt
	result.taken = maxi(taken, 0)
	result.won = result.taken <= dealt
	return result


static func ground(attack: int, enemy_attack: int, loadout: Loadout) -> Result:
	var notes := PackedStringArray()
	var mine: Array = []
	if loadout.has_item(&"plastoid_armor") and loadout.has_skill("strength"):
		enemy_attack -= 1
		notes.append("Plastoid armor: enemy rolls 1 die less")
	var dealt := 0
	var used_vibroax := false
	var used_vibroknife := false
	for i in attack:
		mine.append(_attack_roll(loadout.has_item(&"targeting_computer"), notes))
	_abilities(mine, loadout.owner, notes)
	for face: Dice.Face in mine:
		dealt += _damage(face)
		if face != Dice.Face.FOCUS:
			continue
		if not used_vibroax and loadout.has_item(&"vibroax") and loadout.has_skill("strength"):
			used_vibroax = true
			dealt += 2
			notes.append("Vibroax turned a Focus into a Crit")
		elif not used_vibroknife and loadout.has_item(&"vibroknife"):
			used_vibroknife = true
			dealt += 1
			notes.append("Vibroknife turned a Focus into a Hit")
	var enemy := _enemy_roll(enemy_attack)
	var taken: int = enemy[0]
	if loadout.has_item(&"jetpack"):
		if enemy[2] and loadout.has_skill("tactics"):
			taken -= 2
		elif enemy[1]:
			taken -= 1
	if taken < enemy[0]:
		notes.append("Jetpack blocked %d damage" % (enemy[0] - maxi(taken, 0)))
	var result := _result(dealt, taken)
	if result.won and loadout.has_item(&"blaster_rifle"):
		if result.taken > 2:
			notes.append("Blaster rifle limited your damage to 2")
		result.taken = mini(result.taken, 2)
	if result.won and loadout.owner:
		loadout.owner.combats_won += 1
	_show("Ground combat", mine, enemy[3], notes, result)
	return result


static func ship(attack: int, enemy_attack: int, loadout: Loadout) -> Result:
	var tactics := loadout.has_skill("tactics")
	var notes := PackedStringArray()
	var mine: Array = []
	if loadout.has_item(&"maneuvering_thrusters") and tactics:
		enemy_attack -= 1
		notes.append("Maneuvering thrusters: enemy rolls 1 die less")
	var dealt := 0
	# Autoblaster: two focus become hits, or with Tactics one focus becomes a crit.
	var conversions := 0
	if loadout.has_item(&"autoblaster"):
		conversions = 1 if tactics else 2
	for i in attack:
		mine.append(_attack_roll(loadout.has_item(&"targeting_computer"), notes))
	_abilities(mine, loadout.owner, notes)
	for face: Dice.Face in mine:
		dealt += _damage(face)
		if face == Dice.Face.FOCUS and conversions > 0:
			conversions -= 1
			dealt += 2 if tactics else 1
			notes.append("Autoblaster turned a Focus into a %s" % ("Crit" if tactics else "Hit"))
	var enemy := _enemy_roll(enemy_attack)
	var taken: int = enemy[0]
	if loadout.has_item(&"ion_cannon"):
		if enemy[2] and tactics:
			taken -= 2
		elif enemy[1]:
			taken -= 1
	if taken < enemy[0]:
		notes.append("Ion cannon blocked %d damage" % (enemy[0] - maxi(taken, 0)))
	var result := _result(dealt, taken)
	if result.won and loadout.owner:
		loadout.owner.combats_won += 1
	_show("Ship combat", mine, enemy[3], notes, result)
	return result
