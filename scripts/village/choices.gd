class_name Choices
extends RefCounted
## Le scelte della storia (logica pura; testi ed effetti in data/scelte.json, risposte date in
## GameState.choices: id della scelta -> id dell'opzione). Nelle scene (storia.json e i dialoghi dei
## guardiani in dungeons.json) una scelta è una battuta [chi risponde, {"scelta": id}]: l'opzione
## scelta è la frase che dice. Il quarto elemento di una battuta è la sua condizione, come
## "scelta:cugino:gara": se è falsa la battuta si salta.


static func info(id: String) -> Dictionary:
	return GameData.choices().get(id, {})


static func options(id: String) -> Array:
	return info(id).get("opzioni", [])


static func option(id: String, picked: String) -> Dictionary:
	for o in options(id):
		if o["id"] == picked:
			return o
	return {}


## L'id della scelta che questa battuta chiede, "" se è una battuta normale.
static func asked(line: Array) -> String:
	return String(line[1].get("scelta", "")) if line.size() > 1 and line[1] is Dictionary else ""


## La condizione di una battuta ("sempre" se non ne ha).
static func condition(line: Array) -> String:
	return String(line[3]) if line.size() > 3 else "sempre"


## Vero se la battuta può ancora capitare quando la scena comincia: la sua condizione è vera, oppure
## dipende da una scelta che si fa nella scena stessa.
static func may_play(line: Array, lines: Array, holds: Callable) -> bool:
	var when := condition(line)
	if holds.call(when):
		return true
	return lines.any(func(other: Array) -> bool: return asked(other) != "" and when.contains("scelta:%s:" % asked(other)))


## Una scena già raccontata, da rileggere: solo le battute dette davvero, con la risposta data al
## posto della scelta. Se la scena si è vista prima che la scelta esistesse vale la prima opzione.
static func told(lines: Array, picks: Dictionary, holds: Callable) -> Array:
	var assumed := picks.duplicate()
	for line in lines:
		var id := asked(line)
		if id != "" and not assumed.has(id):
			assumed[id] = options(id)[0]["id"]
	var result := []
	for line in lines:
		var id := asked(line)
		if not holds.call(condition(line), assumed):
			continue
		if id == "":
			result.append(line)
			continue
		var said := option(id, String(assumed[id]))
		result.append([line[0], said["testo"], said.get("espressione", "normale")])
	return result
