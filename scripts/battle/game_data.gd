class_name GameData
extends RefCounted
## Lettura dei dati di gioco da data/*.json. Statico e senza autoload,
## così lo usano anche i test lanciati con --script.

static var _cache: Dictionary = {}


static func load_json(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s non è un oggetto JSON valido" % path)
		return {}
	# nella lingua scelta (vedi Lang): le frasi si traducono, gli id restano
	parsed = Lang.translate_data(parsed)
	_cache[path] = parsed
	return parsed


## Dimentica i dati letti: si rileggono (per esempio dopo un cambio di lingua).
static func clear_cache() -> void:
	_cache.clear()


## Gli eroi portano con sé il loro Micelio delle abilità (data/miceli.json) sotto "micelio".
static func combatants() -> Dictionary:
	var data := load_json("res://data/combatants.json")
	if not data.has("_micelio_unito"):
		var trees := load_json("res://data/miceli.json")
		for id in data.get("heroes", {}):
			data["heroes"][id]["micelio"] = trees.get(id, {})
		data["_micelio_unito"] = true
	return data


static func trees() -> Dictionary:
	return load_json("res://data/miceli.json")


## I legami tra gli eroi (Bonds).
static func bonds() -> Dictionary:
	return load_json("res://data/legami.json")


static func actions() -> Dictionary:
	return load_json("res://data/actions.json")


static func items() -> Dictionary:
	return load_json("res://data/items.json")


static func dungeons() -> Dictionary:
	return load_json("res://data/dungeons.json")


## Atmosfere, trappole, la mercante e la stanza d'ambra dei piani (FloorEvents).
static func events() -> Dictionary:
	return load_json("res://data/eventi.json")


## Le chiacchiere in cammino (Chatter).
static func chatter() -> Array:
	return load_json("res://data/chiacchiere.json").get("chiacchiere", [])


static func upgrades() -> Dictionary:
	return load_json("res://data/migliorie.json")


static func tutorial() -> Dictionary:
	return load_json("res://data/tutorial.json")


static func missions() -> Dictionary:
	return load_json("res://data/missioni.json")


static func villagers() -> Dictionary:
	return load_json("res://data/abitanti.json")["abitanti"]


## Come gli abitanti reagiscono all'ultima spedizione, alla squadra e alla stagione (VillageNews).
static func reactions() -> Dictionary:
	return load_json("res://data/reazioni.json")["abitanti"]


static func story() -> Dictionary:
	return load_json("res://data/storia.json")


## Le scelte della storia (Choices).
static func choices() -> Dictionary:
	return load_json("res://data/scelte.json")["scelte"]


## Gli id dei dungeon, nell'ordine di dungeons.json (senza le note).
static func dungeon_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in dungeons():
		if not String(id).begins_with("_"):
			ids.append(String(id))
	return ids


static func village() -> Dictionary:
	return load_json("res://data/village.json")


static func enemy_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in combatants()["enemies"]:
		ids.append(id)
	ids.sort()
	return ids


static func equipment() -> Dictionary:
	return load_json("res://data/equipaggiamento.json")
