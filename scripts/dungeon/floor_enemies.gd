class_name FloorEnemies
extends RefCounted
## I nemici di un piano sulla mappa: dove stanno e come si muovono a ogni passo del giocatore.
## Logica pura: la grafica sta in EnemyLayer.

class MapEnemy:
	var kind: String
	var cell: Vector2i
	var facing := Vector2i.LEFT
	## Guardiano (mini-boss o boss): dati da dungeons.json. Vuoto = nemico normale.
	var guardian: Dictionary = {}

	func _init(k: String, c: Vector2i) -> void:
		kind = k
		cell = c

	func is_guardian() -> bool:
		return not guardian.is_empty()


var level: DungeonFloor
var enemies: Array[MapEnemy] = []
var rng := RandomNumberGenerator.new()
## Passi in cui i nemici scappano invece di inseguire (abilità Ardore sulla mappa).
var scared := 0


func _init(floor_level: DungeonFloor, seed_value: int, kinds: Array[String], count: int) -> void:
	level = floor_level
	rng.seed = seed_value
	var start_room := level.room_at(level.start)
	var candidates: Array[Vector2i] = []
	for room in level.rooms:
		if room == start_room:
			continue
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var c := Vector2i(x, y)
				if level.get_tile(c) == DungeonFloor.FLOOR:
					candidates.append(c)
	for i in count:
		if candidates.is_empty():
			break
		var cell: Vector2i = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		enemies.append(MapEnemy.new(kinds[rng.randi_range(0, kinds.size() - 1)], cell))


func at(cell: Vector2i) -> MapEnemy:
	for e in enemies:
		if e.cell == cell:
			return e
	return null


func remove(enemy: MapEnemy) -> void:
	enemies.erase(enemy)


## Mette il guardiano del piano: sulla scala se `sulla_scala`, altrimenti al centro della stanza
## più lontana dall'inizio (che non sia quella della scala). Sta fermo e aspetta.
func place_guardian(info: Dictionary) -> MapEnemy:
	var cell := level.stairs
	if not info.get("sulla_scala", false):
		var best := -1
		var start_room := level.room_at(level.start)
		var stairs_room := level.room_at(level.stairs)
		for room in level.rooms:
			if room == start_room or room == stairs_room:
				continue
			var center := room.position + room.size / 2
			var dist := absi(center.x - level.start.x) + absi(center.y - level.start.y)
			if dist > best and level.get_tile(center) == DungeonFloor.FLOOR:
				best = dist
				cell = center
	var old := at(cell)
	if old != null:
		enemies.erase(old)
	var boss := MapEnemy.new(String(info["nemico"]), cell)
	boss.guardian = info
	enemies.append(boss)
	return boss


## Un turno dei nemici dopo il passo del giocatore. Chi vede il giocatore gli si avvicina,
## gli altri vagano. Restituisce il nemico che lo ha raggiunto (casella accanto), o null.
func take_turn(player: Vector2i, occupied: Array[Vector2i] = []) -> MapEnemy:
	var fleeing := scared > 0
	if fleeing:
		scared -= 1
	var seen := {}
	for c in level.visible_cells(player):
		seen[c] = true
	for e in enemies:
		if e.is_guardian():
			continue  # i guardiani non si muovono: aspettano chi arriva
		var dir := Vector2i.ZERO
		if seen.has(e.cell):
			dir = -_toward(e.cell, player) if fleeing else _toward(e.cell, player)
		elif rng.randf() < 0.5:
			dir = DungeonFloor.DIRECTIONS[rng.randi_range(0, 3)]
		if dir == Vector2i.ZERO:
			continue
		var target := e.cell + dir
		if target != player and not target in occupied and level.get_tile(target) == DungeonFloor.FLOOR and at(target) == null:
			e.cell = target
			if dir.x != 0:
				e.facing = Vector2i(dir.x, 0)
	if fleeing:
		return null
	for e in enemies:
		if _adjacent(e.cell, player):
			return e
	return null


## I nemici normali entro `radius` caselle da `cell`: si uniscono alla battaglia.
## I guardiani no: combattono solo con la loro scorta.
func near(cell: Vector2i, radius: int) -> Array[MapEnemy]:
	var result: Array[MapEnemy] = []
	for e in enemies:
		if not e.is_guardian() and absi(e.cell.x - cell.x) + absi(e.cell.y - cell.y) <= radius:
			result.append(e)
	return result


func _toward(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	var options: Array[Vector2i] = []
	if d.x != 0:
		options.append(Vector2i(signi(d.x), 0))
	if d.y != 0:
		options.append(Vector2i(0, signi(d.y)))
	if absi(d.y) > absi(d.x):
		options.reverse()
	for o in options:
		var t := from + o
		if level.get_tile(t) == DungeonFloor.FLOOR and at(t) == null:
			return o
	return Vector2i.ZERO


func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1
