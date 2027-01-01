extends CardView


func handles(value: CardData) -> bool:
	return value is JobData


func _render() -> void:
	var c := card as JobData
	_set_text("Name", c.title)
	_show_skills(c.skills)
	_set_text("To", c.destination)
	_set_shown("Reward", c.reward > 0)
	_set_text("RewardLabel", c.reward)
	_set_shown("Fame", c.fame > 0)
	_set_text("FameLabel", c.fame)
	_set_shown("PositiveRep", c.rep_gained != "")
	if c.rep_gained != "":
		get_node("%PositiveRepTexture").set("texture", Factions.icon(c.rep_gained))
	_set_shown("NegativeRep", c.rep_lost != "")
	if c.rep_lost != "":
		get_node("%NegativeRepTexture").set("texture", Factions.icon(c.rep_lost))
	_set_shown("Overclock", c.overclock_fame > 0)
	if c.overclock_fame > 0:
		get_node("%OCPositiveRepTexture").set("texture",
			load("res://images/positive-rep-%s.svg" % c.rep_gained.to_lower()))
		get_node("%OCNegativeRepTexture").set("texture", Factions.icon(c.overclock_rep_lost))


## Red: you lack the skill. Yellow: you have it once. Green: twice or more.
func tint_skills(loadout: Loadout) -> void:
	for icon: CanvasItem in get_node("%Skills").get_children():
		icon.self_modulate = Palette.skill_color(loadout.skill_ranks(icon.name.to_lower()))


func help_text() -> String:
	var c := card as JobData
	if c.help != "":
		return c.help
	var rewards: PackedStringArray = []
	if c.reward > 0:
		rewards.append("%dK" % c.reward)
	if c.fame > 0:
		rewards.append("%d fame" % c.fame)
	if c.rep_gained != "":
		rewards.append("1 %s reputation" % Factions.NAMES[c.rep_gained])
	if c.rep_lost != "":
		rewards.append("-1 %s reputation" % Factions.NAMES[c.rep_lost])
	var text := "Job\n%s\nYou will need: %s.\nGo to %s and complete the job to gain %s." % [
		c.title, join_skills(c.skills), c.destination, ", ".join(rewards)]
	if c.overclock_fame > 0:
		text += " If you already have 1 %s reputation, lose 1 %s reputation instead and gain 1 fame." % [
			Factions.NAMES[c.rep_gained], Factions.NAMES[c.overclock_rep_lost]]
	return text
