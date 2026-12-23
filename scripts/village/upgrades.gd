class_name Upgrades
extends RefCounted
## Le migliorie del villaggio (logica pura, dati in data/migliorie.json): Mastro Coprino le
## costruisce in cambio di ghiande e ambra, una volta sola, e ognuna cambia qualcosa per sempre.
## `built` è GameState.upgrades (id -> true).


static func all() -> Array:
	return GameData.upgrades().get("migliorie", [])


static func info(id: String) -> Dictionary:
	for u in all():
		if String(u["id"]) == id:
			return u
	return {}


## Perché non si può costruire ("" se si può): già fatta, manca quella prima, mancano ghiande o ambra.
static func blocker(built: Dictionary, id: String, ghiande: int, ambra: int) -> String:
	var u := info(id)
	if u.is_empty():
		return "?"
	if built.has(id):
		return "costruita"
	var before := String(u.get("richiede", ""))
	if before != "" and not built.has(before):
		return "richiede"
	if ghiande < int(u["costo"].get("ghiande", 0)):
		return "ghiande"
	if ambra < int(u["costo"].get("ambra", 0)):
		return "ambra"
	return ""


## Il primo effetto di quel tipo tra le migliorie costruite, o {}.
static func effect(built: Dictionary, kind: String) -> Dictionary:
	for u in all():
		if built.has(String(u["id"])) and String(u.get("effetto", "")) == kind:
			return u
	return {}


## Prezzo in Bottega con lo sconto del bancone (arrotondato, mai sotto 1).
static func price(built: Dictionary, base: int) -> int:
	var u := effect(built, "sconto")
	if u.is_empty():
		return base
	return maxi(1, roundi(base * (1.0 - float(u.get("sconto", 0.0)))))


## Quante caselle si vedono sui piani bui.
static func dark_radius(built: Dictionary) -> int:
	return int(effect(built, "luce").get("raggio", 2))


## Gli oggetti in più a ogni partenza (somma dei doni): id -> quanti.
static func gifts(built: Dictionary) -> Dictionary:
	var result := {}
	for u in all():
		if built.has(String(u["id"])) and String(u.get("effetto", "")) == "dono":
			for id in u.get("oggetti", {}):
				result[id] = int(result.get(id, 0)) + int(u["oggetti"][id])
	return result


## Ogni quanti turni il freddo toglie linfa (il Focolare lo rallenta).
static func cold_every(built: Dictionary, base: int) -> int:
	return base * int(effect(built, "focolare").get("volte", 1))


## Le lettere della mappa del villaggio delle migliorie costruite e non: lettera -> id.
static func letters() -> Dictionary:
	var result := {}
	for u in all():
		result[String(u["lettera"])] = String(u["id"])
	return result
