class_name Progression
extends RefCounted
## Livelli, esperienza, punti Nutrienti e abilità. Logica pura, i numeri del bilanciamento stanno qui.
## Il progresso di un eroe è un Dictionary:
## {"level", "xp", "nutrienti", "bonus": {statistica: punti}, "equip": [id abilità]}.

const NUTRIENTI_PER_LEVEL := 3
const STATS := ["vigore", "linfa", "forza", "cappello", "spora", "ifa"]
## Quanto vale un punto Nutrienti in ogni statistica.
const POINT_VALUE := {"vigore": 3, "linfa": 2, "forza": 1, "cappello": 1, "spora": 1, "ifa": 1}
## Abilità che un eroe può portare in battaglia (oltre ad Attacca e Riparo).
const MAX_EQUIPPED := 4
## Nemici: quanto crescono esperienza e ghiande per ogni livello oltre il primo.
const ENEMY_XP_PER_LEVEL := 0.3
const ENEMY_GHIANDE_PER_LEVEL := 0.2


static func new_progress() -> Dictionary:
	return {"level": 1, "xp": 0, "nutrienti": 0, "bonus": {}, "equip": []}


## Esperienza che serve per passare dal livello `level` al successivo.
static func xp_to_next(level: int) -> int:
	return 10 + level * 8 + level * level


## Aggiunge esperienza; restituisce quanti livelli sono stati guadagnati.
static func add_xp(progress: Dictionary, amount: int) -> int:
	progress["xp"] = int(progress["xp"]) + amount
	var gained := 0
	while int(progress["xp"]) >= xp_to_next(int(progress["level"])):
		progress["xp"] = int(progress["xp"]) - xp_to_next(int(progress["level"]))
		progress["level"] = int(progress["level"]) + 1
		progress["nutrienti"] = int(progress["nutrienti"]) + NUTRIENTI_PER_LEVEL
		gained += 1
	return gained


## Spende un punto Nutrienti su una statistica. Falso se non ci sono punti.
static func spend_point(progress: Dictionary, stat: String) -> bool:
	if int(progress["nutrienti"]) <= 0 or not stat in STATS:
		return false
	progress["nutrienti"] = int(progress["nutrienti"]) - 1
	var bonus: Dictionary = progress["bonus"]
	bonus[stat] = int(bonus.get(stat, 0)) + 1
	return true


## Rimette tutti i punti spesi a disposizione (all'Anello delle fate).
static func refund(progress: Dictionary) -> void:
	var total := 0
	for stat in progress["bonus"]:
		total += int(progress["bonus"][stat])
	progress["bonus"] = {}
	progress["nutrienti"] = int(progress["nutrienti"]) + total


## Valore di una statistica: base + crescita per livello + punti Nutrienti.
## Per i nemici `progress` è solo {"level": n}.
static func stat_value(data: Dictionary, progress: Dictionary, stat: String) -> int:
	var level := int(progress.get("level", 1))
	var base := int(data.get(stat, 0))
	var growth := float(data.get("crescita", {}).get(stat, 0)) * (level - 1)
	var bonus := int(effective_points(int(progress.get("bonus", {}).get(stat, 0)), level) * int(POINT_VALUE[stat]))
	return base + int(growth) + bonus


## Rendimenti decrescenti contro il "tutto su una statistica": in ogni statistica i punti valgono
## pieni fino a uno per livello, quelli oltre valgono un terzo. Chi divide i punti tra tre
## statistiche (3 a livello) li usa tutti pieni.
const FULL_POINTS_PER_LEVEL := 1
const EXTRA_POINT_SHARE := 1.0 / 3.0


static func effective_points(points: int, level: int) -> float:
	var full := mini(points, level * FULL_POINTS_PER_LEVEL)
	return full + (points - full) * EXTRA_POINT_SHARE


# ------------------------------------------------------------------ abilità

## Abilità imparate a un certo livello, nell'ordine di `abilita` in combatants.json.
## `abilita` è {id: livello in cui si impara}.
static func learned(data: Dictionary, level: int) -> Array[String]:
	var result: Array[String] = []
	var table: Dictionary = data.get("abilita", {})
	for id in table:
		if int(table[id]) <= level:
			result.append(String(id))
	return result


## Abilità nuove tra due livelli (escluso `from`, incluso `to`).
static func newly_learned(data: Dictionary, from: int, to: int) -> Array[String]:
	var result: Array[String] = []
	var before := learned(data, from)
	for id in learned(data, to):
		if not id in before:
			result.append(id)
	return result


## Abilità equipaggiate: quelle scelte all'Anello, o le prime imparate se non è stata fatta una scelta.
static func equipped(data: Dictionary, progress: Dictionary) -> Array[String]:
	var known := learned(data, int(progress.get("level", 1)))
	var result: Array[String] = []
	for id in progress.get("equip", []):
		if String(id) in known and result.size() < MAX_EQUIPPED:
			result.append(String(id))
	if progress.get("equip", []).is_empty():
		for id in known:
			if result.size() < MAX_EQUIPPED:
				result.append(id)
	return result


## Equipaggia o toglie un'abilità. Restituisce un messaggio per il giocatore.
static func toggle_equip(data: Dictionary, progress: Dictionary, id: String) -> String:
	var current := equipped(data, progress)
	if not id in learned(data, int(progress.get("level", 1))):
		return "Non ancora imparata."
	if id in current:
		if current.size() <= 1:
			return "Serve almeno un'abilità."
		current.erase(id)
		progress["equip"] = current
		return "Tolta."
	if current.size() >= MAX_EQUIPPED:
		return "Al massimo %d abilità: togline prima una." % MAX_EQUIPPED
	current.append(id)
	progress["equip"] = current
	return "Equipaggiata."


## Mette `new_id` (imparata) al posto di `old_id` (equipaggiata), nella stessa posizione.
static func replace_equip(data: Dictionary, progress: Dictionary, old_id: String, new_id: String) -> bool:
	var current := equipped(data, progress)
	if not old_id in current or new_id in current or not new_id in learned(data, int(progress.get("level", 1))):
		return false
	current[current.find(old_id)] = new_id
	progress["equip"] = current
	return true


## Dopo un level up: le abilità nuove entrano da sole se c'è posto.
static func auto_equip(data: Dictionary, progress: Dictionary, new_ids: Array[String]) -> void:
	var current := equipped(data, progress)
	for id in new_ids:
		if current.size() < MAX_EQUIPPED and not id in current:
			current.append(id)
	progress["equip"] = current


# ------------------------------------------------------------------ nemici

static func enemy_xp(data: Dictionary, level: int) -> int:
	return roundi(int(data.get("xp", 0)) * (1.0 + ENEMY_XP_PER_LEVEL * (level - 1)))


static func enemy_ghiande(data: Dictionary, level: int) -> int:
	return roundi(int(data.get("ghiande", 0)) * (1.0 + ENEMY_GHIANDE_PER_LEVEL * (level - 1)))


## Livello dei nemici a un certo piano di un dungeon.
static func enemy_level(dungeon: Dictionary, floor_number: int) -> int:
	return int(dungeon.get("livello_base", 1)) + int(float(dungeon.get("livello_per_piano", 1.0)) * (floor_number - 1))


## Specie di nemici che possono comparire a un certo piano: `nemici` è {id: primo piano}.
static func enemy_kinds(dungeon: Dictionary, floor_number: int) -> Array[String]:
	var result: Array[String] = []
	var table: Dictionary = dungeon.get("nemici", {})
	for id in table:
		if int(table[id]) <= floor_number:
			result.append(String(id))
	return result


## Il guardiano (mini-boss o boss) di un piano, o un Dictionary vuoto.
static func guardian(dungeon: Dictionary, floor_number: int) -> Dictionary:
	for g in dungeon.get("guardiani", []):
		if int(g["piano"]) == floor_number:
			return g
	return {}
