class_name Progression
extends RefCounted
## Livelli, esperienza, punti Nutrienti e abilità. Logica pura, i numeri del bilanciamento stanno qui.
## Il progresso di un eroe è un Dictionary:
## {"level", "xp", "nutrienti", "bonus": {statistica: punti}, "equip": [id abilità], "micelio": [id nodi],
## "gear": {posto: id pezzo} (vedi Equipment)}.

const NUTRIENTI_PER_LEVEL := 3
const STATS := ["vigore", "linfa", "forza", "cappello", "spora", "ifa"]
const STAT_NAMES := {"vigore": "Vigore (PV)", "linfa": "Linfa", "forza": "Forza", "cappello": "Cappello (difesa)",
		"spora": "Spora (stati, cure)", "ifa": "Ifa (velocità)"}
## Quanto vale un punto Nutrienti in ogni statistica.
const POINT_VALUE := {"vigore": 3, "linfa": 2, "forza": 1, "cappello": 1, "spora": 1, "ifa": 1}
## Abilità che un eroe può portare in battaglia (oltre ad Attacca e Riparo).
const MAX_EQUIPPED := 4
## Nemici: quanto crescono esperienza e ghiande per ogni livello oltre il primo.
const ENEMY_XP_PER_LEVEL := 0.3
const ENEMY_GHIANDE_PER_LEVEL := 0.2


static func new_progress() -> Dictionary:
	return {"level": 1, "xp": 0, "nutrienti": 0, "bonus": {}, "equip": [], "micelio": []}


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
	return base + int(growth) + bonus + passive_bonus(data, progress, stat) + Equipment.bonus(progress, stat)


## Rendimenti decrescenti contro il "tutto su una statistica": in ogni statistica i punti valgono
## pieni fino a uno per livello, quelli oltre valgono un terzo. Chi divide i punti tra tre
## statistiche (3 a livello) li usa tutti pieni.
const FULL_POINTS_PER_LEVEL := 1
const EXTRA_POINT_SHARE := 1.0 / 3.0


static func effective_points(points: int, level: int) -> float:
	var full := mini(points, level * FULL_POINTS_PER_LEVEL)
	return full + (points - full) * EXTRA_POINT_SHARE


# ------------------------------------------------------------------ abilità

## ---- Micelio delle abilità (data/miceli.json, dentro ogni eroe come "micelio") ----
## Tre rami per eroe, ognuno una fila di nodi. Un nodo si sblocca con i punti Micelio (uno per
## livello dopo il primo) se il livello basta e il nodo prima nello stesso ramo è sbloccato.
## Il progresso tiene gli id sbloccati in "micelio"; i nodi "iniziale" sono sempre sbloccati.

const MICELIO_POINTS_PER_LEVEL := 1


static func branches(data: Dictionary) -> Array:
	return data.get("micelio", {}).get("rami", [])


## Il nodo con quell'id, con in più "ramo" (indice) e "pos" (posizione nel ramo). {} se non c'è.
static func find_node(data: Dictionary, id: String) -> Dictionary:
	var rami := branches(data)
	for r in rami.size():
		var nodes: Array = rami[r]["nodi"]
		for k in nodes.size():
			if String(nodes[k]["id"]) == id:
				var found: Dictionary = nodes[k].duplicate()
				found["ramo"] = r
				found["pos"] = k
				return found
	return {}


static func is_passive(node: Dictionary) -> bool:
	return node.has("bonus")


static func is_unlocked(data: Dictionary, progress: Dictionary, id: String) -> bool:
	var node := find_node(data, id)
	if node.is_empty():
		return false
	return bool(node.get("iniziale", false)) or id in progress.get("micelio", [])


## Punti Micelio guadagnati fin qui, spesi e liberi.
static func micelio_points(progress: Dictionary) -> int:
	return (int(progress.get("level", 1)) - 1) * MICELIO_POINTS_PER_LEVEL


static func micelio_spent(data: Dictionary, progress: Dictionary) -> int:
	var total := 0
	for id in progress.get("micelio", []):
		total += int(find_node(data, String(id)).get("costo", 0))
	return total


static func micelio_free(data: Dictionary, progress: Dictionary) -> int:
	return micelio_points(progress) - micelio_spent(data, progress)


## Perché un nodo non si può sbloccare ("" = si può).
static func unlock_problem(data: Dictionary, progress: Dictionary, id: String) -> String:
	var node := find_node(data, id)
	if node.is_empty():
		return "Nodo sconosciuto."
	if is_unlocked(data, progress, id):
		return "Già sbloccato."
	if int(progress.get("level", 1)) < int(node["livello"]):
		return Lang.t("Serve il livello %d.") % int(node["livello"])
	var pos := int(node["pos"])
	if pos > 0:
		var before: Dictionary = branches(data)[int(node["ramo"])]["nodi"][pos - 1]
		if not is_unlocked(data, progress, String(before["id"])):
			return Lang.t("Prima va sbloccato %s.") % node_name(before)
	if micelio_free(data, progress) < int(node["costo"]):
		return Lang.t("Servono %d punti Micelio.") % int(node["costo"])
	return ""


## Sblocca un nodo. Restituisce un messaggio per il giocatore.
static func unlock(data: Dictionary, progress: Dictionary, id: String) -> String:
	var problem := unlock_problem(data, progress, id)
	if problem != "":
		return problem
	if not progress.has("micelio"):
		progress["micelio"] = []
	progress["micelio"].append(id)
	return Lang.t("%s sbloccato!") % node_name(find_node(data, id))


## Punti spesi per minimo nel ramo principale perché "conti" come scelta (dialoghi).
const MAIN_BRANCH_POINTS := 4


## Il ramo su cui l'eroe ha speso più punti Micelio, se sono almeno MAIN_BRANCH_POINTS e più
## di ogni altro ramo; "" se non c'è una strada chiara.
static func main_branch(data: Dictionary, progress: Dictionary) -> String:
	var best := ""
	var best_points := 0
	var tie := false
	for r in branches(data):
		var spent := 0
		for node in r["nodi"]:
			if String(node["id"]) in progress.get("micelio", []):
				spent += int(node["costo"])
		if spent > best_points:
			best = String(r["id"])
			best_points = spent
			tie = false
		elif spent == best_points and spent > 0:
			tie = true
	if tie or best_points < MAIN_BRANCH_POINTS:
		return ""
	return best


## Rimette a disposizione tutti i punti Micelio (all'Anello). Restano i nodi iniziali.
static func refund_micelio(data: Dictionary, progress: Dictionary) -> void:
	progress["micelio"] = []
	progress["equip"] = []


static func node_name(node: Dictionary) -> String:
	if node.has("nome"):
		return String(node["nome"])
	var action: Dictionary = GameData.actions().get(String(node["id"]), {})
	return String(action.get("name", node["id"]))


## Abilità imparate: i nodi-abilità sbloccati, ramo dopo ramo.
static func learned(data: Dictionary, progress: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for r in branches(data):
		for node in r["nodi"]:
			var id := String(node["id"])
			if not is_passive(node) and is_unlocked(data, progress, id):
				result.append(id)
	return result


## Statistica in più dai nodi passivi sbloccati.
static func passive_bonus(data: Dictionary, progress: Dictionary, stat: String) -> int:
	var total := 0
	for r in branches(data):
		for node in r["nodi"]:
			if is_passive(node) and is_unlocked(data, progress, String(node["id"])):
				total += int(node["bonus"].get(stat, 0))
	return total


## Sblocca da solo, nell'ordine `order` (di base "consigliato"), finché i punti bastano.
## Serve ai compagni che arrivano già cresciuti e al simulatore. Restituisce i nodi sbloccati.
static func auto_unlock(data: Dictionary, progress: Dictionary, order: Array = []) -> Array[String]:
	if order.is_empty():
		order = data.get("micelio", {}).get("consigliato", [])
	var done: Array[String] = []
	var changed := true
	while changed:
		changed = false
		for id in order:
			if unlock_problem(data, progress, String(id)) == "":
				unlock(data, progress, String(id))
				done.append(String(id))
				changed = true
				break
	return done


## Abilità equipaggiate: quelle scelte all'Anello, o le prime imparate se non è stata fatta una scelta.
static func equipped(data: Dictionary, progress: Dictionary) -> Array[String]:
	var known := learned(data, progress)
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
	if not id in learned(data, progress):
		return "Non ancora imparata."
	if id in current:
		if current.size() <= 1:
			return "Serve almeno un'abilità."
		current.erase(id)
		progress["equip"] = current
		return "Tolta."
	if current.size() >= MAX_EQUIPPED:
		return Lang.t("Al massimo %d abilità: togline prima una.") % MAX_EQUIPPED
	current.append(id)
	progress["equip"] = current
	return "Equipaggiata."


## Mette `new_id` (imparata) al posto di `old_id` (equipaggiata), nella stessa posizione.
static func replace_equip(data: Dictionary, progress: Dictionary, old_id: String, new_id: String) -> bool:
	var current := equipped(data, progress)
	if not old_id in current or new_id in current or not new_id in learned(data, progress):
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
