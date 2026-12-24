class_name Chatter
extends RefCounted
## Le chiacchiere in cammino (logica pura, dati in data/chiacchiere.json): arrivati su un piano
## nuovo, a volte due o tre della squadra si scambiano qualche battuta nei fumetti, senza fermare
## il gioco. Una chiacchierata vale solo se chi parla è in squadra, e si sente una volta sola.


## Le chiacchiere che possono partire adesso in `dungeon`: tutti quelli che parlano sono in `party`,
## non si sono già sentite, la condizione "quando" (facoltativa) è vera per `holds` e "fino_a"
## (facoltativa: da lì in poi la chiacchierata non ha più senso) non lo è ancora.
static func available(dungeon: String, party: Array, heard: Dictionary, holds: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c in GameData.chatter():
		if not dungeon in c["dove"] or heard.has(c["id"]):
			continue
		if c.has("quando") and not holds.call(String(c["quando"])):
			continue
		if c.has("fino_a") and holds.call(String(c["fino_a"])):
			continue
		if (c["battute"] as Array).all(func(line: Array) -> bool: return line[0] in party):
			result.append(c)
	return result


## La chiacchierata di questo piano, o {} se non ce n'è. Chi ha una condizione passa davanti (parla
## di qualcosa appena successo); tra le altre sceglie il seme.
static func pick(options: Array[Dictionary], seed_value: int) -> Dictionary:
	if options.is_empty():
		return {}
	var urgent := options.filter(func(c: Dictionary) -> bool: return c.has("quando"))
	var pool: Array = urgent if not urgent.is_empty() else options
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return pool[rng.randi_range(0, pool.size() - 1)]
