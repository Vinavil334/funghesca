class_name FloorFeatures
extends RefCounted
## Stanze e cose speciali dei dungeon più avanzati (campo "speciali" in dungeons.json). Logica pura.
## - scrigni nascosti: invisibili finché non si usa Odore di tartufo (rivela_oggetti) sul piano;
##   da vicino (2 caselle) luccicano. Ci si cammina sopra e si aprono.
## - stanza segreta: una stanzetta attaccata a una stanza, chiusa da radici grigie che si sciolgono
##   solo con il fuoco (Brace, luce, a 3 caselle). Dentro, uno scrigno migliore. Riflesso dorato
##   (rivela_pianta) la mostra sulla minimappa.
## - fonte di rugiada: una volta per piano rimette in forze la squadra.
## - stanza d'ambra: una stanzetta chiusa da una porta di resina; la chiave d'ambra sta per terra in
##   un'altra stanza del piano. Dentro, lo scrigno d'ambra (oggetti, ghiande e ambra per il villaggio).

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
## Stanza d'ambra: la porta di resina (chiusa finché c'è), la chiave per terra e se la si ha.
var vault := Rect2i()
var resin_door := Vector2i(-1, -1)
var key_cell := Vector2i(-1, -1)
var has_key := false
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
	# la stanza d'ambra usa un generatore a parte: i piani di prima restano come erano
	var vault_rng := RandomNumberGenerator.new()
	vault_rng.seed = hash([seed_value, "ambra"])
	if vault_rng.randf() < float(config.get("stanza_dorata", 0.0)):
		_add_vault(vault_rng, busy)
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
		if room == start_room or room in secret_rooms or room == vault:
			continue
		for y in range(room.position.y + 1, room.end.y - 1):
			for x in range(room.position.x + 1, room.end.x - 1):
				var c := Vector2i(x, y)
				if _level.get_tile(c) == DungeonFloor.FLOOR and not busy.has(c) and not chests.has(c) and c != key_cell:
					cells.append(c)
	return cells


## Prova a scavare una stanzetta 3x3 dietro una parete, collegata da un corridoio corto la cui prima
## casella diventa radici grigie. Tutto ciò che scava deve essere roccia piena, con roccia intorno.
func _add_secret_room(rng: RandomNumberGenerator) -> void:
	var dug := _dig_hidden_room(rng, DungeonFloor.ROOTS)
	if dug.is_empty():
		return
	roots.append(dug["porta"])
	secret_rooms.append(dug["stanza"])
	chests[dug["centro"]] = {"nascosto": false, "segreto": true, "aperto": false}


## La stanza d'ambra: come la stanza segreta, ma la porta è di resina e si apre con la chiave,
## che sta per terra nella stanza più lontana dalla porta (non quella dell'ingresso).
func _add_vault(rng: RandomNumberGenerator, busy: Dictionary) -> void:
	var dug := _dig_hidden_room(rng, DungeonFloor.PROP)
	if dug.is_empty():
		return
	resin_door = dug["porta"]
	vault = dug["stanza"]
	chests[dug["centro"]] = {"nascosto": false, "segreto": true, "aperto": false, "ambra": true}
	var distances := _level.walk_distances(resin_door - dug["verso"])
	var best := -1
	var start_room := _level.room_at(_level.start)
	for room in _level.rooms:
		if room == start_room or room == vault or room in secret_rooms:
			continue
		var c := room.get_center()
		if _level.get_tile(c) != DungeonFloor.FLOOR or busy.has(c) or c == _level.stairs:
			continue
		if int(distances.get(c, -1)) > best:
			best = int(distances[c])
			key_cell = c
	# nessuna stanza adatta per la chiave: la porta resta aperta, lo scrigno si prende lo stesso
	if key_cell == Vector2i(-1, -1):
		_level.set_tile(resin_door, DungeonFloor.FLOOR)
		resin_door = Vector2i(-1, -1)


## Scava una stanzetta 3x3 dietro la parete di una stanza, con un corridoio corto; la prima casella
## del corridoio diventa `door_tile`. Restituisce {"stanza", "porta", "centro", "verso"} o {}.
func _dig_hidden_room(rng: RandomNumberGenerator, door_tile: int) -> Dictionary:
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
		_level.set_tile(door, door_tile)
		_level.rooms.append(secret)
		return {"stanza": secret, "porta": door, "centro": center, "verso": dir}
	return {}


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


## Il Tocco grigio fa marcire tutte le radici secche del piano. Restituisce quante.
func rot_roots() -> int:
	var count := roots.size()
	for r in roots:
		_level.set_tile(r, DungeonFloor.FLOOR)
	roots.clear()
	return count


func is_roots(cell: Vector2i) -> bool:
	return cell in roots


## La porta di resina si apre se si ha la chiave. Vero se si è aperta.
func open_vault(cell: Vector2i) -> bool:
	if cell != resin_door or not has_key:
		return false
	_level.set_tile(resin_door, DungeonFloor.FLOOR)
	resin_door = Vector2i(-1, -1)
	has_key = false
	return true


func is_resin(cell: Vector2i) -> bool:
	return cell == resin_door


## Cosa succede camminando su `cell`: {} niente, {"tipo": "scrigno", "segreto": bool, "ambra": bool},
## {"tipo": "fonte"} o {"tipo": "chiave"}. Lo scrigno si apre, la fonte si esaurisce, la chiave si prende.
func step_on(cell: Vector2i) -> Dictionary:
	if cell == key_cell and not has_key:
		has_key = true
		key_cell = Vector2i(-1, -1)
		return {"tipo": "chiave"}
	if chests.has(cell) and not chests[cell]["aperto"]:
		chests[cell]["aperto"] = true
		return {"tipo": "scrigno", "segreto": chests[cell]["segreto"], "ambra": chests[cell].get("ambra", false)}
	if cell == spring and not spring_used:
		spring_used = true
		return {"tipo": "fonte"}
	return {}


## Il contenuto di uno scrigno (dal campo "scrigno" del dungeon): {"oggetti": {id: n}, "ghiande": n,
## "ambra": n}. Lo scrigno d'ambra ha quanto quello segreto più un po' d'ambra per il villaggio.
static func chest_loot(dungeon: Dictionary, secret: bool, seed_value: int, amber := false) -> Dictionary:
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
	return {"oggetti": items, "ghiande": acorns, "ambra": rng.randi_range(2, 3) if amber else 0}
