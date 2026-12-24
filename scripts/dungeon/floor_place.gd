class_name FloorPlace
extends RefCounted
## Il luogo di un piano (logica pura): una cosa che si incontra solo in quel dungeon e che ha le sue
## regole. Lo sceglie il campo "luogo" dei "piani_propri" di dungeons.json, le battute stanno in
## "luoghi" di eventi.json; cosa succede alla squadra lo fa PlaceEffects.
## Alcune cose si calpestano (step_on), altre sbarrano la casella e si urtano (bump): la prima volta
## qualcuno spiega cosa sono, la seconda succede, così non capita niente per sbaglio.
## - mucchi: mucchi di foglie da frugare: ghiande, un oggetto o qualcuno che ci dormiva
## - soffioni: a soffiarci si vede dall'alto il piano lì attorno
## - dispensa: la scorta delle formiche, una cosa a testa; alla seconda arrivano
## - lucine: lucciole smarrite, ognuna allarga la luce della squadra
## - barchetta: una foglia che porta subito al piano dopo (si urta)
## - spaventapasseri: girato, fa scappare i nemici per un po' (si urta)
## - fuoco_fatuo: scappa davanti alla squadra e porta a uno scrigno
## - gallerie: due buche collegate, una sbuca in una stanzetta senza porte con uno scrigno
## - nido: la Ghiandaia scambia un oggetto comune con uno buono (si urta)
## - ghiaccio: una pozza gelata dove si scivola fino in fondo
## - dormiente: un fungo legato dai lacci; liberarlo costa linfa, e lui ricambia (si urta)

const NOWHERE := Vector2i(-1, -1)
const KINDS: Array[String] = ["mucchi", "soffioni", "dispensa", "lucine", "barchetta", "spaventapasseri",
		"fuoco_fatuo", "gallerie", "nido", "ghiaccio", "dormiente"]
## Quelli che sbarrano la casella: si urtano.
const BLOCKING: Array[String] = ["barchetta", "spaventapasseri", "nido", "dormiente"]
## Quante cose ci sono di ogni luogo (le altre: una).
const COUNTS := {"mucchi": 5, "soffioni": 3, "dispensa": 4, "lucine": 3, "dormiente": 2}
## Quanto vede dall'alto chi soffia un soffione.
const SEED_VIEW := 12
## Per quanti passi i nemici scappano dallo spaventapasseri, e cercano chi ha svuotato la dispensa.
const SCARE_STEPS := 40
const THEFT_STEPS := 24
## Quanta linfa costa slegare un dormiente.
const UNTIE_COST := 0.15
## Il fuoco fatuo resta sempre qualche passo avanti.
const WISP_LEAD := 4

var kind := ""
## casella -> usata? Le cose del luogo (non il ghiaccio, che sta in `ice`).
var things := {}
var ice := {}
## Fuoco fatuo: la strada fino allo scrigno e a che punto è (-1 = non c'è o è arrivato).
var path: Array[Vector2i] = []
var path_index := -1
## Dispensa: quante cose sono già state prese, e cosa c'è su ogni casella.
var taken := 0
var goods := {}
## Nido: cosa vuole e cosa lascia.
var wants := ""
var gives := ""

var _level: DungeonFloor
var _seed := 0
var _met := {}


## `busy`: caselle già occupate, a cui si aggiungono quelle del luogo; `skip`: stanze da lasciar
## stare (la tana, la stanza d'ambra). Se non c'è posto il luogo non c'è (kind vuoto).
func _init(level: DungeonFloor, seed_value: int, which: String, dungeon: Dictionary = {}, features: FloorFeatures = null,
		busy: Dictionary = {}, skip: Array[Rect2i] = []) -> void:
	_level = level
	_seed = seed_value
	if not which in KINDS:
		return
	kind = which
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	match kind:
		"dispensa":
			_fill_pantry(rng, dungeon, busy, skip)
		"fuoco_fatuo":
			_light_wisp(features, busy, skip)
		"gallerie":
			_dig_tunnels(rng, features, busy, skip)
		"ghiaccio":
			_freeze(busy, skip)
		_:
			_scatter(rng, int(COUNTS.get(kind, 1)), busy, skip)
	if kind == "nido":
		_choose_swap(rng, dungeon)
	if things.is_empty() and ice.is_empty() and path.is_empty():
		kind = ""
		return
	for c in things:
		busy[c] = true
		if kind in BLOCKING:
			level.set_tile(c, DungeonFloor.PROP)
	for c in ice:
		busy[c] = true


func has_thing(cell: Vector2i) -> bool:
	return things.has(cell)


## La casella è occupata da qualcosa che si urta?
func is_blocking(cell: Vector2i) -> bool:
	return things.has(cell) and _level.get_tile(cell) == DungeonFloor.PROP


## Dov'è adesso il fuoco fatuo (NOWHERE se non c'è).
func wisp() -> Vector2i:
	return path[path_index] if path_index >= 0 else NOWHERE


## Il capo arriva su `cell`. Restituisce cosa succede: {"tipo": luogo, ...} o {} se niente.
## mucchi: "trovato" = nemico | ghiande | oggetto. dispensa: "oggetto", "furto" (non è la prima).
## lucine: "tutte". gallerie: "verso". fuoco_fatuo: "scrigno" = dove si è fermato.
func step_on(cell: Vector2i) -> Dictionary:
	if kind == "fuoco_fatuo":
		return _lead_on(cell)
	if not things.has(cell) or things[cell] or kind in BLOCKING:
		return {}
	if kind == "gallerie":
		for other in things:
			if other != cell:
				return {"tipo": kind, "verso": other}
		return {}
	things[cell] = true
	var event := {"tipo": kind}
	match kind:
		"mucchi":
			var roll := absi(hash([_seed, cell, "mucchio"])) % 100
			event["trovato"] = "nemico" if roll < 30 else ("ghiande" if roll < 65 else "oggetto")
		"dispensa":
			taken += 1
			event["oggetto"] = goods[cell]
			event["furto"] = taken > 1
			# le formiche accorrono una volta: il resto della scorta lo portano via
			if taken > 1:
				for c in things:
					things[c] = true
		"lucine":
			event["tutte"] = not false in things.values()
	return event


## Si va addosso a `cell`. La prima volta {"fase": "spiega"}, la seconda {"fase": "fatto"} e la cosa
## è usata; {} se non c'è niente o è già usata. `ready` falso: la seconda volta non basta ancora
## (manca l'oggetto da scambiare, c'è uno scontro): {"fase": "manca"}.
func bump(cell: Vector2i, ready := true) -> Dictionary:
	if not is_blocking(cell) or things[cell]:
		return {}
	if not _met.has(cell):
		_met[cell] = true
		return {"tipo": kind, "fase": "spiega"}
	if not ready:
		return {"tipo": kind, "fase": "manca"}
	things[cell] = true
	if kind == "dormiente":
		# se ne va a casa: la casella torna libera
		_level.set_tile(cell, DungeonFloor.FLOOR)
	return {"tipo": kind, "fase": "fatto"}


## Sul ghiaccio si continua nella stessa direzione finché c'è ghiaccio e la strada è libera.
func slides(cell: Vector2i, dir: Vector2i) -> bool:
	return ice.has(cell) and _level.is_walkable(cell + dir)


## Le caselle che si vedono dall'alto soffiando un soffione su `cell`.
func seen_from_above(cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(cell.y - SEED_VIEW, cell.y + SEED_VIEW + 1):
		for x in range(cell.x - SEED_VIEW, cell.x + SEED_VIEW + 1):
			var c := Vector2i(x, y)
			if _level.in_bounds(c) and Vector2(c - cell).length() <= SEED_VIEW:
				cells.append(c)
	return cells


## Caselle dentro le stanze (mai lungo il bordo, dove arrivano i corridoi, né al centro, dove
## vanno le cose delle missioni), lontane dall'ingresso e libere.
func _spots(busy: Dictionary, skip: Array[Rect2i]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for room in _rooms(skip):
		for y in range(room.position.y + 1, room.end.y - 1):
			for x in range(room.position.x + 1, room.end.x - 1):
				var c := Vector2i(x, y)
				if c != room.get_center() and _free(c, busy) and not _level.cuts_way(c):
					cells.append(c)
	return cells


func _rooms(skip: Array[Rect2i]) -> Array[Rect2i]:
	var walk := _level.walk_distances(_level.start)
	return _level.rooms.filter(func(r: Rect2i) -> bool:
		return not r.has_point(_level.start) and not r in skip and walk.has(r.get_center()))


func _free(c: Vector2i, busy: Dictionary) -> bool:
	return _level.get_tile(c) == DungeonFloor.FLOOR and not busy.has(c)


func _scatter(rng: RandomNumberGenerator, count: int, busy: Dictionary, skip: Array[Rect2i]) -> void:
	var spots := _spots(busy, skip)
	while things.size() < count and not spots.is_empty():
		var c: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
		things[c] = false
		# una per stanza finché si può; mai due accanto
		var room := _level.room_at(c)
		var elsewhere := spots.filter(func(s: Vector2i) -> bool: return not room.has_point(s))
		spots = elsewhere if not elsewhere.is_empty() else spots.filter(
				func(s: Vector2i) -> bool: return absi(s.x - c.x) + absi(s.y - c.y) > 2)


## La scorta sta tutta in una stanza, in fila.
func _fill_pantry(rng: RandomNumberGenerator, dungeon: Dictionary, busy: Dictionary, skip: Array[Rect2i]) -> void:
	var count: int = COUNTS["dispensa"]
	var spots := _spots(busy, skip)
	var pool: Array = dungeon.get("scrigno", {}).get("oggetti", ["rugiada"])
	for i in spots.size():
		var first: Vector2i = spots[(i + absi(_seed)) % spots.size()]
		var row: Array[Vector2i] = []
		for k in count:
			var c := first + Vector2i(k, 0)
			if c in spots:
				row.append(c)
		if row.size() < 3:
			continue
		for c in row:
			things[c] = false
			goods[c] = String(pool[rng.randi_range(0, pool.size() - 1)])
		return


## Il fuoco fatuo aspetta poco lontano dall'ingresso e va fino alla stanza più lontana, dove
## c'è uno scrigno nascosto.
func _light_wisp(features: FloorFeatures, busy: Dictionary, skip: Array[Rect2i]) -> void:
	var from_start := _level.walk_distances(_level.start)
	var goal := NOWHERE
	for c in _spots(busy, skip):
		if goal == NOWHERE or int(from_start[c]) > int(from_start[goal]):
			goal = c
	if goal == NOWHERE or features == null or int(from_start[goal]) <= WISP_LEAD * 2:
		return
	var walk := _level.walk_distances(goal)
	var here := _level.start
	path.append(here)
	while here != goal:
		for d in DungeonFloor.DIRECTIONS:
			if int(walk.get(here + d, 1 << 20)) < int(walk[here]):
				here += d
				break
		path.append(here)
	path_index = WISP_LEAD
	features.chests[goal] = {"nascosto": true, "segreto": true, "aperto": false}
	busy[goal] = true


func _lead_on(cell: Vector2i) -> Dictionary:
	if path_index < 0:
		return {}
	while path_index < path.size() - 1 and _far(path[path_index], cell) < WISP_LEAD:
		path_index += 1
	if path_index == path.size() - 1 and _far(path[path_index], cell) < WISP_LEAD:
		var goal := path[path_index]
		path_index = -1
		return {"tipo": kind, "scrigno": goal}
	return {}


## Una buca in una stanza, l'altra in una stanzetta scavata nella roccia, senza porte, con lo scrigno.
## Se non c'è posto per la stanzetta le buche uniscono due stanze lontane.
func _dig_tunnels(rng: RandomNumberGenerator, features: FloorFeatures, busy: Dictionary, skip: Array[Rect2i]) -> void:
	var dug := features.dig_hidden_room(rng, DungeonFloor.WALL) if features != null else {}
	var spots := _spots(busy, skip)
	if spots.is_empty():
		return
	var first: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
	if not dug.is_empty():
		var hidden: Rect2i = dug["stanza"]
		# il corridoio torna roccia: si entra solo dalla buca
		var c: Vector2i = dug["porta"]
		while not hidden.has_point(c):
			_level.set_tile(c, DungeonFloor.WALL)
			c += dug["verso"]
		for y in range(hidden.position.y, hidden.end.y):
			for x in range(hidden.position.x, hidden.end.x):
				busy[Vector2i(x, y)] = true
		features.chests[dug["centro"]] = {"nascosto": false, "segreto": true, "aperto": false}
		things[first] = false
		things[hidden.position] = false
		return
	var walk := _level.walk_distances(first)
	var other := first
	for c in spots:
		if int(walk.get(c, 0)) > int(walk[other]):
			other = c
	if other != first:
		things[first] = false
		things[other] = false


## La stanza più grande diventa una pozza gelata: tutto il pavimento tranne il bordo, così dal
## ghiaccio si arriva sempre a qualcosa di fermo.
func _freeze(busy: Dictionary, skip: Array[Rect2i]) -> void:
	var best := Rect2i()
	for room in _rooms(skip):
		if room.get_area() > best.get_area() and mini(room.size.x, room.size.y) >= 5:
			best = room
	var inner := best.grow(-1)
	for y in range(inner.position.y, inner.end.y):
		for x in range(inner.position.x, inner.end.x):
			if _free(Vector2i(x, y), busy):
				ice[Vector2i(x, y)] = true


## Vuole una cosa comune del dungeon, lascia una di quelle che si trovano di rado.
func _choose_swap(rng: RandomNumberGenerator, dungeon: Dictionary) -> void:
	var common := ["rugiada", "linfa_dolce", "seme_scoppiettante"].filter(
			func(id: String) -> bool: return id in dungeon.get("oggetti", []))
	wants = String(common[rng.randi_range(0, common.size() - 1)]) if not common.is_empty() else "rugiada"
	gives = ["castagna_calda", "tisana_di_tiglio"][rng.randi_range(0, 1)]


static func _far(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
