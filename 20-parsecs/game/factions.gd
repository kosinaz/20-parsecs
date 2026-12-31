class_name Factions

const ALL: Array[String] = ["A", "B", "C", "D"]
const NAMES := {"A": "Ahut", "B": "Basyn", "C": "Cimp", "D": "Dreb"}


static func icon(faction: String) -> Texture2D:
	return load("res://images/patrol %s.svg" % faction.to_lower())
