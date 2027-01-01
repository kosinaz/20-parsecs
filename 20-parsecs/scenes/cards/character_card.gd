extends CardView


func handles(value: CardData) -> bool:
	return value is CharacterData


func _render() -> void:
	var c := card as CharacterData
	_set_text("Attack", c.attack)
	_set_text("Armor", c.armor)
	_show_skills(c.skills)
	if _name == null:
		_name = Label.new()
		add_child(_name)
	_name.text = c.title


var _name: Label


func help_text() -> String:
	var c := card as CharacterData
	return "%s\n%d ground attack, %d health\nSkills: %s\n%s\nGoal: %s" % [
		c.title, c.attack, c.armor, join_skills(c.skills), c.ability_text, c.goal_text]
