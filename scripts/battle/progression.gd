class_name Progression
extends RefCounted
## Livelli, esperienza, corpo e Micelio degli eroi. Logica pura, i numeri del bilanciamento stanno qui.
## Il progresso di un eroe è un Dictionary:
## {"level", "xp", "nutrienti", "bonus": {statistica: gradini}, "equip": [id abilità], "micelio": [id nodi],
## "gear": {posto: id pezzo} (vedi Equipment), "corpo": versione delle regole dei Nutrienti (vedi migrate)}.

const NUTRIENTI_PER_LEVEL := 3
## Le statistiche, dall'alto in basso del fungo: due per ogni parte del corpo (vedi BODY).
const STATS := ["cappello", "spora", "vigore", "forza", "linfa", "ifa"]
const STAT_NAMES := {"cappello": "Scorza", "spora": "Spora", "vigore": "Vigore", "forza": "Forza", "linfa": "Linfa", "ifa": "Ifa"}
const STAT_TEXTS := {
	"cappello": "Quanto è dura la pelle: toglie danno da ogni colpo.",
	"spora": "La forza delle spore: veleni, fuoco, cure, protezioni.",
	"vigore": "Quanti colpi regge prima di cadere.",
	"forza": "Quanto fanno male Attacca e i colpi di gambo.",
	"linfa": "Quello che scorre dentro, e che le abilità consumano.",
	"ifa": "Quanto sono svelti i fili: più Ifa, più turni.",
}
## Quanto vale un gradino in ogni statistica.
const POINT_VALUE := {"vigore": 3, "linfa": 2, "forza": 1, "cappello": 1, "spora": 1, "ifa": 1}
## Le tre parti del corpo. I Nutrienti spesi nelle due statistiche di una parte la fanno crescere:
## ogni soglia di RINGS è un anello di crescita, e ogni anello dà un tratto (vedi Traits).
const BODY := [
	{"id": "cappello", "nome": "Cappello", "stats": ["cappello", "spora"], "anelli": [
		{"nome": "Pelle liscia", "desc": "Veleno e bruciature fanno metà danno.", "tratti": {"veleno_dimezzato": 1}},
		{"nome": "Lamelle piene", "desc": "Porta una spora in più alla squadra a ogni inizio di scontro.", "tratti": {"spore_inizio": 1}},
		{"nome": "Cappello calato", "desc": "Comincia ogni scontro al riparo: il primo colpo fa metà danno.", "tratti": {"riparo_inizio": 1}},
		{"nome": "Spore tenaci", "desc": "Veleni, protezioni e tutti i suoi effetti durano un turno in più.", "tratti": {"durata": 1}},
	]},
	{"id": "gambo", "nome": "Gambo", "stats": ["vigore", "forza"], "anelli": [
		{"nome": "Polpa soda", "desc": "Recupera 1 PV a ogni suo turno.", "tratti": {"rigenera": 1}},
		{"nome": "Slancio", "desc": "Il primo colpo di ogni scontro fa il 30% di danno in più.", "tratti": {"apertura": 30}},
		{"nome": "Duro da abbattere", "desc": "Una volta per scontro, invece di cadere, resta in piedi con 1 PV.", "tratti": {"resiste": 1}},
		{"nome": "Fibra antica", "desc": "Sotto metà vita colpisce il 25% più forte.", "tratti": {"furia": 25}},
	]},
	{"id": "radici", "nome": "Radici", "stats": ["linfa", "ifa"], "anelli": [
		{"nome": "Radici pronte", "desc": "Il suo primo turno in ogni scontro arriva subito.", "tratti": {"rapido_inizio": 1}},
		{"nome": "Radici bagnate", "desc": "Recupera 4 linfa a ogni inizio di scontro.", "tratti": {"linfa_inizio": 4}},
		{"nome": "Niente sprechi", "desc": "Le sue abilità costano 1 linfa in meno.", "tratti": {"risparmio": 1}},
		{"nome": "Sete", "desc": "Ogni nemico che batte gli ridà 4 linfa.", "tratti": {"linfa_su_ko": 4}},
	]},
]
## Nutrienti spesi in una parte per ogni anello.
const RINGS := [6, 18, 36, 60]
## Un gradino costa di più man mano che la statistica cresce: 1 Nutriente per i primi STEP_WIDTH,
## 2 per i successivi, poi 3. Puntare tutto su una statistica si può, ma costa.
const STEP_WIDTH := 12
const MAX_STEP_COST := 3
## Versione delle regole dei Nutrienti: i progressi di prima si convertono con migrate.
const BODY_VERSION := 1
## Abilità che un eroe può portare in battaglia (oltre ad Attacca e Riparo).
const MAX_EQUIPPED := 4
## Nemici: quanto crescono esperienza e ghiande per ogni livello oltre il primo.
const ENEMY_XP_PER_LEVEL := 0.3
const ENEMY_GHIANDE_PER_LEVEL := 0.2


static func new_progress() -> Dictionary:
	return {"level": 1, "xp": 0, "nutrienti": 0, "bonus": {}, "equip": [], "micelio": [], "corpo": BODY_VERSION}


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


## Nutrienti che servono per il prossimo gradino di una statistica che ne ha già `steps`.
static func step_cost(steps: int) -> int:
	return mini(MAX_STEP_COST, 1 + steps / STEP_WIDTH)


static func next_cost(progress: Dictionary, stat: String) -> int:
	return step_cost(int(progress.get("bonus", {}).get(stat, 0)))


## Nutrienti spesi in tutto per avere `steps` gradini.
static func steps_cost(steps: int) -> int:
	var total := 0
	for k in steps:
		total += step_cost(k)
	return total


## Alza una statistica di un gradino. Falso se i Nutrienti non bastano.
static func spend_point(progress: Dictionary, stat: String) -> bool:
	if not stat in STATS or int(progress["nutrienti"]) < next_cost(progress, stat):
		return false
	progress["nutrienti"] = int(progress["nutrienti"]) - next_cost(progress, stat)
	var bonus: Dictionary = progress["bonus"]
	bonus[stat] = int(bonus.get(stat, 0)) + 1
	return true


## Ha abbastanza Nutrienti per almeno un gradino?
static func can_feed(progress: Dictionary) -> bool:
	return STATS.any(func(stat: String) -> bool: return int(progress.get("nutrienti", 0)) >= next_cost(progress, stat))


## C'è almeno un nodo del Micelio che può crescere adesso?
static func can_grow_node(data: Dictionary, progress: Dictionary) -> bool:
	if micelio_free(data, progress) <= 0:
		return false
	return all_nodes(data).any(func(node: Dictionary) -> bool: return unlock_problem(data, progress, String(node["id"])) == "")


## Rimette tutti i Nutrienti spesi a disposizione (all'Anello delle fate).
static func refund(progress: Dictionary) -> void:
	var total := 0
	for stat in progress["bonus"]:
		total += steps_cost(int(progress["bonus"][stat]))
	progress["bonus"] = {}
	progress["nutrienti"] = int(progress["nutrienti"]) + total


## Un progresso salvato con le regole di prima (ogni punto costava 1): stessi Nutrienti, rispesi
## nelle stesse statistiche e nelle stesse proporzioni finché bastano. Quelli che avanzano restano
## da spendere. Vero se c'era da convertire.
static func migrate(progress: Dictionary) -> bool:
	if int(progress.get("corpo", 0)) >= BODY_VERSION:
		return false
	var old: Dictionary = progress.get("bonus", {})
	progress["corpo"] = BODY_VERSION
	progress["bonus"] = {}
	for stat in old:
		progress["nutrienti"] = int(progress.get("nutrienti", 0)) + int(old[stat])
	var free := int(progress.get("nutrienti", 0))
	for stat in old:
		free -= int(old[stat])
	while true:
		# il prossimo gradino va alla statistica rimasta più indietro rispetto a prima
		var best := ""
		var best_share := 1.0
		for stat in old:
			var share := float(progress["bonus"].get(stat, 0)) / maxf(1.0, float(old[stat]))
			if share < best_share and int(progress["nutrienti"]) - next_cost(progress, stat) >= free:
				best = stat
				best_share = share
		if best == "" or not spend_point(progress, best):
			break
	return true


# ------------------------------------------------------------------ corpo

static func body_part(id: String) -> Dictionary:
	for part in BODY:
		if part["id"] == id:
			return part
	return {}


## La parte del corpo a cui appartiene una statistica.
static func part_of(stat: String) -> Dictionary:
	for part in BODY:
		if stat in part["stats"]:
			return part
	return {}


## Nutrienti spesi in una parte del corpo.
static func fed(progress: Dictionary, part: Dictionary) -> int:
	var total := 0
	for stat in part["stats"]:
		total += steps_cost(int(progress.get("bonus", {}).get(stat, 0)))
	return total


## Anelli di crescita che una parte ha già (0-4).
static func rings(progress: Dictionary, part: Dictionary) -> int:
	var spent := fed(progress, part)
	var n := 0
	for need in RINGS:
		if spent >= need:
			n += 1
	return n


## Tutti i tratti di un eroe che vengono da lui: anelli del corpo, nodi del Micelio, equipaggiamento.
## (Quelli dei legami li aggiunge Bonds.apply, perché dipendono da chi è in squadra.)
static func traits(data: Dictionary, progress: Dictionary) -> Dictionary:
	var result := Equipment.traits(progress)
	for part in BODY:
		for k in rings(progress, part):
			Traits.add(result, part["anelli"][k]["tratti"])
	for node in all_nodes(data):
		if node.has("tratti") and is_unlocked(data, progress, String(node["id"])):
			Traits.add(result, node["tratti"])
	return result


## Valore di una statistica: base + crescita per livello + Nutrienti + Micelio + equipaggiamento.
## Per i nemici `progress` è solo {"level": n}.
static func stat_value(data: Dictionary, progress: Dictionary, stat: String) -> int:
	var level := int(progress.get("level", 1))
	var base := int(data.get(stat, 0))
	var growth := float(data.get("crescita", {}).get(stat, 0)) * (level - 1)
	var bonus := int(progress.get("bonus", {}).get(stat, 0)) * int(POINT_VALUE[stat])
	return base + int(growth) + bonus + passive_bonus(data, progress, stat) + Equipment.bonus(progress, stat)


# ------------------------------------------------------------------ abilità

## ---- Micelio (data/miceli.json, dentro ogni eroe come "micelio") ----
## Tre fili ("rami") per eroe che si intrecciano. Un nodo si sblocca con i punti Micelio (uno per
## livello dopo il primo) se il livello basta e ci si arriva: dal nodo prima sullo stesso filo o
## da un intreccio, il punto dove due fili si incrociano. In fondo, il cuore chiede due intrecci.
## Il progresso tiene gli id sbloccati in "micelio"; i nodi "iniziale" sono sempre sbloccati.

const MICELIO_POINTS_PER_LEVEL := 1


static func branches(data: Dictionary) -> Array:
	return data.get("micelio", {}).get("rami", [])


static func crossings(data: Dictionary) -> Array:
	return data.get("micelio", {}).get("intrecci", [])


static func heart(data: Dictionary) -> Dictionary:
	return data.get("micelio", {}).get("cuore", {})


## Tutti i nodi: filo dopo filo, poi gli intrecci e il cuore.
static func all_nodes(data: Dictionary) -> Array:
	var result := []
	for r in branches(data):
		result.append_array(r["nodi"])
	result.append_array(crossings(data))
	if not heart(data).is_empty():
		result.append(heart(data))
	return result


## Il nodo con quell'id, con in più "ramo" (indice, -1 per intrecci e cuore) e "pos" (posizione
## nel ramo). {} se non c'è.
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
	for node in crossings(data) + [heart(data)]:
		if String(node.get("id", "")) == id:
			var found: Dictionary = node.duplicate()
			found["ramo"] = -1
			found["pos"] = int(node.get("dopo", 0))
			return found
	return {}


## I nodi da cui si arriva a questo (ne basta uno sbloccato). Vuoto per i nodi alla base e il cuore.
static func ways_to(data: Dictionary, node: Dictionary) -> Array:
	var result := []
	if node.has("tra"):
		for r in branches(data):
			if r["id"] in node["tra"]:
				result.append(r["nodi"][int(node["dopo"])])
	elif int(node.get("ramo", -1)) >= 0 and int(node["pos"]) > 0:
		var ramo: Dictionary = branches(data)[int(node["ramo"])]
		result.append(ramo["nodi"][int(node["pos"]) - 1])
		for x in crossings(data):
			if ramo["id"] in x["tra"] and int(x["dopo"]) == int(node["pos"]) - 1:
				result.append(x)
	return result


## Quanti intrecci ha già sbloccato.
static func crossings_open(data: Dictionary, progress: Dictionary) -> int:
	var n := 0
	for x in crossings(data):
		if String(x["id"]) in progress.get("micelio", []):
			n += 1
	return n


static func is_passive(node: Dictionary) -> bool:
	return node.has("bonus") or node.has("tratti")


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
	if node.has("intrecci_servono"):
		if crossings_open(data, progress) < int(node["intrecci_servono"]):
			return Lang.t("Si apre con %d intrecci.") % int(node["intrecci_servono"])
	var ways := ways_to(data, node)
	if not ways.is_empty() and not ways.any(func(w: Dictionary) -> bool: return is_unlocked(data, progress, String(w["id"]))):
		if ways.size() == 1:
			return Lang.t("Prima va sbloccato %s.") % node_name(ways[0])
		return Lang.t("Ci si arriva da %s o da %s.") % [node_name(ways[0]), node_name(ways[1])]
	if micelio_free(data, progress) < int(node["costo"]):
		return "Serve 1 punto Micelio." if int(node["costo"]) == 1 else Lang.t("Servono %d punti Micelio.") % int(node["costo"])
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
	for node in all_nodes(data):
		if node.has("bonus") and is_unlocked(data, progress, String(node["id"])):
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
	var chosen: Array = own_floor(dungeon, floor_number).get("nemici", [])
	if not chosen.is_empty():
		result.assign(chosen)
		return result
	var table: Dictionary = dungeon.get("nemici", {})
	for id in table:
		if int(table[id]) <= floor_number:
			result.append(String(id))
	return result


## Quello che un piano ha di suo (campo "piani_propri" del dungeon): nome, annuncio, nemici, forma,
## atmosfera, luogo. Un Dictionary vuoto se è un piano come gli altri.
static func own_floor(dungeon: Dictionary, floor_number: int) -> Dictionary:
	return dungeon.get("piani_propri", {}).get(str(floor_number), {})


## Il guardiano (mini-boss o boss) di un piano, o un Dictionary vuoto.
static func guardian(dungeon: Dictionary, floor_number: int) -> Dictionary:
	for g in dungeon.get("guardiani", []):
		if int(g["piano"]) == floor_number:
			return g
	return {}
