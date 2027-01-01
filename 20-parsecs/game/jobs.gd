## Resolves jobs. Each job is a chain of skill tests and fights.
class_name Jobs


## What the job dialog should show.
class Report:
	var completed := false
	var failed := false
	var influence_passed := false
	var influence_failed := false
	var influence_failed_early := false
	var discarded := false
	var damaged := false
	var paid := false
	var defeated := false
	var note := ""
	var lost_rep := ""


static func attempt(slot: CardSlot, game: Game) -> Report:
	var job := slot.card as JobData
	var report := Report.new()
	match job.id:
		&"casino_heist": _casino_heist(slot, game, report)
		&"stash_raid": _stash_raid(slot, game, report)
		&"freighter_hijack": _freighter_hijack(slot, game, report)
		&"jewel_heist": _jewel_heist(slot, game, report)
		&"ekes_run": _ekes_run(slot, game, report)
		&"temple_raid": _temple_raid(slot, game, report)
		&"mine_rescue": _mine_rescue(slot, game, report)
		&"spy_hunt": _spy_hunt(slot, game, report)
		&"clot_rebellion": _clot_rebellion(slot, game, report)
		&"prison_break": _prison_break(slot, game, report)
		&"safe_passage": _starter(slot, game, report, ["strength", "piloting"], true, true)
		&"heavy_hitters": _starter(slot, game, report, ["strength"], true, false)
		&"pirate_trouble": _starter(slot, game, report, ["piloting"], false, true)
		_:
			if job.overclock_rep_lost != "":
				_favor(slot, game, report)
			else:
				push_error("No rules for job '%s'" % job.id)
				report.failed = true
	return report


static func _complete(slot: CardSlot, game: Game, report: Report) -> void:
	var job := slot.card as JobData
	report.completed = true
	game.player.jobs_completed += 1
	game.player.add_money(job.reward)
	game.gain_fame(job.fame)
	game.player.change_rep(job.rep_gained, 1)
	game.player.change_rep(job.rep_lost, -1)
	slot.take()


## Fails [param test] repeatedly until it passes; returns the number of failures.
static func _retry(game: Game, skill: String) -> int:
	var failures := 0
	while not game.skill_test(skill):
		failures += 1
	return failures


static func _fail(report: Report, note: String, defeated := true) -> void:
	report.failed = true
	report.defeated = defeated
	report.note = note


## Applies the accumulated damage, then pays out even if it defeated the player.
static func _finish_hurt(slot: CardSlot, game: Game, report: Report, damage: int, on_ship: bool, note: String) -> void:
	var target := game.loadout.ship if on_ship else game.loadout.character
	target.suffer(damage)
	if target.defeated:
		report.defeated = true
		report.note = note
	else:
		report.damaged = damage > 0
	_complete(slot, game, report)


## Starting jobs: one test (with your best listed skill); failing costs 1 damage.
static func _starter(slot: CardSlot, game: Game, report: Report, skills: Array,
		hurts_you: bool, hurts_ship: bool) -> void:
	var best: String = skills[0]
	for skill: String in skills:
		if game.loadout.skill_ranks(skill) > game.loadout.skill_ranks(best):
			best = skill
	if game.skill_test(best):
		_complete(slot, game, report)
		return
	if hurts_you:
		game.loadout.character.suffer(1)
	if hurts_ship:
		game.loadout.ship.suffer(1)
	report.failed = true
	report.damaged = true


static func _favor(slot: CardSlot, game: Game, report: Report) -> void:
	var job := slot.card as JobData
	if game.skill_test(job.skills[0]):
		report.completed = true
		game.player.jobs_completed += 1
		game.player.add_money(job.reward)
		if game.player.rep(job.rep_gained) == 1:
			game.player.change_rep(job.overclock_rep_lost, -1)
			game.gain_fame(job.overclock_fame)
		else:
			game.player.change_rep(job.rep_gained, 1)
		game.loadout.discard(slot)
		return
	report.failed = true
	if randi() % 2 == 0:
		if game.skill_test("influence"):
			report.influence_passed = true
		else:
			report.influence_failed = true
			report.lost_rep = job.rep_gained
			game.player.change_rep(job.rep_gained, -1)
	elif game.player.rep(job.overclock_rep_lost) == 1:
		report.discarded = true
		game.loadout.discard(slot)


static func _casino_heist(slot: CardSlot, game: Game, report: Report) -> void:
	if not game.skill_test("influence"):
		report.failed = true
		report.influence_failed_early = true
		return
	if game.skill_test("tech"):
		if game.skill_test("strength"):
			_complete(slot, game, report)
			return
	else:
		game.hurt_character(1)
	var character := game.loadout.character
	while true:
		var result := Combat.ground(game.loadout.ground_attack(), 3, game.loadout)
		character.suffer(result.taken)
		if character.defeated:
			report.failed = true
			report.defeated = true
			return
		if result.won:
			report.damaged = character.damage > 0
			_complete(slot, game, report)
			return


static func _stash_raid(slot: CardSlot, game: Game, report: Report) -> void:
	for skill: String in ["piloting", "stealth", "knowledge", "tech"]:
		if not game.skill_test(skill):
			game.hurt_character(2)
			if game.loadout.character.defeated:
				_fail(report, "You are defeated, because\nyou lack enough %s skill." % skill.capitalize())
				return
	report.damaged = game.loadout.character.damage > 0
	_complete(slot, game, report)


static func _freighter_hijack(slot: CardSlot, game: Game, report: Report) -> void:
	var damage := 0
	for skill: String in ["knowledge", "stealth", "strength"]:
		if not game.skill_test(skill):
			damage += 1
	var tests_passed := damage == 0
	var result := Combat.ship(game.loadout.ship_attack(), 3, game.loadout)
	damage += result.taken
	if result.won and damage > 0:
		damage -= 1
	var ship := game.loadout.ship
	ship.suffer(damage)
	if not ship.defeated:
		report.damaged = ship.damage > 0
		_complete(slot, game, report)
	elif result.won:
		_fail(report, "You are defeated, because\nyou are not skilled enough.")
	elif tests_passed:
		_fail(report, "You are defeated, because\nyou lost a ship combat.")
	else:
		_fail(report, "You are defeated, because\nyou are not skilled enough,\nand you lost a ship combat.")


static func _jewel_heist(slot: CardSlot, game: Game, report: Report) -> void:
	var damage := 0
	if not game.skill_test("knowledge"):
		damage += 1
	if not game.skill_test("tactics"):
		if game.player.money >= 3:
			game.player.add_money(-3)
			report.paid = true
		else:
			damage += 1
	if not game.skill_test("influence"):
		damage += 1
	if not game.skill_test("stealth"):
		damage += 2
	var character := game.loadout.character
	if game.skill_test("strength"):
		# As in the original: with Strength you get out before the damage applies.
		report.damaged = character.damage > 0
		_complete(slot, game, report)
		return
	var result := Combat.ground(game.loadout.ground_attack(), 4, game.loadout)
	damage += result.taken
	if result.won:
		damage = maxi(damage - 2, 0)
	character.suffer(damage)
	if not character.defeated:
		report.damaged = character.damage > 0
		_complete(slot, game, report)
	elif result.won:
		_fail(report, "You are defeated, because\nyou are not skilled enough.")
	else:
		_fail(report, "You are defeated, because\nyou are not skilled enough,\nand you lost a ground combat.")


static func _ekes_run(slot: CardSlot, game: Game, report: Report) -> void:
	for skill: String in ["influence", "strength"]:
		if not game.skill_test(skill):
			_fail(report, "Because you don't have enough %s." % skill.capitalize(), false)
			return
	var damage := 0
	if not game.skill_test("tactics"):
		damage += 2
	if not game.skill_test("knowledge"):
		damage += 2
	game.board.move_player(game.board.maelstrom())
	damage += _retry(game, "piloting")
	_finish_hurt(slot, game, report, damage, true,
		"But your ship is defeated due to\ntoo many failed skills tests.")


static func _temple_raid(slot: CardSlot, game: Game, report: Report) -> void:
	if not game.skill_test("knowledge"):
		_fail(report, "Because you don't have enough Knowledge.", false)
		return
	var damage := 0 if game.skill_test("stealth") else 1
	damage += _retry(game, "tactics")
	_finish_hurt(slot, game, report, damage, false,
		"But you are defeated,\nbecause you don't have enough Tactics.")


static func _mine_rescue(slot: CardSlot, game: Game, report: Report) -> void:
	var damage := 0
	if not (game.skill_test("knowledge") and game.skill_test("stealth")):
		var result := Combat.ground(game.loadout.ground_attack(), 4, game.loadout)
		damage += result.taken
		if not result.won:
			damage += _retry(game, "strength")
	damage += _retry(game, "strength")
	_finish_hurt(slot, game, report, damage, false,
		"But you are defeated,\nbecause you don't have enough Strength.")


static func _spy_hunt(slot: CardSlot, game: Game, report: Report) -> void:
	var damage := 0
	if not game.skill_test("influence"):
		var result := Combat.ground(game.loadout.ground_attack(), 3, game.loadout)
		damage = maxi(result.taken - 2, 0) if result.won else result.taken
	damage += _retry(game, "knowledge")
	damage += _retry(game, "tactics")
	_finish_hurt(slot, game, report, damage, false,
		"But you are defeated,\nbecause you don't have enough skills.")


static func _clot_rebellion(slot: CardSlot, game: Game, report: Report) -> void:
	var damage := 0
	var fight := false
	var strength := true
	if not game.skill_test("influence"):
		if game.player.rep("D") > -1:
			game.player.change_rep("D", -1)
		else:
			fight = true
	if fight:
		var result := Combat.ground(game.loadout.ground_attack(), 4, game.loadout)
		damage += result.taken
		strength = not result.won
	if strength and not game.skill_test("strength"):
		damage += 2
	if not game.skill_test("tactics"):
		damage += 3
	_finish_hurt(slot, game, report, damage, false,
		"But you are defeated,\nbecause you don't have enough skills.")


static func _prison_break(slot: CardSlot, game: Game, report: Report) -> void:
	var damage := 0
	if not game.skill_test("stealth"):
		var result := Combat.ship(game.loadout.ship_attack(), 3, game.loadout)
		damage += result.taken
		if not result.won and not game.skill_test("piloting"):
			damage += 2
	var ship := game.loadout.ship
	var character := game.loadout.character
	ship.suffer(damage)
	var won := false
	while not won and not character.defeated and not ship.defeated:
		var result := Combat.ground(game.loadout.ground_attack(), 3, game.loadout)
		damage += result.taken
		character.suffer(result.taken)
		won = result.won
	if character.defeated or ship.defeated:
		_fail(report, "You are defeated, because\nyou don't have enough skills.")
	else:
		report.damaged = damage > 0
		_complete(slot, game, report)
