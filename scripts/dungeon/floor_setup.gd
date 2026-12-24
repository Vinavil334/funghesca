class_name FloorSetup
extends RefCounted
## Prepara un piano di una spedizione (logica pura): la pianta, i nemici, il guardiano, gli oggetti,
## le cose speciali e gli eventi, tutto dal seme del piano. Lo usano il gioco (DungeonRun) e il
## simulatore del bilanciamento, così giocano gli stessi piani.

## Con la squadra così tanti livelli sopra i nemici del piano, i nemici scappano.
const OUTCLASS_LEVELS := 6

var level: DungeonFloor
## Il piano disegnato a mano, se questo lo è.
var special: SpecialFloor
var foes: FloorEnemies
var loot: FloorItems
var features: FloorFeatures
var events: FloorEvents
## Il luogo di questo piano (kind vuoto se non ne ha uno).
var place: FloorPlace
## Quello che il piano ha di suo ({} se è come gli altri): Progression.own_floor.
var own := {}
## I dati del guardiano di questo piano ({} se non c'è) e dove sta sulla mappa.
var guardian := {}
var boss: FloorEnemies.MapEnemy
var enemy_level := 1
## Esperienza del piano (il brulichio la aumenta).
var xp_bonus := 1.0
## Piano gelido (campo "freddo"), se non c'è un raggio di sole a scaldarlo.
var cold := false

var _dungeon: Dictionary
var _seed := 0
var _last := false
var _kinds: Array[String] = []
var _behaviors := {}
var _item_ids: Array[String] = []


## `generator` si può riusare da un piano all'altro; `party_level` è il livello medio della squadra;
## `targets` le missioni con qualcosa da trovare qui (Missions.floor_targets).
func _init(generator: DungeonGenerator, dungeon: Dictionary, number: int, seed_value: int, party_level: int, targets: Array = []) -> void:
	_dungeon = dungeon
	_seed = seed_value
	_last = number >= int(dungeon["piani"])
	guardian = Progression.guardian(dungeon, number)
	enemy_level = Progression.enemy_level(dungeon, number)
	_kinds = Progression.enemy_kinds(dungeon, number)
	for kind in _kinds:
		_behaviors[kind] = String(GameData.combatants()["enemies"][kind].get("mappa", "insegue"))
	_item_ids.assign(dungeon["oggetti"])
	# forma dei piani: i dungeon più avanti hanno stanze di misure e numero diversi
	# e qualche piano ne ha una sua (un piano breve, una sola sala)
	own = Progression.own_floor(dungeon, number)
	var shape: Dictionary = dungeon.get("forma", {})
	if own.has("forma"):
		shape = shape.duplicate()
		shape.merge(own["forma"], true)
	generator.configure(shape)
	var info: Dictionary = dungeon.get("piano_speciale", {})
	if not info.is_empty() and int(info["piano"]) == number:
		special = SpecialFloor.new(info["mappa"])
	level = special.level if special != null else generator.generate(seed_value)
	level.dark = bool(dungeon.get("buio", false))
	_place_enemies()
	foes.outclassed = party_level >= enemy_level + OUTCLASS_LEVELS
	_place_items()
	_place_mission_targets(targets)
	if not guardian.is_empty():
		boss = foes.place_guardian(guardian)
	_place_rare_and_lair()
	var busy := loot.items.duplicate()
	busy[level.stairs] = true
	for e in foes.enemies:
		busy[e.cell] = true
	if special != null:
		features = FloorFeatures.new(level, 0, {}, busy)
		special.fill_features(features)
	else:
		features = FloorFeatures.new(level, hash([_seed, "speciali"]), dungeon.get("speciali", {}), busy)
	_place_own(busy)
	_place_events(busy)


func _picker(what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, what])
	return rng


func random_item(rng: RandomNumberGenerator) -> String:
	return _item_ids[rng.randi_range(0, _item_ids.size() - 1)]


func random_kind(rng: RandomNumberGenerator) -> String:
	return _kinds[rng.randi_range(0, _kinds.size() - 1)]


func _place_enemies() -> void:
	foes = FloorEnemies.new(level, hash([_seed, "nemici"]), _kinds, 0 if special != null else int(_dungeon["nemici_per_piano"]), _behaviors)
	if special == null:
		return
	# piano disegnato a mano: i nemici stanno dove li ha messi il disegno
	var pick := _picker("nemici_speciali")
	for c in special.enemy_cells:
		var e := FloorEnemies.MapEnemy.new(_kinds[pick.randi_range(0, _kinds.size() - 1)], c)
		foes.enemies.append(e)
		foes.set_behavior(e, String(_behaviors[e.kind]), pick)


func _place_items() -> void:
	loot = FloorItems.new(level, hash([_seed, "oggetti"]), _item_ids, 0 if special != null else int(_dungeon["oggetti_per_piano"]))
	if special != null:
		var pick := _picker("oggetti_speciali")
		for c in special.item_cells:
			loot.items[c] = random_item(pick)
	var acorns := FloorItems.new(level, hash([_seed, "ghiande"]), ["ghiande"] as Array[String], int(_dungeon["ghiande_per_piano"]))
	for c in acorns.items:
		if not loot.items.has(c):
			loot.items[c] = "ghiande"


## Oggetti da recuperare e abitanti da soccorrere delle missioni attive: al centro della stanza
## più lontana dall'ingresso che non abbia già qualcosa.
func _place_mission_targets(targets: Array) -> void:
	if targets.is_empty():
		return
	var distances := level.walk_distances(level.start)
	var rooms := level.rooms.duplicate()
	rooms.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return int(distances.get(a.get_center(), 0)) > int(distances.get(b.get_center(), 0)))
	for m in targets:
		for room in rooms:
			var c: Vector2i = (room as Rect2i).get_center()
			if level.get_tile(c) == DungeonFloor.FLOOR and not loot.items.has(c) and foes.at(c) == null:
				loot.items[c] = "missione:" + String(m["id"])
				rooms.erase(room)
				break


func _place_rare_and_lair() -> void:
	var rare: Dictionary = _dungeon.get("raro", {})
	if not rare.is_empty() and not _last:
		foes.add_rare(String(rare["nemico"]), float(rare["probabilita"]), hash([_seed, "raro"]))
	var info: Dictionary = _dungeon.get("tana", {})
	if special != null or _last or not guardian.is_empty():
		info = {}
	var lair := foes.add_lair(_kinds, int(info.get("nemici", 0)), float(info.get("probabilita", 0.0)), hash([_seed, "tana"]))
	if not lair.has_area():
		return
	# il bottino della tana: oggetti in vista, per invogliare a entrare
	var pick := _picker("bottino_tana")
	for i in int(info.get("oggetti", 0)):
		var c := Vector2i(pick.randi_range(lair.position.x, lair.end.x - 1), pick.randi_range(lair.position.y, lair.end.y - 1))
		if level.get_tile(c) == DungeonFloor.FLOOR and not loot.items.has(c) and foes.at(c) == null:
			loot.items[c] = random_item(pick)


## Il luogo del piano, dove resta spazio: le sue caselle si aggiungono a `busy`.
func _place_own(busy: Dictionary) -> void:
	for c in features.chests:
		busy[c] = true
	busy[features.key_cell] = true
	busy[features.spring] = true
	var skip: Array[Rect2i] = [foes.lair, features.vault]
	skip.append_array(features.secret_rooms)
	place = FloorPlace.new(level, hash([_seed, "luogo"]), String(own.get("luogo", "")), _dungeon, features, busy, skip)


## Atmosfera del piano, trappole e Gambasecca; l'atmosfera cambia il piano (nebbia, nemici o
## oggetti in più, esperienza, sole nel gelo).
func _place_events(busy: Dictionary) -> void:
	var taken := busy.duplicate()
	var config: Dictionary = {} if special != null else _dungeon.get("eventi", {})
	if own.has("atmosfera") and not config.is_empty():
		# questo piano ha sempre la sua atmosfera
		config = config.duplicate()
		config["atmosfera"] = 1.0
		config["tipi_atmosfere"] = [own["atmosfera"]]
	events = FloorEvents.new(level, hash([_seed, "eventi"]), config, _dungeon,
			not guardian.is_empty(), _last, taken)
	var mood := events.mood_info()
	cold = bool(_dungeon.get("freddo", false))
	match String(mood.get("effetto", "")):
		"buio":
			level.dark = true
		"luce":
			level.dark = false
		"tepore":
			cold = false
		"nemici":
			for c in events.traps:
				taken[c] = true
			taken[events.merchant] = true
			foes.add_more(_kinds, int(mood.get("quanti", 2)), hash([_seed, "brulichio"]), _behaviors, taken)
			xp_bonus = float(mood.get("esperienza", 1.0))
		"oggetti":
			_bloom(int(mood.get("quanti", 3)), taken)
	if events.has_merchant():
		level.set_tile(events.merchant, DungeonFloor.PROP)


## La fioritura: oggetti in più sparsi nelle stanze (non in quella dell'ingresso né in quelle segrete).
func _bloom(count: int, taken: Dictionary) -> void:
	var pick := _picker("fioritura")
	var start_room := level.room_at(level.start)
	var spots: Array[Vector2i] = []
	for room in level.rooms:
		if room == start_room or room == features.vault or room in features.secret_rooms:
			continue
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var c := Vector2i(x, y)
				if level.get_tile(c) == DungeonFloor.FLOOR and not loot.items.has(c) and not taken.has(c) and not events.traps.has(c) and c != events.merchant and foes.at(c) == null:
					spots.append(c)
	for i in count:
		if spots.is_empty():
			break
		loot.items[spots.pop_at(pick.randi_range(0, spots.size() - 1))] = random_item(pick)
