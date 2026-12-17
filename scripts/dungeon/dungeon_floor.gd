class_name DungeonFloor
extends RefCounted
## Un piano di dungeon: la griglia delle caselle più ingresso, scala e stanze.

const WALL := 0
const FLOOR := 1
const STAIRS := 2
## Radici grigie: sbarrano il passaggio finché il fuoco non le scioglie (FloorFeatures).
const ROOTS := 3

const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var width: int
var height: int
var tiles: PackedByteArray
## 1 = casella già vista dal giocatore (serve alla minimappa).
var explored: PackedByteArray
var rooms: Array[Rect2i] = []
var start := Vector2i.ZERO
var stairs := Vector2i.ZERO
## Schema con cui è stato generato (classico, anello, crocevia, salone; vuoto se fatto a mano).
var layout := ""
## Piano buio (Grotta delle lucciole): anche nelle stanze si vede solo vicino a sé.
var dark := false


func _init(w: int, h: int) -> void:
	width = w
	height = h
	tiles = PackedByteArray()
	tiles.resize(w * h)
	tiles.fill(WALL)
	explored = PackedByteArray()
	explored.resize(w * h)
	explored.fill(0)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func get_tile(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return WALL
	return tiles[cell.y * width + cell.x]


func set_tile(cell: Vector2i, value: int) -> void:
	if in_bounds(cell):
		tiles[cell.y * width + cell.x] = value


func is_walkable(cell: Vector2i) -> bool:
	var t := get_tile(cell)
	return t != WALL and t != ROOTS


func carve_rect(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			set_tile(Vector2i(x, y), FLOOR)


func carve_h(x1: int, x2: int, y: int) -> void:
	for x in range(mini(x1, x2), maxi(x1, x2) + 1):
		set_tile(Vector2i(x, y), FLOOR)


func carve_v(y1: int, y2: int, x: int) -> void:
	for y in range(mini(y1, y2), maxi(y1, y2) + 1):
		set_tile(Vector2i(x, y), FLOOR)


## Distanza a piedi (in passi) da `origin` a ogni casella raggiungibile.
func walk_distances(origin: Vector2i) -> Dictionary:
	var distances := {origin: 0}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for dir in DIRECTIONS:
			var next := cell + dir
			if is_walkable(next) and not distances.has(next):
				distances[next] = distances[cell] + 1
				queue.append(next)
	return distances


func walkable_count() -> int:
	var count := 0
	for t in tiles:
		if t != WALL and t != ROOTS:
			count += 1
	return count


## La stanza che contiene `cell`, oppure Rect2i vuoto se la casella è in un corridoio.
func room_at(cell: Vector2i) -> Rect2i:
	for room in rooms:
		if room.has_point(cell):
			return room
	return Rect2i()


## Le caselle che il giocatore vede da `cell`: tutta la stanza con le sue pareti,
## oppure, in corridoio, un raggio di `corridor_radius` caselle.
func visible_cells(cell: Vector2i, corridor_radius: int = 2) -> Array[Vector2i]:
	var area := room_at(cell)
	if area.has_area() and not dark:
		area = area.grow(1)
	else:
		area = Rect2i(cell - Vector2i(corridor_radius, corridor_radius), Vector2i.ONE * (corridor_radius * 2 + 1))
	var cells: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			if in_bounds(c):
				cells.append(c)
	return cells


## Segna come esplorate le caselle visibili da `cell`. Restituisce quante sono nuove.
func reveal_from(cell: Vector2i) -> int:
	var added := 0
	for c in visible_cells(cell):
		var i := c.y * width + c.x
		if explored[i] == 0:
			explored[i] = 1
			added += 1
	return added


func is_explored(cell: Vector2i) -> bool:
	return in_bounds(cell) and explored[cell.y * width + cell.x] == 1
