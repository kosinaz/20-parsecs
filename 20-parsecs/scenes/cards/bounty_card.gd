extends CardView

var captured := false


func handles(value: CardData) -> bool:
	return value is BountyData


func _render() -> void:
	var c := card as BountyData
	_set_shown("Contact", not captured)
	get_node("%Level").set("texture", load("res://images/person%d.svg" % c.level))
	_set_text("Name", c.title)
	_set_text("Attack", c.attack)
	_set_shown("GroundAttack", not c.ship_combat)
	_set_shown("ShipAttack", c.ship_combat)
	_set_text("KillReward", "%dK" % c.kill_reward)
	_set_text("KillFame", c.kill_fame)
	_set_text("To", c.destination)
	_set_text("DeliverReward", "%dK" % c.deliver_reward)
	_set_text("DeliverFame", c.deliver_fame)
	_set_shown("KillRep", c.rep_lost != "")
	_set_shown("DeliverRep2", c.rep_lost != "")
	if c.rep_lost != "":
		get_node("%KillRepIcon").set("texture", Factions.icon(c.rep_lost))
		get_node("%DeliverRep2Icon").set("texture", Factions.icon(c.rep_lost))
	_set_shown("DeliverRep1", c.rep_gained != "")
	if c.rep_gained != "":
		get_node("%DeliverRep1Icon").set("texture", Factions.icon(c.rep_gained))


func help_text() -> String:
	var c := card as BountyData
	var text := "Bounty\nFind %s! He is a level %d contact. He has %d %s attack. " % [
		c.title, c.level, c.attack, "ship" if c.ship_combat else "ground"]
	text += "Eliminate him and gain %dK, %d fame" % [c.kill_reward, c.kill_fame]
	if c.rep_lost != "":
		text += ", and -1 %s reputation" % Factions.NAMES[c.rep_lost]
	text += ". Or deliver him to %s, and gain %dK, %d fame" % [c.destination, c.deliver_reward, c.deliver_fame]
	if c.rep_gained != "":
		text += ", 1 %s reputation" % Factions.NAMES[c.rep_gained]
	if c.rep_lost != "":
		text += ", and -1 %s reputation" % Factions.NAMES[c.rep_lost]
	return text + "."
