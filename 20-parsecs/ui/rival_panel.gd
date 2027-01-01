## Always-visible summary of the rival and what it just did.
class_name RivalPanel
extends PanelContainer

var _text := Label.new()
var hero := ""


func _ready() -> void:
	theme_type_variation = &"HudPanel"
	position = Vector2(2, 64)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 5)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 136
	_text.add_theme_font_size_override(&"font_size", 9)
	margin.add_child(_text)
	add_child(margin)


func refresh(bot: Bot) -> void:
	var lines: PackedStringArray = ["%s   Fame %d/%d" % [hero if hero else Bot.NAME, bot.fame(), Game.FAME_TO_WIN]]
	lines.append("Money %dK   Hover for more" % bot.player.money)
	for entry in bot.log_lines:
		lines.append("- " + entry)
	_text.text = "\n".join(lines)
	tooltip_text = bot.summary()
	size = Vector2.ZERO
