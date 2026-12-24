class_name Missions
extends RefCounted
## Missioni del Nodo del Micelio (data/missioni.json). Logica pura su uno stato che vive in GameState:
## stato = {id missione: {"stato": "attiva" | "fatta" | "consegnata", "conta": int}}.
## Una missione disponibile si accetta al Nodo; quando l'obiettivo è raggiunto diventa "fatta"
## e si consegna al Nodo per il premio.

const ACTIVE := "attiva"
const DONE := "fatta"
const DELIVERED := "consegnata"


static func all() -> Array:
	return GameData.missions()["missioni"]


static func by_id(id: String) -> Dictionary:
	for m in all():
		if m["id"] == id:
			return m
	return {}


static func max_active() -> int:
	return int(GameData.missions().get("max_attive", 3))


static func status(state: Dictionary, id: String) -> String:
	return String(state.get(id, {}).get("stato", ""))


## Toglie le missioni che non esistono più (salvataggi di versioni vecchie): occuperebbero un posto.
static func prune(state: Dictionary) -> void:
	for id in state.keys():
		if by_id(String(id)).is_empty():
			state.erase(id)


## Toglie le missioni in corso scadute (campo "scade": un dungeon completato per cui non hanno più senso).
static func expire(state: Dictionary, completed: Dictionary) -> void:
	for id in state.keys():
		if status(state, id) == ACTIVE and completed.has(by_id(String(id)).get("scade", "")):
			state.erase(id)


static func delivered(state: Dictionary, id: String) -> bool:
	return status(state, id) == DELIVERED


## Si può accettare: non ancora presa, con i requisiti (dungeon completati, missioni consegnate).
static func is_available(m: Dictionary, state: Dictionary, completed: Dictionary) -> bool:
	if state.has(m["id"]) or completed.has(m.get("scade", "")):
		return false
	var needs: Dictionary = m.get("richiede", {})
	for d in needs.get("completati", []):
		if not completed.has(d):
			return false
	for other in needs.get("missioni", []):
		if not delivered(state, other):
			return false
	return true


## Quello che mostra il Nodo, in ordine: da consegnare, in corso, nuove.
static func board(state: Dictionary, completed: Dictionary) -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	var active: Array[Dictionary] = []
	var fresh: Array[Dictionary] = []
	for m in all():
		match status(state, m["id"]):
			DONE:
				done.append(m)
			ACTIVE:
				active.append(m)
			"":
				if is_available(m, state, completed):
					fresh.append(m)
	return done + active + fresh


static func count_active(state: Dictionary) -> int:
	var n := 0
	for id in state:
		if state[id]["stato"] in [ACTIVE, DONE]:
			n += 1
	return n


## Accetta una missione. Restituisce un messaggio per il giocatore.
static func accept(state: Dictionary, id: String) -> String:
	if count_active(state) >= max_active():
		return Lang.t("Hai già %d missioni in corso: completane una.") % max_active()
	state[id] = {"stato": ACTIVE, "conta": 0}
	return Lang.t("Missione accettata: %s.") % by_id(id)["titolo"]


## Un nemico sconfitto. Restituisce le missioni appena compiute.
static func on_defeat(state: Dictionary, enemy_id: String) -> Array[String]:
	var finished: Array[String] = []
	for m in all():
		if status(state, m["id"]) != ACTIVE or m["tipo"] != "sconfiggi" or m["bersaglio"] != enemy_id:
			continue
		var st: Dictionary = state[m["id"]]
		st["conta"] = int(st["conta"]) + 1
		if int(st["conta"]) >= int(m["quantita"]):
			st["stato"] = DONE
			finished.append(String(m["id"]))
	return finished


## Arrivo su un piano: compie le missioni "raggiungi".
static func on_floor(state: Dictionary, dungeon: String, floor_number: int) -> Array[String]:
	var finished: Array[String] = []
	for m in all():
		if status(state, m["id"]) == ACTIVE and m["tipo"] == "raggiungi" and m["dungeon"] == dungeon and floor_number >= int(m["piano"]):
			state[m["id"]]["stato"] = DONE
			finished.append(String(m["id"]))
	return finished


## Cose da mettere su questo piano: oggetti da recuperare e abitanti da soccorrere.
static func floor_targets(state: Dictionary, dungeon: String, floor_number: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for m in all():
		if status(state, m["id"]) == ACTIVE and m["tipo"] in ["recupera", "soccorri"] and m["dungeon"] == dungeon and int(m["piano"]) == floor_number:
			result.append(m)
	return result


## Trovato l'oggetto o l'abitante di una missione.
static func on_found(state: Dictionary, id: String) -> void:
	if status(state, id) == ACTIVE:
		state[id]["stato"] = DONE


## Consegna: segna la missione e restituisce i suoi dati (premio e sblocchi), o {} se non era fatta.
static func deliver(state: Dictionary, id: String) -> Dictionary:
	if status(state, id) != DONE:
		return {}
	state[id]["stato"] = DELIVERED
	return by_id(id)


## Riga di avanzamento per la bacheca.
static func progress_text(m: Dictionary, state: Dictionary) -> String:
	match status(state, m["id"]):
		DONE:
			return "Fatta! Consegnala."
		DELIVERED:
			return "Consegnata."
		ACTIVE:
			if m["tipo"] == "sconfiggi":
				return "%d/%d" % [int(state[m["id"]]["conta"]), int(m["quantita"])]
			return "In corso"
	return "Nuova"


## Dove: "Lettiera di foglie, piano 3" (vuoto per le missioni "sconfiggi", valide ovunque).
static func where(m: Dictionary) -> String:
	if not m.has("dungeon"):
		return ""
	return Lang.t("%s, piano %d") % [GameData.dungeons()[m["dungeon"]]["name"], int(m["piano"])]
