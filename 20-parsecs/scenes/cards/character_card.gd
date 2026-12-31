extends CardView


func handles(value: CardData) -> bool:
	return value is CharacterData


func _render() -> void:
	var c := card as CharacterData
	_set_text("Attack", c.attack)
	_set_text("Armor", c.armor)
	_show_skills(c.skills)


func help_text() -> String:
	var c := card as CharacterData
	return "Character\n%s\n%d ground attack\n%d ground armor\nSkills: %s" % [
		c.title, c.attack, c.armor, join_skills(c.skills)]
