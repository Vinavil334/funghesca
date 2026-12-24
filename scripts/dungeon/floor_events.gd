class_name FloorEvents
extends RefCounted
## Quello che rende un piano diverso dagli altri (logica pura, dati in data/eventi.json, quanto
## spesso nel campo "eventi" di ogni dungeon):
## - l'atmosfera del piano (nebbia, rugiada, fioritura, brulichio, nevicata...), una al massimo;
## - le trappole di spore nascoste sul pavimento: le scopre chi ci passa accanto (non sempre),
##   Odore di tartufo le mostra tutte, solo il capo le fa scattare;
## - Gambasecca, la mercante che gira per i piani con la sua bisaccia.
## Tutto viene dal seme del piano: stesso seme, stesso piano.

## config (campo "eventi" del dungeon): {"atmosfera": probabilità, "trappole": [min, max],
## "mercante": probabilità}. Niente mercante e niente buche sui piani con un guardiano.
## busy: caselle già occupate (oggetti, nemici, scala, cose speciali).

## Atmosfera del piano (id di eventi.json "atmosfere") o "".
var mood := ""
## casella -> {"tipo": id della trappola, "visibile": bool, "scattata": bool, "nota": bool}
## "nota": si accorge di lei chi le passa accanto.
var traps := {}
## Dove sta Gambasecca (Vector2i(-1, -1) = non c'è) e cosa vende: id -> {"prezzo", "quanti"}.
var merchant := Vector2i(-1, -1)
var stock := {}
## Passi in cui i nemici del piano vengono a cercare la squadra (fungo urlatore).
var alarm := 0
## Odore di tartufo usato su questo piano.
var revealed := false

var _level: DungeonFloor
var _seed := 0


func _init(level: DungeonFloor, seed_value: int, config: Dictionary, dungeon: Dictionary, guarded: bool, last: bool, busy: Dictionary = {}) -> void:
	_level = level
	_seed = seed_value
	if config.is_empty():
		return
	var data := GameData.events()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# l'atmosfera
	if rng.randf() < float(config.get("atmosfera", 0.0)):
		var moods := _kinds(data["atmosfere"], config.get("tipi_atmosfere", []))
		mood = String(moods[rng.randi_range(0, moods.size() - 1)])
	var spots := _free_cells(busy)
	# Gambasecca, in una stanza che non sia quella dell'ingresso o della scala, senza chiudere passaggi
	if not guarded and rng.randf() < float(config.get("mercante", 0.0)):
		var rooms_spots := spots.filter(func(c: Vector2i) -> bool: return _level.room_at(c).has_area() and not _level.room_at(c).has_point(_level.stairs) and not _level.cuts_way(c))
		if not rooms_spots.is_empty():
			merchant = rooms_spots[rng.randi_range(0, rooms_spots.size() - 1)]
			spots.erase(merchant)
			stock = _make_stock(data["mercante"], dungeon, rng)
	# le trappole
	var span: Array = config.get("trappole", [0, 0])
	var count := rng.randi_range(int(span[0]), int(span[1]))
	var kinds := _kinds(data["trappole"], config.get("tipi_trappole", []))
	if guarded or last:
		kinds = kinds.filter(func(id: String) -> bool: return data["trappole"][id]["effetto"] != "buca")
	if kinds.is_empty():
		return
	for i in count:
		if spots.is_empty():
			break
		var c: Vector2i = spots.pop_at(rng.randi_range(0, spots.size() - 1))
		# niente trappole accanto alla mercante: lì ci si deve poter avvicinare tranquilli
		if merchant != Vector2i(-1, -1) and _dist(c, merchant) <= 1:
			continue
		traps[c] = {"tipo": String(kinds[rng.randi_range(0, kinds.size() - 1)]), "visibile": false, "scattata": false, "nota": rng.randf() < 0.5}


## Gli id che possono capitare qui, in ordine: quelli scelti dal dungeon o, senza, quelli comuni.
func _kinds(all: Dictionary, chosen: Array) -> Array:
	var ids: Array = chosen.duplicate() if not chosen.is_empty() else all.keys().filter(
			func(id: String) -> bool: return bool(all[id].get("comune", false)))
	ids.sort()
	return ids


## Caselle libere per trappole e mercante: pavimento lontano dall'ingresso (non nella sua stanza,
## non a meno di 4 passi), mai davanti alla scala.
func _free_cells(busy: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var start_room := _level.room_at(_level.start)
	for y in _level.height:
		for x in _level.width:
			var c := Vector2i(x, y)
			if _level.get_tile(c) != DungeonFloor.FLOOR or busy.has(c) or start_room.has_point(c):
				continue
			if _dist(c, _level.start) < 4 or _dist(c, _level.stairs) <= 1:
				continue
			cells.append(c)
	return cells


## La merce di Gambasecca: un po' dalla sua bisaccia, un po' dallo scrigno del dungeon.
func _make_stock(info: Dictionary, dungeon: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = info.get("merce", []).duplicate()
	for id in dungeon.get("scrigno", {}).get("oggetti", []):
		if not id in pool:
			pool.append(id)
	var result := {}
	var items := GameData.items()
	for i in int(info.get("quanti", 4)):
		if pool.is_empty():
			break
		var id := String(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		if not items.has(id):
			continue
		var price := int(items[id].get("prezzo", 20))
		result[id] = {"prezzo": int(ceil(price * float(info.get("ricarico", 1.5)) / 5.0) * 5), "quanti": rng.randi_range(1, 3)}
	return result


func has_merchant() -> bool:
	return merchant != Vector2i(-1, -1)


## Compra da Gambasecca: falso se non ne ha più. Le ghiande le toglie chi chiama.
func buy(id: String) -> bool:
	if not stock.has(id) or int(stock[id]["quanti"]) <= 0:
		return false
	stock[id]["quanti"] = int(stock[id]["quanti"]) - 1
	if int(stock[id]["quanti"]) <= 0:
		stock.erase(id)
	return true


## Chi passa accanto a una trappola che si nota la scopre. Restituisce quelle appena scoperte.
func notice_near(cell: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for c in traps:
		var t: Dictionary = traps[c]
		if not t["visibile"] and not t["scattata"] and t["nota"] and _dist(c, cell) <= 1 and c != cell:
			t["visibile"] = true
			found.append(c)
	return found


## Odore di tartufo: tutte le trappole si vedono. Restituisce quante non si vedevano.
func reveal_traps() -> int:
	revealed = true
	var count := 0
	for c in traps:
		if not traps[c]["visibile"] and not traps[c]["scattata"]:
			traps[c]["visibile"] = true
			count += 1
	return count


func trap_visible(cell: Vector2i) -> bool:
	return traps.has(cell) and (traps[cell]["visibile"] or traps[cell]["scattata"])


## Dove posa la squadra una folata partita da `from`: il centro di un'altra stanza, libero e
## raggiungibile a piedi (`from` stesso se non ce n'è). Sempre la stessa per lo stesso piano.
func wind_target(from: Vector2i, foes: FloorEnemies, features: FloorFeatures) -> Vector2i:
	var here := _level.room_at(from)
	var walk := _level.walk_distances(from)
	var spots: Array[Vector2i] = []
	for room in _level.rooms:
		var c := room.get_center()
		if room == here or room == features.vault or not walk.has(c) or _level.get_tile(c) != DungeonFloor.FLOOR:
			continue
		if foes.at(c) == null and not traps.has(c):
			spots.append(c)
	if spots.is_empty():
		return from
	return spots[absi(hash([_seed, from, "vento"])) % spots.size()]


## Tocco grigio: le trappole non ancora scattate marciscono. Restituisce quante erano.
func clear_traps() -> int:
	var count := 0
	for c in traps.keys():
		if not traps[c]["scattata"]:
			traps.erase(c)
			count += 1
	return count


## Il capo mette il piede su `cell`: la trappola scatta (una volta sola). Restituisce i suoi dati
## da eventi.json con "tipo", o {} se non c'è niente.
func step_on(cell: Vector2i) -> Dictionary:
	if not traps.has(cell) or traps[cell]["scattata"]:
		return {}
	var t: Dictionary = traps[cell]
	t["scattata"] = true
	t["visibile"] = true
	var info: Dictionary = GameData.events()["trappole"][t["tipo"]].duplicate()
	info["tipo"] = t["tipo"]
	if info.get("effetto", "") == "allarme":
		alarm = int(info.get("passi", 24))
	return info


## Quanti PV perde un eroe per una trappola: una parte della vita, mai sotto 1.
static func trap_damage(hp: int, max_hp: int, share: float) -> int:
	return clampi(roundi(max_hp * share), 1, maxi(0, hp - 1)) if hp > 1 else 0


## I dati dell'atmosfera del piano, o {}.
func mood_info() -> Dictionary:
	return GameData.events()["atmosfere"].get(mood, {}) if mood != "" else {}


## Una battuta da una lista di [eroe, testo]: la dice il primo eroe dell'elenco che è in squadra.
## Restituisce [id dell'eroe, testo] o [].
static func voice(lines: Array, party: Array) -> Array:
	for line in lines:
		if String(line[0]) in party:
			return [String(line[0]), String(line[1])]
	return []


static func _dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
