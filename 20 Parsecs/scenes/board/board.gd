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
	for space in _reachable:
		var radius := 24.0 if space.is_planet() else 7.0
		draw_circle(space.position, radius, Color(Palette.SIGNAL, 0.18), true, -1.0, true)
		draw_circle(space.position, radius, Palette.SIGNAL, false, 1.5, true)


func move_player(space: Space) -> void:
	player_space = space
	_player_token.position = space.position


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
	patrol.place(_spaces[path[steps]] if path.size() > steps + 1 else player_space)


## Pushes a patrol to a random space next to the player.
func retreat(patrol: Patrol) -> void:
	var neighbours := _astar.get_point_connections(player_space.id)
	patrol.place(_spaces[neighbours[randi() % neighbours.size()]])


func promote(patrol: Patrol) -> void:
	patrol.level = mini(patrol.level + 1, Patrol.LEVELS.size() - 1)
	patrol.place(_home(patrol))


func set_contacts_enabled(enabled: bool) -> void:
	for space: Space in _spaces.values():
		space.set_contacts_enabled(enabled and space == player_space and space.is_planet())


func remove_contact(contact_name: String) -> void:
	for space: Space in _spaces.values():
		space.remove_contact(contact_name)


## Patrols store their home relative to this node.
func _home(patrol: Patrol) -> Space:
	return get_node(patrol.home)
