class_name Progression
extends RefCounted
## Livelli, esperienza e punti Nutrienti. Logica pura, i numeri del bilanciamento stanno qui.
## Il progresso di un eroe è un Dictionary: {"level", "xp", "nutrienti", "bonus": {statistica: punti}}.

const NUTRIENTI_PER_LEVEL := 3
const STATS := ["vigore", "linfa", "forza", "cappello", "ifa"]
## Quanto vale un punto Nutrienti in ogni statistica.
const POINT_VALUE := {"vigore": 3, "linfa": 2, "forza": 1, "cappello": 1, "ifa": 1}


static func new_progress() -> Dictionary:
	return {"level": 1, "xp": 0, "nutrienti": 0, "bonus": {}}


## Esperienza che serve per passare dal livello `level` al successivo.
static func xp_to_next(level: int) -> int:
	return 10 + level * 8


## Aggiunge esperienza; restituisce quanti livelli sono stati guadagnati.
static func add_xp(progress: Dictionary, amount: int) -> int:
	progress["xp"] = int(progress["xp"]) + amount
	var gained := 0
	while int(progress["xp"]) >= xp_to_next(int(progress["level"])):
		progress["xp"] = int(progress["xp"]) - xp_to_next(int(progress["level"]))
		progress["level"] = int(progress["level"]) + 1
		progress["nutrienti"] = int(progress["nutrienti"]) + NUTRIENTI_PER_LEVEL
		gained += 1
	return gained


## Spende un punto Nutrienti su una statistica. Falso se non ci sono punti.
static func spend_point(progress: Dictionary, stat: String) -> bool:
	if int(progress["nutrienti"]) <= 0 or not stat in STATS:
		return false
	progress["nutrienti"] = int(progress["nutrienti"]) - 1
	var bonus: Dictionary = progress["bonus"]
	bonus[stat] = int(bonus.get(stat, 0)) + 1
	return true


## Rimette tutti i punti spesi a disposizione (all'Anello delle fate).
static func refund(progress: Dictionary) -> void:
	var total := 0
	for stat in progress["bonus"]:
		total += int(progress["bonus"][stat])
	progress["bonus"] = {}
	progress["nutrienti"] = int(progress["nutrienti"]) + total


## Valore di una statistica: base + crescita per livello + punti Nutrienti.
static func stat_value(data: Dictionary, progress: Dictionary, stat: String) -> int:
	var base := int(data[stat])
	var growth := int(data.get("crescita", {}).get(stat, 0)) * (int(progress.get("level", 1)) - 1)
	var bonus := int(progress.get("bonus", {}).get(stat, 0)) * int(POINT_VALUE[stat])
	return base + growth + bonus
