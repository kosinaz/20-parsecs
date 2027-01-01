@tool
## The star map: links between spaces, plus where the player and patrols are.
class_name Board
extends Node2D

signal space_pressed(space: Space)
signal contact_pressed(space: Space, index: int)

const LINK_COLOR := Palette.EDGE

var player_space: Space
var patrols: Dictionary[String, Patrol] = {}

var _spaces: Dictionary[int, Space] = {}
var _astar := AStar2D.new()
var _reachable: Array[Space] = []
var _time := 0.0
var _stars := PackedVector2Array()

@onready var _player_token: Sprite2D = %Player


func _ready() -> void:
	_scatter_stars()
	# The editor only previews the map; there is no game to set up.
	if Engine.is_editor_hint():
		queue_redraw()
		return
	for space: Space in get_children():
		_spaces[space.id] = space
		_astar.add_point(space.id, space.position, space.path_weight)
		space.pressed.connect(space_pressed.emit)
		space.contacted.connect(contact_pressed.emit)
	for space: Space in _spaces.values():
		for other in space.links:
			_astar.connect_points(space.id, other)
	for faction in Factions.ALL:
		var patrol: Patrol = get_node("%Patrol" + faction)
		patrols[faction] = patrol
		patrol.place(_home(patrol))
	move_player(_spaces[3])
	queue_redraw()


func _scatter_stars() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 20
	_stars.clear()
	for i in 160:
		_stars.append(Vector2(random.randf() * 1024.0, random.randf() * 576.0))


func _draw() -> void:
	for i in _stars.size():
		draw_circle(to_local(_stars[i]), 0.9 if i % 7 == 0 else 0.5, Color(Palette.TEXT, 0.45), true, -1.0, true)
	# Drawn from the spaces' "links" so that it also works in the editor.
	for space: Node2D in get_children():
		for other: int in space.get("links"):
			draw_line(space.position, (get_node("Space%d" % other) as Node2D).position, LINK_COLOR, 2, true)
	# A wave: each space swells in turn, nearest first, then it starts over.
	var period := _reachable.size() * 0.09 + 0.8
	for i in _reachable.size():
		var space := _reachable[i]
		var local := fmod(_time, period) - i * 0.09
		var swell := sin(local / 0.45 * PI) if local > 0.0 and local < 0.45 else 0.0
		var radius := (24.0 if space.is_planet() else 7.0) * (1.0 + 0.22 * swell)
		draw_circle(space.position, radius, Color(Palette.SIGNAL, 0.16 + 0.22 * swell), true, -1.0, true)
		draw_circle(space.position, radius, Palette.SIGNAL.lerp(Color.WHITE, swell * 0.5), false, 1.5 + 0.75 * swell, true)


func _process(delta: float) -> void:
	if not _reachable.is_empty():
		_time += delta * 0.5
		queue_redraw()

func move_player(space: Space) -> void:
	var from := player_space
	player_space = space
	_travel(_player_token, from, space)


## Slides a ship along the links instead of jumping.
func _travel(token: Node2D, from: Space, to: Space) -> void:
	var previous: Tween = token.get_meta(&"travel") if token.has_meta(&"travel") else null
	if previous:
		previous.kill()
	if from == null or from == to:
		token.position = to.position
		return
	var path := _astar.get_point_path(from.id, to.id)
	if path.size() < 2:
		path = PackedVector2Array([from.position, to.position])
	var tween := token.create_tween()
	token.set_meta(&"travel", tween)
	var step := clampf(0.7 / (path.size() - 1), 0.09, 0.2)
	for i in range(1, path.size()):
		tween.tween_property(token, "position", path[i], step)


func _send(patrol: Patrol, to: Space) -> void:
	var from := patrol.space
	patrol.space = to
	_travel(patrol, from, to)


## Where a card's destination is on the map, or null.
func find_destination(destination: String) -> Space:
	if destination == "Cimp Patrol":
		return patrols["C"].space
	for space: Space in _spaces.values():
		if space.planet_name == destination:
			return space
	return null


## Travels to a space if it is reachable right now.
func press(space: Space) -> void:
	if space in _reachable:
		space_pressed.emit(space)


func player_token() -> Sprite2D:
	return _player_token


## Hands the "player" role to another ship, without moving anything.
func set_seat(token: Sprite2D, at: Space) -> void:
	_player_token = token
	player_space = at


func spaces() -> Array:
	return _spaces.values()


## Number of moves between two spaces.
func distance(from: Space, to: Space) -> int:
	return maxi(_astar.get_id_path(from.id, to.id).size() - 1, 0)


func maelstrom() -> Space:
	for space: Space in _spaces.values():
		if space.hazard:
			return space
	return player_space


## Spaces within [param steps] moves. Hazards and [param blockers] end the movement.
func reachable(steps: int, blockers: Array) -> Array[Space]:
	var found: Array[Space] = [player_space]
	var frontier: Array[Space] = [player_space]
	for step in steps:
		var next: Array[Space] = []
		for space in frontier:
			if space != player_space and (space.hazard or space in blockers):
				continue
			for id in _astar.get_point_connections(space.id):
				if not _spaces[id] in found:
					found.append(_spaces[id])
					next.append(_spaces[id])
		frontier = next
	return found


func show_moves(spaces: Array[Space]) -> void:
	_reachable = spaces
	_time = 0.0
	queue_redraw()
	for space: Space in _spaces.values():
		space.set_reachable(space in spaces)
	for patrol: Patrol in patrols.values():
		patrol.frame = 1 if patrol.space in spaces else 0


func hide_moves() -> void:
	show_moves([])


## Moves a patrol up to [param steps] spaces towards the player.
func chase(faction: String, steps: int) -> void:
	var patrol := patrols[faction]
	var path := _astar.get_id_path(patrol.space.id, player_space.id)
	_send(patrol, _spaces[path[steps]] if path.size() > steps + 1 else player_space)


## Pushes a patrol to a random space next to the player.
func retreat(patrol: Patrol) -> void:
	var neighbours := _astar.get_point_connections(player_space.id)
	_send(patrol, _spaces[neighbours[randi() % neighbours.size()]])


func promote(patrol: Patrol) -> void:
	patrol.level = mini(patrol.level + 1, Patrol.LEVELS.size() - 1)
	_send(patrol, _home(patrol))


func bring(patrol: Patrol) -> void:
	_send(patrol, player_space)


## [param targets] maps a contact id to true when you hold its bounty card.
func mark_targets(targets: Dictionary) -> void:
	for space: Space in _spaces.values():
		space.mark_targets(targets)


func set_contacts_enabled(enabled: bool, reach := 0) -> void:
	for space: Space in _spaces.values():
		space.set_contacts_enabled(enabled and space.is_planet() and distance(player_space, space) <= reach)


func remove_contact(contact_name: String) -> void:
	for space: Space in _spaces.values():
		space.remove_contact(contact_name)


## Patrols store their home relative to this node.
func _home(patrol: Patrol) -> Space:
	return get_node(patrol.home)
