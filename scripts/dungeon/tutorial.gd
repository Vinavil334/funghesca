class_name Tutorial
extends RefCounted
## Il primo piano guidato (logica pura, passi in data/tutorial.json): Porcino insegna ad Amanita il
## combattimento sulla mappa mentre si gioca, un passo alla volta, quando serve; poi, un piano alla
## volta, come si cresce (corpo, Micelio, legami), anche dentro i pannelli (PanelGuide). Ogni passo si
## vede una volta sola per partita (`seen` è GameState.tutorial_seen) e resta negli Appunti del diario.
## Chi chiama dice cosa sta succedendo (fire) e mostra fumetto e bigliettino del passo che parte.

var steps: Array = []
## id del passo -> true (lo stesso dizionario di GameState.tutorial_seen).
var seen: Dictionary
## Turni del capo durante gli scontri da quando si gioca (contati da fire("turno")).
var turn := 0
## id del passo -> turno in cui è partito (solo in questa spedizione).
var _fired_at := {}
var _last_turn := -100
## In questo piano c'è già stata una lezione (campo "lezione"): le altre aspettano il prossimo.
var _lesson_given := false


func _init(data: Dictionary, seen_steps: Dictionary) -> void:
	steps = data.get("passi", [])
	seen = seen_steps


## Il tutorial vale per questa partita? Sì se è cominciata con lui (un salvataggio vecchio, già
## avanti, non lo vede), mai nel Pozzo.
static func active(seen_steps: Dictionary, completed: Dictionary, endless: bool) -> bool:
	return not endless and (not seen_steps.is_empty() or completed.is_empty())


func new_floor() -> void:
	_lesson_given = false


## C'è ancora un passo che può partire da `trigger`?
func waiting(trigger: String) -> bool:
	return steps.any(func(step: Dictionary) -> bool:
		return String(step["quando"]) == trigger and not seen.has(String(step["id"])))


## Succede `trigger` ("quando" nei dati) con le condizioni del momento in `flags` (vita_bassa,
## compagni, nutrienti...: true se valgono). Restituisce il passo che parte
## (e lo segna visto), o {} se non tocca a nessuno.
func fire(trigger: String, flags := {}) -> Dictionary:
	if trigger == "turno":
		turn += 1
		# al massimo un passo ogni due turni del capo: il tempo di leggere e provare
		if turn - _last_turn < 2:
			return {}
	for step in steps:
		var id := String(step["id"])
		if seen.has(id) or String(step["quando"]) != trigger:
			continue
		var known := String(step.get("saputo", ""))
		if known != "" and flags.get(known, false):
			seen[id] = true
			continue
		if step.get("lezione", false) and _lesson_given:
			continue
		var need := String(step.get("richiede", ""))
		if need != "" and not flags.get(need, false):
			continue
		var before := String(step.get("dopo", ""))
		if before != "":
			if not seen.has(before):
				continue
			if _fired_at.has(before) and turn - int(_fired_at[before]) < int(step.get("attesa", 0)):
				continue
		seen[id] = true
		_fired_at[id] = turn
		_last_turn = turn
		if step.get("lezione", false):
			_lesson_given = true
		return step
	return {}


func finished() -> bool:
	for step in steps:
		if not seen.has(String(step["id"])):
			return false
	return true


## I passi già visti, nell'ordine dei dati, per gli Appunti del diario.
static func notes(data: Dictionary, seen_steps: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for step in data.get("passi", []):
		if seen_steps.has(String(step["id"])):
			result.append(step)
	return result
