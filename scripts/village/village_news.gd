class_name VillageNews
extends RefCounted
## Il villaggio che reagisce (logica pura, dati in data/reazioni.json): gli abitanti commentano
## l'ultima spedizione, chi è in squadra e la stagione. `trip` è l'ultima spedizione
## (GameState.last_trip): dungeon, com'è finita, fin dove si è arrivati, chi c'era e chi ne ha già
## parlato. Vuoto = nessuna spedizione da raccontare.

## Quanti abitanti al massimo salutano la squadra di passaggio dopo una spedizione.
const GREETINGS_PER_TRIP := 4
## Da quante caselle un abitante saluta chi passa.
const REACH := 3


## Il racconto di una spedizione appena finita.
static func new_trip(dungeon: String, outcome: String, floor_reached: int, first_time: bool, seed_value: int) -> Dictionary:
	return {"dungeon": dungeon, "esito": outcome, "piano": floor_reached, "prima_volta": first_time,
		"seme": seed_value, "salutati": {}, "raccontati": {}}


## Vere le condizioni che riguardano l'ultima spedizione: ritorno:, esito:, piano:, prima_volta.
static func trip_condition(trip: Dictionary, when: String) -> bool:
	if trip.is_empty():
		return false
	if when == "prima_volta":
		return bool(trip["prima_volta"])
	var value := when.get_slice(":", 1)
	match when.get_slice(":", 0):
		"ritorno":
			return trip["dungeon"] == value
		"esito":
			return trip["esito"] == value
		"piano":
			return int(trip["piano"]) >= int(value)
	return false


## Il fumetto con cui `who` saluta la squadra che passa: {testo, risposta?}, o {} se ha già
## salutato, se hanno già salutato in tanti o se non ha niente da dire. Segna chi ha salutato.
static func greeting(trip: Dictionary, who: String, holds: Callable) -> Dictionary:
	if trip.is_empty() or trip["salutati"].has(who) or trip["salutati"].size() >= GREETINGS_PER_TRIP:
		return {}
	var line := _pick(_valid(who, "saluti", holds), hash([trip["seme"], who, "saluto"]))
	if not line.is_empty():
		trip["salutati"][who] = true
	return line


## La prima cosa che `who` dice parlandogli dopo una spedizione, una volta sola ("" se niente).
static func return_line(trip: Dictionary, who: String, holds: Callable) -> String:
	if trip.is_empty() or trip["raccontati"].has(who):
		return ""
	var line := _pick(_valid(who, "ritorno", holds), hash([trip["seme"], who, "ritorno"]))
	if line.is_empty():
		return ""
	trip["raccontati"][who] = true
	return String(line["testo"])


## I commenti di `who` adesso validi, su chi è in squadra e sulla stagione.
static func comments(who: String, holds: Callable) -> Array[String]:
	var result: Array[String] = []
	for entry in _valid(who, "commenti", holds):
		result.append(String(entry["testo"]))
	return result


static func _valid(who: String, kind: String, holds: Callable) -> Array:
	var entries: Array = GameData.reactions().get(who, {}).get(kind, [])
	return entries.filter(func(e: Dictionary) -> bool: return holds.call(String(e["quando"])))


## Chi parla proprio del dungeon da cui si torna passa davanti; tra gli altri sceglie il seme.
static func _pick(entries: Array, seed_value: int) -> Dictionary:
	if entries.is_empty():
		return {}
	var about := entries.filter(func(e: Dictionary) -> bool: return String(e["quando"]).begins_with("ritorno:"))
	var pool := about if not about.is_empty() else entries
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return pool[rng.randi_range(0, pool.size() - 1)]
