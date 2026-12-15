class_name Combatant
extends RefCounted
## Un partecipante alla battaglia, eroe o nemico.

enum Side { HEROES, ENEMIES }

var id: String
var name: String
var side: Side
var sprite_path: String
var max_hp: int
var hp: int
var max_linfa: int
var linfa: int
var forza: int
var cappello: int
var ifa: int
var action_ids: Array[String] = []
var xp: int = 0
var ghiande: int = 0
var level: int = 1
## Tick mancanti al prossimo turno: agisce chi arriva per primo a zero.
var wait: float = 0.0
## Riparo attivo: dimezza il prossimo danno ricevuto.
var guarding := false
## Stati attivi: nome -> {"turni": int, ...}. Nomi: "veleno" (danno), "difesa" (valore), "lento".
var statuses: Dictionary = {}


static func from_data(entry_id: String, data: Dictionary, entry_side: int, progress: Dictionary = {}) -> Combatant:
	var c := Combatant.new()
	var stats := {}
	for stat in Progression.STATS:
		stats[stat] = Progression.stat_value(data, progress, stat) if data.has(stat) else 0
	c.id = entry_id
	c.name = data["name"]
	c.side = entry_side as Side
	c.sprite_path = data.get("sprite", "")
	c.max_hp = stats["vigore"]
	c.hp = c.max_hp
	c.max_linfa = stats["linfa"]
	c.linfa = c.max_linfa
	c.forza = stats["forza"]
	c.cappello = stats["cappello"]
	c.ifa = maxi(1, stats["ifa"])
	c.level = int(progress.get("level", 1))
	c.ghiande = int(data.get("ghiande", 0))
	for a in data.get("actions", ["attacca"]):
		c.action_ids.append(String(a))
	c.xp = int(data.get("xp", 0))
	return c


func is_alive() -> bool:
	return hp > 0


## Cappello con i bonus degli stati.
func defense() -> int:
	return cappello + int(statuses.get("difesa", {}).get("valore", 0))


func heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + amount)
	return hp - before


func restore_linfa(amount: int) -> int:
	var before := linfa
	linfa = mini(max_linfa, linfa + amount)
	return linfa - before


## Tick che un'azione di costo `cost` aggiunge prima del prossimo turno.
func delay_for(cost: float) -> float:
	return cost * 10.0 / ifa
