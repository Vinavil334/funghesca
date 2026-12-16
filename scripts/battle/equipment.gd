class_name Equipment
extends RefCounted
## Equipaggiamento degli eroi (data/equipaggiamento.json): un pezzo per posto, copricapo, amuleto e
## radici. Logica pura. I pezzi indossati stanno nel progresso dell'eroe, sotto "gear"
## ({posto: id}); quelli posseduti in GameState.gear ({id: quanti}). Un pezzo indossato conta tra
## i posseduti: liberi = posseduti - indossati da tutti gli eroi.

const SLOTS := ["copricapo", "amuleto", "radici"]
const SLOT_NAMES := {"copricapo": "Copricapo", "amuleto": "Amuleto", "radici": "Radici"}
## Tratti con un numero (si sommano tra i pezzi).
const TRAITS := ["rigenera", "linfa_turno", "spore_inizio", "veleno_dimezzato", "spine", "rapido_inizio"]


static func all() -> Dictionary:
	return GameData.equipment()


static func ids() -> Array[String]:
	var result: Array[String] = []
	for id in all():
		if not String(id).begins_with("_"):
			result.append(String(id))
	return result


static func piece(id: String) -> Dictionary:
	return all().get(id, {})


## I pezzi indossati da un eroe, {posto: id}.
static func worn(progress: Dictionary) -> Dictionary:
	return progress.get("gear", {})


## Statistica in più dai pezzi indossati (può essere negativa).
static func bonus(progress: Dictionary, stat: String) -> int:
	var total := 0
	for slot in worn(progress):
		total += int(piece(String(worn(progress)[slot])).get("bonus", {}).get(stat, 0))
	return total


## I tratti dei pezzi indossati, sommati: {tratto: valore}.
static func traits(progress: Dictionary) -> Dictionary:
	var result := {}
	for slot in worn(progress):
		var t: Dictionary = piece(String(worn(progress)[slot])).get("tratti", {})
		for name in t:
			result[name] = int(result.get(name, 0)) + int(t[name])
	return result


## Quanti pezzi `id` indossano tutti gli eroi insieme. `progresses` = GameState.progress.
static func worn_count(progresses: Dictionary, id: String) -> int:
	var count := 0
	for hero in progresses:
		for slot in worn(progresses[hero]):
			if String(worn(progresses[hero])[slot]) == id:
				count += 1
	return count


static func free_count(owned: Dictionary, progresses: Dictionary, id: String) -> int:
	return int(owned.get(id, 0)) - worn_count(progresses, id)


## Le scelte per un posto: "" (niente) e i pezzi di quel posto che l'eroe porta o che sono liberi.
static func options(owned: Dictionary, progresses: Dictionary, progress: Dictionary, slot: String) -> Array[String]:
	var result: Array[String] = [""]
	for id in ids():
		if String(piece(id)["posto"]) != slot:
			continue
		if String(worn(progress).get(slot, "")) == id or free_count(owned, progresses, id) > 0:
			result.append(id)
	return result


## Indossa `id` nel suo posto ("" in `slot` = toglie). Falso se il pezzo non è libero.
static func wear(owned: Dictionary, progresses: Dictionary, progress: Dictionary, slot: String, id: String) -> bool:
	if not progress.has("gear"):
		progress["gear"] = {}
	if id == "":
		progress["gear"].erase(slot)
		return true
	if String(piece(id).get("posto", "")) != slot:
		return false
	if String(worn(progress).get(slot, "")) != id and free_count(owned, progresses, id) <= 0:
		return false
	progress["gear"][slot] = id
	return true


## Il pezzo dopo quello indossato tra le scelte del posto (Invio all'Anello). Restituisce l'id ("" = niente).
static func cycle(owned: Dictionary, progresses: Dictionary, progress: Dictionary, slot: String) -> String:
	var choices := options(owned, progresses, progress, slot)
	var now := String(worn(progress).get(slot, ""))
	var next := choices[(choices.find(now) + 1) % choices.size()]
	wear(owned, progresses, progress, slot, next)
	return next


## I pezzi in vendita alla Bottega, con i dungeon completati. Ogni pezzo è unico: quelli già
## posseduti non si vendono più.
static func shop_ids(completed: Dictionary, owned: Dictionary = {}) -> Array[String]:
	var result: Array[String] = []
	for id in ids():
		var p := piece(id)
		var gate := String(p.get("richiede", ""))
		if p.has("prezzo") and (gate == "" or completed.has(gate)) and not owned.has(id):
			result.append(id)
	return result


## Il pezzo che lascia un guardiano ("" = nessuno).
static func guardian_drop(enemy_id: String) -> String:
	for id in ids():
		if String(piece(id).get("guardiano", "")) == enemy_id:
			return id
	return ""


## Una riga con i bonus e i tratti, per i pannelli: "Forza +3 · Ifa -1 · rigenera 2 PV".
static func describe(id: String) -> String:
	var p := piece(id)
	var parts: Array[String] = []
	var names := {"vigore": "PV", "linfa": "Linfa", "forza": "Forza", "cappello": "Cappello", "spora": "Spora", "ifa": "Ifa"}
	for stat in Progression.STATS:
		var v := int(p.get("bonus", {}).get(stat, 0))
		if v != 0:
			parts.append("%s %s%d" % [Lang.t(names[stat]), "+" if v > 0 else "", v])
	var t: Dictionary = p.get("tratti", {})
	if t.has("rigenera"):
		parts.append(Lang.t("+%d PV a turno") % int(t["rigenera"]))
	if t.has("linfa_turno"):
		parts.append(Lang.t("+%d linfa a turno") % int(t["linfa_turno"]))
	if t.has("spore_inizio"):
		parts.append(Lang.t("+%d spore a inizio battaglia") % int(t["spore_inizio"]))
	if t.has("veleno_dimezzato"):
		parts.append(Lang.t("veleno a metà"))
	if t.has("spine"):
		parts.append(Lang.t("spine %d") % int(t["spine"]))
	if t.has("rapido_inizio"):
		parts.append(Lang.t("primo turno subito"))
	return " · ".join(parts)
