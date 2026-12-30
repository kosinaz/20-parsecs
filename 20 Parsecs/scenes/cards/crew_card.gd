extends CardView


func handles(value: CardData) -> bool:
	return value is CrewData and not value is CharacterData


func _render() -> void:
	var c := card as CrewData
	_set_text("Name", c.title)
	for portrait: String in ["Mol", "Acc", "Dio"]:
		_set_shown(portrait, c.id == portrait.to_lower())
	_show_skills(c.skills)


func help_text() -> String:
	var c := card as CrewData
	var text := "Crew\n%s\nSkills: %s" % [c.title, join_skills(c.skills)]
	return text if c.help == "" else text + "\n" + c.help
