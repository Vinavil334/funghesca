class_name Endless
extends RefCounted
## Il Pozzo delle ife: il dungeon senza fondo che si apre dopo il finale (logica pura).
## Si scende da soli, con un eroe al livello 1, senza compagni né equipaggiamento: si cresce
## piano dopo piano insieme ai nemici. Ogni BAND piani il pozzo prende l'aspetto, i nemici e i
## guardiani di un dungeon della campagna (in ordine, poi si ricomincia più forti); l'ultimo piano
## di ogni tratto ha un guardiano, che lascia un pezzo di equipaggiamento indossato subito.
## Il dungeon in dungeons.json ha "infinito": true; i piani veri li costruisce floor_dungeon.

const BAND := 5


static func is_endless(dungeon: Dictionary) -> bool:
	return bool(dungeon.get("infinito", false))


## Il dungeon della campagna di cui il piano prende aspetto e nemici.
static func theme_id(base: Dictionary, floor_number: int) -> String:
	var themes: Array = base["temi"]
	return String(themes[((floor_number - 1) / BAND) % themes.size()])


## Livello dei nemici a un piano: cresce di "livello_per_piano" a ogni piano e sempre più in fretta
## ("accelera" × piani²), così prima o poi anche l'eroe più forte cede.
static func enemy_level(base: Dictionary, floor_number: int) -> int:
	var f := float(floor_number - 1)
	return int(base.get("livello_base", 1)) + int(float(base.get("livello_per_piano", 1.0)) * f + float(base.get("accelera", 0.0)) * f * f)


static func has_guardian(floor_number: int) -> bool:
	return floor_number % BAND == 0


## Il piano `floor_number` come un dungeon normale (lo legge DungeonRun come gli altri).
## `dungeons` = tutti i dungeon di dungeons.json; `seed_value` sceglie il guardiano.
static func floor_dungeon(base: Dictionary, dungeons: Dictionary, floor_number: int, seed_value: int) -> Dictionary:
	var theme: Dictionary = dungeons[theme_id(base, floor_number)]
	var d := theme.duplicate(true)
	for key in ["piano_speciale", "piani_propri", "richiede", "richiede_missione", "guardiani", "premio", "buio", "tana"]:
		d.erase(key)
	for key in ["name", "descrizione", "infinito", "nemici_per_piano", "max_gruppo", "temi", "nemici_ridotti", "guardiani_ridotti", "recupero"]:
		if base.has(key):
			d[key] = base[key]
	# niente ultimo piano: si scende finché si regge
	d["piani"] = floor_number + 1000
	var kinds := {}
	for kind in theme["nemici"]:
		kinds[kind] = 1
	d["nemici"] = kinds
	# nei primi piani si combatte un nemico alla volta
	if floor_number < int(base.get("gruppi_dal_piano", 1)):
		d["max_gruppo"] = 1
	d["livello_base"] = enemy_level(base, floor_number)
	d["livello_per_piano"] = 0.0
	if has_guardian(floor_number):
		var options: Array = theme.get("guardiani", [])
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var source: Dictionary = options[rng.randi_range(0, options.size() - 1)]
		var escort: Array = source.get("scorta", [])
		d["guardiani"] = [{
			"piano": floor_number,
			"nemico": source["nemico"],
			"scorta": escort.slice(0, int(base.get("scorta_guardiano", 1))),
			"livelli_extra": int(base.get("livelli_guardiano", 1)),
			"sulla_scala": true,
			"annuncio": "Un guardiano del pozzo custodisce la scala.",
		}]
	return d


## Quanto è "avanti" un pezzo di equipaggiamento: il dungeon (in ordine) dopo cui si compra o il cui
## guardiano lo lascia. I pezzi della Bottega di partenza valgono 0.
static func gear_tier(id: String, dungeons: Dictionary, order: Array) -> int:
	var piece := Equipment.piece(id)
	var needs := String(piece.get("richiede", ""))
	if needs != "":
		return order.find(needs) + 1
	var guardian := String(piece.get("guardiano", ""))
	for i in order.size():
		for g in dungeons[order[i]].get("guardiani", []):
			if String(g["nemico"]) == guardian:
				return i
	return 0


## Il pezzo che lascia il guardiano del piano: uno a caso tra i più forti che il tratto raggiunto
## permette, non già indossato. "" se non ce ne sono più.
static func gear_reward(base: Dictionary, dungeons: Dictionary, worn: Dictionary, floor_number: int, seed_value: int) -> String:
	var order: Array = base["temi"]
	var reached := floor_number / BAND
	var candidates: Array[String] = []
	for id in Equipment.ids():
		if id in worn.values() or gear_tier(id, dungeons, order) > reached:
			continue
		candidates.append(id)
	if candidates.is_empty():
		return ""
	candidates.sort_custom(func(a: String, b: String) -> bool:
		var ta := gear_tier(a, dungeons, order)
		var tb := gear_tier(b, dungeons, order)
		return ta > tb if ta != tb else a < b)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return candidates[rng.randi_range(0, mini(3, candidates.size() - 1))]
