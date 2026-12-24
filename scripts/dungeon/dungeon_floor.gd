class_name DungeonFloor
extends RefCounted
## Un piano di dungeon: la griglia delle caselle più ingresso, scala e stanze.

const WALL := 0
const FLOOR := 1
const STAIRS := 2
## Radici grigie: sbarrano il passaggio finché il fuoco non le scioglie (FloorFeatures).
const ROOTS := 3
## Qualcosa che sbarra la casella ma non è muro: la porta di resina della stanza d'ambra, il posto
## di Spugnola. Si disegna come pavimento, con sopra la sua cosa.
const PROP := 4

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
## Quante caselle si vedono al buio (2, 3 con le Lanterne di lucciole del villaggio).
var dark_radius := 2


## origine -> distanze a piedi (vedi walk_distances)
var _walk_cache: Dictionary = {}
## (a, b) -> linea libera (vedi line_clear)
var _line_cache: Dictionary = {}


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
		_walk_cache.clear()
		_line_cache.clear()


func is_walkable(cell: Vector2i) -> bool:
	var t := get_tile(cell)
	return t != WALL and t != ROOTS and t != PROP


## Vero se mettendo qualcosa su `cell` si chiuderebbe un passaggio: le caselle attorno resterebbero
## collegate solo passando da lì (si guarda il giro delle otto vicine).
func cuts_way(cell: Vector2i) -> bool:
	const RING: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
			Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var pieces := 0
	for i in range(0, 8, 2):
		# un lato libero comincia un pezzo nuovo se non si raccorda al lato libero precedente
		if is_walkable(cell + RING[i]) and not (is_walkable(cell + RING[(i + 7) % 8]) and is_walkable(cell + RING[(i + 6) % 8])):
			pieces += 1
	return pieces > 1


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


## Distanza a piedi (in passi) da `origin` a ogni casella raggiungibile. Il risultato si tiene da
## parte finché le pareti non cambiano (set_tile): non va modificato.
func walk_distances(origin: Vector2i) -> Dictionary:
	if _walk_cache.has(origin):
		return _walk_cache[origin]
	if _walk_cache.size() > 256:
		_walk_cache.clear()
		_line_cache.clear()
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
	_walk_cache[origin] = distances
	return distances


func walkable_count() -> int:
	var count := 0
	for t in tiles:
		if t != WALL and t != ROOTS and t != PROP:
			count += 1
	return count


## La stanza che contiene `cell`, oppure Rect2i vuoto se la casella è in un corridoio.
func room_at(cell: Vector2i) -> Rect2i:
	for room in rooms:
		if room.has_point(cell):
			return room
	return Rect2i()


## Quanto lontano si vede in una stanza e in corridoio (in caselle, dietro le pareti no).
const SIGHT_ROOM := 8
const SIGHT_CORRIDOR := 4


## Le caselle che il giocatore vede da `cell`: tutta la stanza con le sue pareti, più quello che si
## vede in linea d'aria (SIGHT_ROOM caselle da una stanza, SIGHT_CORRIDOR da un corridoio: muri e
## colonne coprono), così si vedono anche le stanze irregolari e chi arriva dai corridoi.
## Al buio solo un quadrato di raggio `corridor_radius` (di base `dark_radius`).
func visible_cells(cell: Vector2i, corridor_radius: int = -1) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if corridor_radius < 0:
		corridor_radius = dark_radius
	if dark:
		for y in range(cell.y - corridor_radius, cell.y + corridor_radius + 1):
			for x in range(cell.x - corridor_radius, cell.x + corridor_radius + 1):
				if in_bounds(Vector2i(x, y)):
					cells.append(Vector2i(x, y))
		return cells
	var seen := {}
	var area := room_at(cell)
	if area.has_area():
		var grown := area.grow(1)
		for y in range(grown.position.y, grown.end.y):
			for x in range(grown.position.x, grown.end.x):
				seen[Vector2i(x, y)] = true
	var r := SIGHT_ROOM if area.has_area() else SIGHT_CORRIDOR
	for y in range(cell.y - r, cell.y + r + 1):
		for x in range(cell.x - r, cell.x + r + 1):
			var c := Vector2i(x, y)
			if seen.has(c) or not in_bounds(c):
				continue
			var dx := x - cell.x
			var dy := y - cell.y
			if dx * dx + dy * dy <= r * r + r and line_clear(cell, c):
				seen[c] = true
	for c in seen:
		if in_bounds(c):
			cells.append(c)
	return cells


## Vero se tra due caselle non c'è niente che copre (pareti, colonne): si campiona la linea che le
## unisce, in entrambi i versi, così è simmetrica. Le due caselle stesse non contano.
func line_clear(a: Vector2i, b: Vector2i) -> bool:
	if a == b:
		return true
	var key := Vector4i(a.x, a.y, b.x, b.y)
	if _line_cache.has(key):
		return _line_cache[key]
	if _line_cache.size() > 50000:
		_line_cache.clear()
	var clear := _line_clear(a, b)
	_line_cache[key] = clear
	return clear


func _line_clear(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 3
	for i in range(1, steps):
		var t := float(i) / steps
		var p := Vector2(a).lerp(Vector2(b), t)
		var c1 := Vector2i(roundi(p.x - 0.001), roundi(p.y - 0.001))
		var c2 := Vector2i(roundi(p.x + 0.001), roundi(p.y + 0.001))
		if c1 != a and c1 != b and not is_walkable(c1) and c2 != a and c2 != b and not is_walkable(c2):
			return false
	return true


## Segna come esplorate le caselle visibili da `cell`. Restituisce quante sono nuove.
func reveal_from(cell: Vector2i) -> int:
	var added := 0
	for c in visible_cells(cell):
		var i := c.y * width + c.x
		if explored[i] == 0:
			explored[i] = 1
			added += 1
	return added


func explore(cell: Vector2i) -> void:
	if in_bounds(cell):
		explored[cell.y * width + cell.x] = 1


func is_explored(cell: Vector2i) -> bool:
	return in_bounds(cell) and explored[cell.y * width + cell.x] == 1
