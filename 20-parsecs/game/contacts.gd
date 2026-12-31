## What happens when you talk to each contact.
class_name Contacts

## Contact names by level (1 to 3). Each game shuffles these.
const POOLS := [
	["Tne", "Naz", "Nad", "Tob", "Aba", "El1"],
	["Mol", "Anu", "Keh", "Ode", "Aka", "Dio", "Ana"],
	["Nat", "Acc", "Rag", "Nwa", "All", "Os2", "Ata", "Are", "Jom"],
]


## What the crew dialog should show.
class Offer:
	var text := ""
	## Price to join the crew, or -1 if the contact does not offer to join.
	var join_cost := -1
	var join_allowed := true
	## Name of the service button to show ("Anu", "All", "Nad", "Nwa", "Ana", "Jom"), or "".
	var service := ""
	var service_cost := 0


## Runs the encounter (including skill tests and ambushes) and returns the outcome.
static func meet(contact: String, game: Game) -> Offer:
	var offer := Offer.new()
	var me := game.player
	var gear := game.loadout
	match contact:
		"Mol":
			var bounties := gear.contracts.filter(func(s: CardSlot) -> bool: return s.card is BountyData)
			offer.join_cost = 3 - bounties.size()
			offer.text = "Mol is available for hire.\nProvides 1 Ground Attack and Tactics."
		"Anu":
			offer.service = "Anu"
			offer.service_cost = 2
			offer.text = "Anu offers Ahut Reputation."
		"Nat":
			offer.join_cost = 1
			offer.join_allowed = gear.contracts.any(func(s: CardSlot) -> bool: return s.card != null)
			offer.text = "Nat is available for hire for someone,\nwho has a Job or Bounty.\nProvides Strength."
		"Keh":
			offer.join_cost = 2
			offer.text = "Keh is available for hire.\nProvides Piloting."
		"Acc":
			offer.join_cost = 4
			offer.text = "Acc is available for hire.\nProvides 1 Ground Armor, 2 Ship Armor,\nPiloting and Strength."
		"Tob":
			offer.join_cost = 2
			offer.text = "Tob is available for hire.\nProvides Tech."
		"Aka":
			offer.join_cost = 3
			offer.text = "Aka is available for hire.\nHe provides Influence."
		"Naz":
			offer.join_cost = 2
			if game.skill_test("strength"):
				offer.text = "Naz is available for hire.\nHe provides Tech."
			else:
				game.hurt_character(2)
				offer.text = "You have failed Naz's Strength test\nand suffered some damage.\nBut he is available for hire and provides Tech."
		"Aba":
			offer.join_cost = 3
			if game.skill_test("strength"):
				offer.text = "Aba is available for hire.\nHe provides Strength."
			else:
				game.hurt_character(2)
				offer.text = "You have failed Aba's Strength test\nand suffered some damage. But he is\navailable for hire and provides Strength."
		"Tne":
			if me.rep("B") == -1:
				if game.skill_test("stealth"):
					offer.text = "Tne wanted to attack you, because of your low\nBasyn Reputation, but you have escaped."
				else:
					game.hurt_character(2)
					offer.text = "Tne attacked you, because of your low\nBasyn Reputation and Stealth."
			elif game.skill_test("influence"):
				offer.join_cost = 0
				offer.text = "You convinced Tne to join you.\nHe provides Stealth."
			else:
				offer.join_cost = 2
				offer.text = "Tne is available for hire.\nHe provides Stealth."
		"Ode":
			if me.rep("A") == -1:
				if game.skill_test("stealth"):
					offer.text = "Ode tried to attack you, because of your\nlow Ahut reputation, but you have escaped."
				else:
					game.hurt_character(2)
					offer.text = "Ode attacked you, because of your\nlow Ahut reputation."
			elif game.skill_test("influence"):
				offer.join_cost = 0
				offer.text = "You have convinced Ode to join for free.\nHe provides Stealth."
			else:
				offer.join_cost = 2
				offer.text = "Ode is available for hire.\nHe provides Stealth."
		"Dio":
			if me.rep("B") == -1:
				if game.skill_test("stealth"):
					offer.text = "Dio tried to attack you, because of your\nlow Basyn reputation, but you have escaped."
				else:
					game.hurt_character(2)
					offer.text = "Dio attacked you, because of your\nlow Basyn reputation."
			elif game.skill_test("tech"):
				offer.join_cost = 0
				offer.text = "You have hacked Dio to join you.\nHe provides Strength."
			else:
				offer.text = "You tried to hack Dio to join,\nbut you don't have enough Tech skill."
		"Os2":
			if game.skill_test("tech"):
				offer.join_cost = 0
				offer.text = "You have hacked Os2 to join you.\nHe provides Strength."
			elif me.rep("C") == -1 or me.rep("D") == 1:
				game.hurt_character(3)
				offer.text = "Os2 attacked you, because of your reputation."
			else:
				offer.text = "You tried to hack Os2 to join,\nbut you don't have enough Tech skill."
		"El1":
			if game.skill_test("tech"):
				offer.join_cost = 0
				offer.text = "You hacked El1 to join you.\nHe provides Influence."
			else:
				offer.join_cost = 2
				offer.text = "El1 is available for hire.\nIt provides Influence."
		"Are":
			if me.rep("C") == 1 or me.rep("D") == -1:
				if game.skill_test("stealth"):
					offer.text = "Are tried to attack you because of\nyour reputation, but you have escaped."
				else:
					game.hurt_character(2)
					offer.text = "Are attacked you because of\nyour reputation."
			elif game.skill_test("influence"):
				offer.join_cost = 0
				offer.text = "You have convinced Are to join you.\nHe provides Tactics."
			else:
				offer.text = "You have failed to convince\nAre to join you."
		"Ata":
			if me.rep("C") < 1:
				offer.join_cost = 4
				offer.text = "Ata is available for hire.\nProvides Influence and Knowledge."
			else:
				offer.text = "Ata doesn't like you,\nbecause of your Cimp reputation."
		"Nad":
			if (me.rep("C") == -1 or me.rep("D") == 1) and not game.skill_test("stealth"):
				offer.service = "Nad"
				offer.text = "The Cimp patrol was looking for you\nbecause of your reputation,\nand Nad led them to you."
			else:
				offer.join_cost = 2
				offer.text = "Nad is available for hire.\nHe provides Knowledge."
		"All":
			if me.rep("C") == -1 or me.rep("D") == 1:
				offer.join_cost = 2
				offer.text = "All is available for hire.\nHe provides Piloting."
			else:
				offer.service = "All"
				offer.service_cost = 2
				offer.text = "All offers Dreb reputation."
		"Rag":
			if Factions.ALL.any(func(f: String) -> bool: return me.rep(f) == -1):
				var result := Combat.ground(gear.ground_attack(), 5, gear)
				game.hurt_character(result.taken)
				if result.won:
					offer.text = "Rag attacked you because\nyou have some low reputation.\nYou have won and gained 1 Fame."
					game.board.remove_contact(contact)
					game.gain_fame(1)
				else:
					offer.text = "Rag attacked you because\nyou have some low reputation.\nYou have lost the combat."
			else:
				offer.text = "Rag has no business with you."
		"Nwa":
			if me.rep("C") > -1:
				offer.service = "Nwa"
				offer.text = "Nwa offers you a job on Clot, that requires\nInfluence, Strength, Tactics.\nReward is 7K, 1 Fame, and Cimp reputation."
			else:
				var result := Combat.ground(gear.ground_attack(), 4, gear)
				var damage := result.taken
				if result.won:
					offer.text = "Nwa attacked you, because of your\nlow Cimp reputation, but you won."
					damage -= 2
				else:
					offer.text = "Nwa attacked you, because of your\nlow Cimp reputation."
				game.hurt_character(maxi(damage, 0))
		"Ana":
			if me.rep("D") > -1:
				offer.service = "Ana"
				offer.text = "Ana offers you a job on the Cimp patrol.\nIt needs Stealth, Piloting and both combat skills.\nReward is 2 Fame and Dreb reputation."
			else:
				# The original game gives this one away for free.
				offer.service = "All"
				offer.text = "Ana offers Dreb reputation."
		"Jom":
			if me.rep("B") == -1:
				offer.text = "You need Basyn reputation,\nto talk with Jom."
			else:
				offer.service = "Jom"
				offer.text = "Jom gives you 5K in exchange\nof your Basyn reputation."
	return offer
