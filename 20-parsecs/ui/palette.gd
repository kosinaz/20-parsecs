class_name Palette

const SPACE := Color("070a14")
const HULL := Color("111a2e")
const HULL_LIGHT := Color("1b2845")
const EDGE := Color("2b3d66")
const SIGNAL := Color("4cc9f0")
const CREDIT := Color("ffc857")
const DANGER := Color("ff5d73")
const TEXT := Color("e8eeff")
const MUTED := Color("5d6a8a")


## Colour for owning a skill [param ranks] times.
static func skill_color(ranks: int) -> Color:
	if ranks <= 0:
		return DANGER
	return CREDIT if ranks == 1 else Color("5dffa0")


static func box(fill: Color, border: Color, radius := 5, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style
