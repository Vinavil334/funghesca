class_name Journal
extends RefCounted
## Il diario (logica pura): le voci delle pagine, Missioni, Storia, Bestiario e Appunti (i passi
## del primo piano guidato già visti, Tutorial.notes),
## lette dallo stato della partita. Lo disegna JournalPanel.

const PAGES := ["Missioni", "Storia", "Bestiario", "Appunti"]
const BEHAVIORS := {
	"insegue": "ti viene incontro appena ti vede",
	"pattuglia": "fa la ronda nella sua stanza: si può aggirare",
	"agguato": "sta nascosto e salta fuori da vicino",
	"timido": "scappa: va chiuso in un angolo",
}
const ELEMENTS := {"fuoco": "fuoco", "acqua": "acqua", "veleno": "veleno", "terra": "terra", "spore": "spore"}


## Missioni prese: prima quelle da consegnare, poi quelle in corso, poi quelle consegnate.
## [{id, titolo, stato, missione}]
static func missions(state: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for wanted in [Missions.DONE, Missions.ACTIVE, Missions.DELIVERED]:
		for m in Missions.all():
			if Missions.status(state, m["id"]) == wanted:
				result.append({"id": m["id"], "titolo": m["titolo"], "stato": wanted, "missione": m})
	return result


## Momenti della storia già visti, nell'ordine dei dati. [{id, titolo, battute}]
static func story(seen: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for m in GameData.story()["momenti"]:
		if seen.has(m["id"]):
			result.append({"id": m["id"], "titolo": String(m.get("titolo", m["id"])), "battute": m["battute"]})
	return result


## Nemici incontrati, nell'ordine dei dati. [{id, nome, visti, sconfitti}]
static func bestiary(entries: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all: Dictionary = GameData.combatants()["enemies"]
	for id in all:
		if entries.has(id):
			result.append({"id": id, "nome": all[id]["name"], "visti": int(entries[id]["visti"]),
					"sconfitti": int(entries[id]["sconfitti"])})
	return result


static func bestiary_total() -> int:
	return GameData.combatants()["enemies"].size()


## Dungeon in cui si incontra un nemico (tra i nemici dei piani, i guardiani, le scorte e i rari).
static func where_found(enemy: String) -> Array[String]:
	var names: Array[String] = []
	for id in GameData.dungeon_ids():
		var d: Dictionary = GameData.dungeons()[id]
		var found: bool = d.get("nemici", {}).has(enemy) or String(d.get("raro", {}).get("nemico", "")) == enemy
		for g in d.get("guardiani", []):
			if g["nemico"] == enemy or enemy in g.get("scorta", []):
				found = true
		if found:
			names.append(String(d["name"]))
	return names


## Le righe della scheda di un nemico: rango, debolezze, comportamento, dove, bottino, sconfitti.
static func enemy_facts(enemy: String, entry: Dictionary) -> Array[String]:
	var data: Dictionary = GameData.combatants()["enemies"][enemy]
	var lines: Array[String] = []
	match String(data.get("rango", "")):
		"boss":
			lines.append("Boss")
		"mini":
			lines.append("Guardiano")
		"raro":
			lines.append("Nemico raro")
	var weak: Array[String] = []
	var strong: Array[String] = []
	var elements: Dictionary = data.get("debolezze", {})
	for element in elements:
		var name := Lang.t(String(ELEMENTS.get(element, element)))
		if float(elements[element]) > 1.0:
			weak.append(name)
		elif float(elements[element]) < 1.0:
			strong.append(name)
	if not weak.is_empty():
		lines.append(Lang.t("Debole a: %s") % ", ".join(weak))
	if not strong.is_empty():
		lines.append(Lang.t("Resiste a: %s") % ", ".join(strong))
	if String(data.get("rango", "")) not in ["boss", "mini"]:
		lines.append(Lang.t("Sulla mappa: %s") % Lang.t(String(BEHAVIORS.get(String(data.get("mappa", "insegue")), ""))))
	var where := where_found(enemy)
	if not where.is_empty():
		lines.append(Lang.t("Dove: %s") % ", ".join(where))
	var loot: Dictionary = data.get("bottino", {})
	if not loot.is_empty():
		var names: Array[String] = []
		for item in loot:
			names.append("%s x%d" % [GameData.items()[item]["name"], int(loot[item])])
		lines.append(Lang.t("Bottino: %s") % ", ".join(names))
	lines.append(Lang.t("Sconfitti: %d") % int(entry.get("sconfitti", 0)))
	return lines
