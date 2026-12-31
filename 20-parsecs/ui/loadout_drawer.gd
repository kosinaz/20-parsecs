## Button that shows and hides the character and ship slots. While they are
## open the market slides up, so bartering still works with both in view.
class_name LoadoutDrawer
extends Button

const MARKET_SHIFT := Vector2(0, -158)
## Button positions, relative to the screen centre.
const CLOSED_AT := Vector2(-110, 254)
const OPEN_AT := Vector2(346, 18)

var is_open := false

var _summary := ""
var _movers: Array[Control] = []
var _home: Array[Vector2] = []
var _tween: Tween
var _flash: Tween


func _ready() -> void:
	_movers.assign([%Market, %UsedShipMarket, %Fame.get_parent(), %Money.get_parent()])
	for mover in _movers:
		_home.append(Vector2(mover.offset_left, mover.offset_top))
	pressed.connect(func() -> void: set_open(not is_open))
	set_open(false, false)


func set_open(open: bool, animate := true) -> void:
	var changed := open != is_open
	is_open = open
	for node: CanvasItem in [%LoadoutPanel, %CharacterSlots, %ShipSlots]:
		node.visible = open
	_relabel()
	_move_to(OPEN_AT if open else CLOSED_AT, self)
	if _tween:
		_tween.kill()
	if animate and changed:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in _movers.size():
		var target := _home[i] + (MARKET_SHIFT if open else Vector2.ZERO)
		var control := _movers[i]
		if animate and changed:
			_tween.tween_method(_move_to.bind(control), Vector2(control.offset_left, control.offset_top), target, 0.18)
		else:
			_move_to(target, control)


## Keeps health readable while the slots are hidden.
func update_summary(loadout: Loadout) -> void:
	var you := loadout.character
	var ship := loadout.ship
	_summary = "You %d/%d   Ship %d/%d" % [
		you.max_health - you.damage, you.max_health, ship.max_health - ship.damage, ship.max_health]
	theme_type_variation = &"DangerButton" if you.damage > 0 or ship.damage > 0 else &""
	_relabel()


## Draws the eye after a new card lands in a hidden slot.
func flash() -> void:
	if is_open:
		return
	if _flash:
		_flash.kill()
	_flash = create_tween().set_loops(3)
	_flash.tween_property(self, "modulate", Color(1.8, 1.8, 1.8), 0.15)
	_flash.tween_property(self, "modulate", Color.WHITE, 0.25)


func _relabel() -> void:
	text = "Close (Esc)" if is_open else "Loadout (I)     " + _summary
	size = Vector2(100 if is_open else 220, 24)


func _move_to(to: Vector2, control: Control) -> void:
	var extent := control.size
	control.offset_left = to.x
	control.offset_top = to.y
	control.offset_right = to.x + extent.x
	control.offset_bottom = to.y + extent.y
