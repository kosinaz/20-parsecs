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


static func box(fill: Color, border: Color, radius := 5, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style
