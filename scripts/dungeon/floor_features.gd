class_name FloorFeatures
extends RefCounted
## Stanze e cose speciali dei dungeon più avanzati (campo "speciali" in dungeons.json). Logica pura.
## - scrigni nascosti: invisibili finché non si usa Odore di tartufo (rivela_oggetti) sul piano;
##   da vicino (2 caselle) luccicano. Ci si cammina sopra e si aprono.
## - stanza segreta: una stanzetta attaccata a una stanza, chiusa da radici grigie che si sciolgono
##   solo con il fuoco (Brace, luce, a 3 caselle). Dentro, uno scrigno migliore. Riflesso dorato
##   (rivela_pianta) la mostra sulla minimappa.
## - fonte di rugiada: una volta per piano rimette in forze la squadra.

## Distanza da cui la Brace scioglie le radici e da cui uno scrigno nascosto luccica.
const BURN_RANGE := 3
const GLINT_RANGE := 2

## casella -> {"nascosto": bool, "segreto": bool, "aperto": bool}
var chests: Dictionary = {}
var secret_rooms: Array[Rect2i] = []
## Caselle con le radici grigie ancora intere.
var roots: Array[Vector2i] = []
var spring := Vector2i(-1, -1)
var spring_used := false
## Odore di tartufo usato su questo piano: gli scrigni nascosti si vedono.
var revealed := false

var _level: DungeonFloor


## config: {"scrigni": quanti nascosti, "stanza_segreta": probabilità, "fonte": probabilità}.
## busy: caselle già occupate (oggetti, nemici, scala) da non usare.
func _init(level: DungeonFloor, seed_value: int, config: Dictionary, busy: Dictionary = {}) -> void:
	_level = level
	if config.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	if rng.randf() < float(config.get("stanza_segreta", 0.0)):
		_add_secret_room(rng)
	var spots := _free_room_cells(busy)
	if rng.randf() < float(config.get("fonte", 0.0)) and not spots.is_empty():
		spring = spots.pop_at(rng.randi_range(0, spots.size() - 1))
	for i in int(config.get("scrigni", 0)):
		if spots.is_empty():
			break
		var c: Vector2i = spots.pop_at(rng.randi_range(0, spots.size() - 1))
		chests[c] = {"nascosto": true, "segreto": false, "aperto": false}


## Caselle libere dentro le stanze (non l'ingresso né la stanza dell'ingresso).
func _free_room_cells(busy: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var start_room := _level.room_at(_level.start)
	for room in _level.rooms:
		if room == start_room or room in secret_rooms:
			continue
		for y in range(room.position.y + 1, room.end.y - 1):
			for x in range(room.position.x + 1, room.end.x - 1):
				var c := Vector2i(x, y)
				if _level.get_tile(c) == DungeonFloor.FLOOR and not busy.has(c) and not chests.has(c):
					cells.append(c)
	return cells


## Prova a scavare una stanzetta 3x3 dietro una parete, collegata da un corridoio corto la cui prima
## casella diventa radici grigie. Tutto ciò che scava deve essere roccia piena, con roccia intorno.
func _add_secret_room(rng: RandomNumberGenerator) -> void:
	var start_room := _level.room_at(_level.start)
	for attempt in 80:
		var room: Rect2i = _level.rooms[rng.randi_range(0, _level.rooms.size() - 1)]
		if room == start_room:
			continue
		var dir: Vector2i = DungeonFloor.DIRECTIONS[rng.randi_range(0, 3)]
		var door: Vector2i
		match dir:
			Vector2i.LEFT:
				door = Vector2i(room.position.x - 1, rng.randi_range(room.position.y + 1, room.end.y - 2))
			Vector2i.RIGHT:
				door = Vector2i(room.end.x, rng.randi_range(room.position.y + 1, room.end.y - 2))
			Vector2i.UP:
				door = Vector2i(rng.randi_range(room.position.x + 1, room.end.x - 2), room.position.y - 1)
			_:
				door = Vector2i(rng.randi_range(room.position.x + 1, room.end.x - 2), room.end.y)
		# dietro la porta, nella stanza, ci deve essere pavimento (non un angolo rosicchiato)
		if not _level.is_walkable(door - dir):
			continue
		var length := rng.randi_range(1, 3)
		var corridor: Array[Vector2i] = []
		for i in length:
			corridor.append(door + dir * i)
		var tip := door + dir * length  # prima casella della stanzetta
		var side := Vector2i(dir.y, dir.x)
		var center := tip + dir
		var secret := Rect2i(center - Vector2i.ONE, Vector2i(3, 3))
		if not _all_rock(secret.grow(1), tip - dir):
			continue
		var ok := true
		for c in corridor:
			if _level.get_tile(c) != DungeonFloor.WALL or _level.is_walkable(c + side) or _level.is_walkable(c - side):
				ok = false
		if not ok:
			continue
		for c in corridor:
			_level.set_tile(c, DungeonFloor.FLOOR)
		_level.carve_rect(secret)
		_level.set_tile(door, DungeonFloor.ROOTS)
		roots.append(door)
		secret_rooms.append(secret)
		_level.rooms.append(secret)
		chests[center] = {"nascosto": false, "segreto": true, "aperto": false}
		return


## Vero se il rettangolo è tutto roccia dentro la mappa (con un margine), tranne `except`.
func _all_rock(area: Rect2i, except: Vector2i) -> bool:
	if area.position.x < 1 or area.position.y < 1 or area.end.x > _level.width - 1 or area.end.y > _level.height - 1:
		return false
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			if c != except and _level.get_tile(c) != DungeonFloor.WALL:
				return false
	return true


## Lo scrigno si vede? (aperto, non nascosto, rivelato, o il giocatore è vicino)
func chest_visible(cell: Vector2i, player: Vector2i) -> bool:
	var chest: Dictionary = chests.get(cell, {})
	if chest.is_empty():
		return false
	if not chest["nascosto"] or chest["aperto"] or revealed:
		return true
	return absi(cell.x - player.x) + absi(cell.y - player.y) <= GLINT_RANGE


func reveal_hidden() -> int:
	revealed = true
	var count := 0
	for c in chests:
		if chests[c]["nascosto"] and not chests[c]["aperto"]:
			count += 1
	return count


## La Brace scioglie le radici grigie vicine. Restituisce quante.
func burn_near(cell: Vector2i) -> int:
	var burned := 0
	for r in roots.duplicate():
		if absi(r.x - cell.x) + absi(r.y - cell.y) <= BURN_RANGE:
			_level.set_tile(r, DungeonFloor.FLOOR)
			roots.erase(r)
			burned += 1
	return burned


func is_roots(cell: Vector2i) -> bool:
	return cell in roots


## Cosa succede camminando su `cell`: {} niente, {"tipo": "scrigno", "segreto": bool}
## o {"tipo": "fonte"}. Lo scrigno si apre e la fonte si esaurisce.
func step_on(cell: Vector2i) -> Dictionary:
	if chests.has(cell) and not chests[cell]["aperto"]:
		chests[cell]["aperto"] = true
		return {"tipo": "scrigno", "segreto": chests[cell]["segreto"]}
	if cell == spring and not spring_used:
		spring_used = true
		return {"tipo": "fonte"}
	return {}


## Il contenuto di uno scrigno (dal campo "scrigno" del dungeon): {"oggetti": {id: n}, "ghiande": n}.
static func chest_loot(dungeon: Dictionary, secret: bool, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var table: Dictionary = dungeon.get("scrigno", {})
	var pool: Array = table.get("oggetti", ["rugiada"])
	var items := {}
	for i in (2 if secret else 1) + (1 if rng.randf() < 0.4 else 0):
		var id := String(pool[rng.randi_range(0, pool.size() - 1)])
		items[id] = int(items.get(id, 0)) + 1
	var acorns := rng.randi_range(int(table.get("ghiande_min", 10)), int(table.get("ghiande_max", 25)))
	if secret:
		acorns *= 2
	return {"oggetti": items, "ghiande": acorns}
