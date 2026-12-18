class_name FloorEnemies
extends RefCounted
## I nemici di un piano sulla mappa: dove stanno e come si muovono a ogni passo del giocatore.
## Logica pura: la grafica sta in EnemyLayer.
##
## Comportamenti (campo "mappa" dei nemici in combatants.json):
## - insegue: vaga, e se vede la squadra le va incontro (il comportamento di base)
## - pattuglia: fa avanti e indietro tra due punti della sua stanza; insegue solo da vicino (PATROL_SIGHT)
## - agguato: sta fermo e nascosto finché la squadra non arriva a AMBUSH_RANGE caselle, poi salta fuori
## - timido: scappa appena vede la squadra (i nemici rari); dopo RARE_ESCAPE turni si dilegua
## Se la squadra è molto più forte (outclassed), tutti i nemici normali scappano.

class MapEnemy:
	var kind: String
	var cell: Vector2i
	var facing := Vector2i.LEFT
	## Guardiano (mini-boss o boss): dati da dungeons.json. Vuoto = nemico normale.
	var guardian: Dictionary = {}
	var behavior := "insegue"
	## agguato non ancora scoperto: non si disegna
	var hidden := false
	## pattuglia: i due capi del giro e quello verso cui va
	var patrol: Array[Vector2i] = []
	var patrol_index := 1
	## nemico raro (bottino speciale)
	var rare := false
	## turni prima che il nemico raro si dilegui (-1 = non ha ancora visto la squadra)
	var escape_in := -1
	## turni in cui mostrare il "!" (appena scoperto)
	var alert := 0
	## sta nella tana: nascosto finché la squadra non entra nella stanza
	var in_lair := false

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
## La squadra è molto più forte dei nemici del piano: scappano tutti (non i guardiani).
var outclassed := false
## Cosa è successo nell'ultimo turno: [{tipo: "agguato" | "raro_visto" | "fuga_rara" | "tana", nemico: MapEnemy}]
var events: Array[Dictionary] = []
## La tana del piano (Rect2i vuoto se non c'è): una stanza piena di nemici nascosti e di oggetti.
## Quando la squadra ci entra saltano fuori tutti insieme.
var lair := Rect2i()
var lair_awake := false
## Passi in cui i nemici sanno dove sta la squadra e la vengono a cercare (il fungo urlatore).
var alarm := 0

const PATROL_SIGHT := 4
const AMBUSH_RANGE := 2
const RARE_ESCAPE := 14


func _init(floor_level: DungeonFloor, seed_value: int, kinds: Array[String], count: int, behaviors: Dictionary = {}) -> void:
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
	# i comportamenti usano un generatore a parte: i nemici restano dove sarebbero stati comunque
	var side := RandomNumberGenerator.new()
	side.seed = hash([seed_value, "comportamenti"])
	for e in enemies:
		set_behavior(e, String(behaviors.get(e.kind, "insegue")), side)


func set_behavior(e: MapEnemy, behavior: String, side: RandomNumberGenerator) -> void:
	e.behavior = behavior
	if behavior == "agguato":
		e.hidden = true
	elif behavior == "pattuglia":
		# l'altro capo del giro: una casella della stessa stanza ad almeno 3 passi
		var room := level.room_at(e.cell)
		var far: Array[Vector2i] = []
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var c := Vector2i(x, y)
				if level.get_tile(c) == DungeonFloor.FLOOR and absi(c.x - e.cell.x) + absi(c.y - e.cell.y) >= 3:
					far.append(c)
		if far.is_empty():
			e.behavior = "insegue"
		else:
			e.patrol = [e.cell, far[side.randi_range(0, far.size() - 1)]]


## Forse mette un nemico raro (timido, con bottino) in una stanza lontana dall'inizio.
## Restituisce il nemico, o null se questa volta non c'è.
func add_rare(kind: String, chance: float, seed_value: int) -> MapEnemy:
	var side := RandomNumberGenerator.new()
	side.seed = seed_value
	if kind == "" or side.randf() >= chance:
		return null
	var start_room := level.room_at(level.start)
	var options: Array[Vector2i] = []
	for room in level.rooms:
		if room == start_room:
			continue
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var c := Vector2i(x, y)
				if level.get_tile(c) == DungeonFloor.FLOOR and at(c) == null and c != level.stairs:
					options.append(c)
	if options.is_empty():
		return null
	var e := MapEnemy.new(kind, options[side.randi_range(0, options.size() - 1)])
	e.behavior = "timido"
	e.rare = true
	enemies.append(e)
	return e


## Forse fa di una stanza la tana: `count` nemici nascosti, mai nella stanza dell'ingresso, della
## scala o di un guardiano. Restituisce la stanza, o Rect2i vuoto se questa volta non c'è.
func add_lair(kinds: Array[String], count: int, chance: float, seed_value: int) -> Rect2i:
	var side := RandomNumberGenerator.new()
	side.seed = seed_value
	if kinds.is_empty() or count <= 0 or side.randf() >= chance:
		return Rect2i()
	var options: Array[Rect2i] = []
	for room in level.rooms:
		if room.has_point(level.start) or room.has_point(level.stairs) or room.get_area() < 20:
			continue
		var guarded := false
		for e in enemies:
			if e.is_guardian() and room.has_point(e.cell):
				guarded = true
		if not guarded:
			options.append(room)
	if options.is_empty():
		return Rect2i()
	lair = options[side.randi_range(0, options.size() - 1)]
	var cells: Array[Vector2i] = []
	for y in range(lair.position.y + 1, lair.end.y - 1):
		for x in range(lair.position.x + 1, lair.end.x - 1):
			var c := Vector2i(x, y)
			if level.get_tile(c) == DungeonFloor.FLOOR and at(c) == null:
				cells.append(c)
	for i in count:
		if cells.is_empty():
			break
		var e := MapEnemy.new(kinds[side.randi_range(0, kinds.size() - 1)], cells.pop_at(side.randi_range(0, cells.size() - 1)))
		e.hidden = true
		e.in_lair = true
		enemies.append(e)
	return lair


## Nemici in più (il brulichio): come quelli del piano, nelle stanze lontane dall'ingresso, mai su
## una casella di `avoid`. Restituisce quanti ne ha messi.
func add_more(kinds: Array[String], count: int, seed_value: int, behaviors: Dictionary, avoid: Dictionary) -> int:
	var side := RandomNumberGenerator.new()
	side.seed = seed_value
	var start_room := level.room_at(level.start)
	var options: Array[Vector2i] = []
	for room in level.rooms:
		if room == start_room or room == lair:
			continue
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var c := Vector2i(x, y)
				if level.get_tile(c) == DungeonFloor.FLOOR and at(c) == null and not avoid.has(c):
					options.append(c)
	var added := 0
	for i in count:
		if options.is_empty() or kinds.is_empty():
			break
		var e := MapEnemy.new(kinds[side.randi_range(0, kinds.size() - 1)], options.pop_at(side.randi_range(0, options.size() - 1)))
		enemies.append(e)
		set_behavior(e, String(behaviors.get(e.kind, "insegue")), side)
		added += 1
	return added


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


## Un turno dei nemici dopo il passo del giocatore. Ognuno si muove secondo il suo comportamento.
## Restituisce il nemico che ha raggiunto la squadra (casella accanto), o null.
## I nemici che scappano non attaccano: si prendono solo andandogli addosso.
func take_turn(player: Vector2i, occupied: Array[Vector2i] = [], skip: Array = []) -> MapEnemy:
	events.clear()
	var fleeing_all := scared > 0
	if fleeing_all:
		scared -= 1
	var seen := {}
	for c in level.visible_cells(player):
		seen[c] = true
	# allarme: tutti sanno da che parte andare (la strada più corta verso la squadra)
	var hunt := {}
	if alarm > 0:
		alarm -= 1
		hunt = level.walk_distances(player)
	if lair.has_area() and not lair_awake and lair.has_point(player):
		lair_awake = true
		for e in enemies:
			if e.in_lair and e.hidden:
				e.hidden = false
				e.alert = 2
				if events.is_empty():
					events.append({"tipo": "tana", "nemico": e})
	var calm: Array[MapEnemy] = []
	for e in enemies.duplicate():
		if e.is_guardian() or e in skip:
			continue  # i guardiani non si muovono: aspettano chi arriva (`skip`: chi si muove da sé)
		if e.alert > 0:
			e.alert -= 1
		var sees := seen.has(e.cell)
		var dist := absi(e.cell.x - player.x) + absi(e.cell.y - player.y)
		var flees: bool = fleeing_all or (outclassed and not e.rare) or e.behavior == "timido"
		var dir := Vector2i.ZERO
		if e.rare and sees and e.escape_in < 0:
			e.escape_in = RARE_ESCAPE
			e.alert = 2
			events.append({"tipo": "raro_visto", "nemico": e})
		if e.rare and e.escape_in >= 0:
			e.escape_in -= 1
			if e.escape_in <= 0:
				enemies.erase(e)
				events.append({"tipo": "fuga_rara", "nemico": e})
				continue
		if e.hidden:
			if sees and dist <= AMBUSH_RANGE and not e.in_lair:
				e.hidden = false
				e.alert = 2
				events.append({"tipo": "agguato", "nemico": e})
				# appena scoperto salta verso la squadra
				dir = _toward(e.cell, player)
			else:
				calm.append(e)
				continue
		elif flees:
			if sees:
				dir = _away(e.cell, player)
			elif rng.randf() < 0.5:
				dir = DungeonFloor.DIRECTIONS[rng.randi_range(0, 3)]
		elif not hunt.is_empty() and not e.rare:
			dir = _downhill(e.cell, hunt)
		elif e.behavior == "pattuglia" and not (sees and dist <= PATROL_SIGHT):
			var goal: Vector2i = e.patrol[e.patrol_index]
			if e.cell == goal:
				e.patrol_index = 1 - e.patrol_index
				goal = e.patrol[e.patrol_index]
			dir = _toward(e.cell, goal)
		elif sees:
			dir = _toward(e.cell, player)
		elif rng.randf() < 0.5:
			dir = DungeonFloor.DIRECTIONS[rng.randi_range(0, 3)]
		if flees:
			calm.append(e)
		if dir == Vector2i.ZERO:
			continue
		var target: Vector2i = e.cell + dir
		if target != player and not target in occupied and level.get_tile(target) == DungeonFloor.FLOOR and at(target) == null:
			e.cell = target
			if dir.x != 0:
				e.facing = Vector2i(dir.x, 0)
	for e in enemies:
		if not e in calm and _adjacent(e.cell, player):
			return e
	return null


## Il passo libero che scende di più nella mappa delle distanze `walk` (verso la squadra), o nessuno.
func _downhill(at_cell: Vector2i, walk: Dictionary) -> Vector2i:
	var best := Vector2i.ZERO
	var best_dist := int(walk.get(at_cell, 1 << 20))
	for d in DungeonFloor.DIRECTIONS:
		var t: Vector2i = at_cell + d
		if level.get_tile(t) != DungeonFloor.FLOOR or at(t) != null or not walk.has(t):
			continue
		if int(walk[t]) < best_dist:
			best_dist = int(walk[t])
			best = d
	return best


## Il passo che allontana di più da `from` (fra quelli liberi), o nessuno.
func _away(at_cell: Vector2i, from: Vector2i) -> Vector2i:
	var best := Vector2i.ZERO
	var best_dist := absi(at_cell.x - from.x) + absi(at_cell.y - from.y)
	for d in DungeonFloor.DIRECTIONS:
		var t: Vector2i = at_cell + d
		if level.get_tile(t) != DungeonFloor.FLOOR or at(t) != null:
			continue
		var dist := absi(t.x - from.x) + absi(t.y - from.y)
		if dist > best_dist:
			best_dist = dist
			best = d
	return best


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
