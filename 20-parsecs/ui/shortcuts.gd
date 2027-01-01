## Keyboard shortcuts for the turn buttons.
class_name Shortcuts
extends Node

const KEYS := {KEY_G: "Gain2K", KEY_R: "Recover", KEY_SPACE: "Finish", KEY_S: "Explore", KEY_J: "Job", KEY_A: "Attack",
	KEY_Z: "UndoTurn", KEY_I: "LoadoutToggle", KEY_ESCAPE: "LoadoutToggle"}

var _root: Node


func setup(root: Node) -> void:
	_root = root


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo or not KEYS.has(key.keycode):
		return
	if _root.dice_overlay.visible:
		return
	# Popups are modal: no shortcuts while one is open.
	for popup in _root.get_node("%Dialogs").get_children():
		if popup.has_node("Window") and popup.visible:
			return
	var button: Button = _root.get_node("%" + KEYS[key.keycode])
	if key.keycode == KEY_ESCAPE and not (button as LoadoutDrawer).is_open:
		return
	if button.is_visible_in_tree() and not button.disabled:
		button.pressed.emit()
