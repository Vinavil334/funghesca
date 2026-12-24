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
## Spora: potenza di stati, cure e abilità di spore.
var spora: int
var ifa: int
var action_ids: Array[String] = []
var xp: int = 0
var ghiande: int = 0
var level: int = 1
## "" per i nemici normali, "mini" o "boss" per i guardiani.
var rank := ""
## Probabilità di usare una mossa speciale invece di Attacca (solo nemici).
var aggressiveness := 0.35
## Seconda fase dei guardiani: {soglia, effetti, mosse, messaggio}. Vuoto = nessuna.
var phase2: Dictionary = {}
var phase2_done := false
## La regola propria di un guardiano sulla mappa (campo "regola", vedi GuardianRules).
var rule: Dictionary = {}
## Chi lo protegge: finché uno di loro è in piedi, i colpi non lo toccano.
var wards: Array[Combatant] = []
## Di quanto colpisce più forte (o meno), in percentuale: la muffa del Grigiore.
var might := 0
## Moltiplicatori del danno per elemento: {"fuoco": 1.5} = prende il 50% in più dal fuoco.
var weaknesses: Dictionary = {}
## Tick mancanti al prossimo turno: agisce chi arriva per primo a zero.
var wait: float = 0.0
## Riparo attivo: dimezza il prossimo danno ricevuto.
var guarding := false
## Stati attivi: nome -> {"turni": int, ...}. Nomi: "veleno" (danno), "difesa" (valore),
## "forza_su" (valore), "ifa_su" (valore), "brucia" (danno), "esca" (attira i colpi dei nemici), "lento".
var statuses: Dictionary = {}
## Tratti (solo eroi): {"rigenera": 2, "spine": 3, ...}, da corpo, Micelio, equipaggiamento e legami (vedi Traits).
var traits: Dictionary = {}
## Tratto "resiste": quante volte può ancora restare in piedi in questo scontro.
var stands_left := 0
## Tratto "apertura": non ha ancora colpito in questo scontro.
var fresh := false
## Tratto "riparo_inizio": il prossimo colpo fa metà danno, anche se nel frattempo agisce.
var covered := false
## Quante volte è già stato rallentato o spinto avanti da poco: ogni volta di fila conta la metà
## (BattleState.shift_amount), e a ogni suo turno se ne scorda una.
var slowed := 0
var hurried := 0


## Crea un combattente dai dati. Per gli eroi `progress` è il progresso completo (vedi Progression);
## per i nemici basta {"level": n}: statistiche, esperienza e ghiande crescono con il livello.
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
	c.spora = stats["spora"]
	c.ifa = maxi(1, stats["ifa"])
	c.level = int(progress.get("level", 1))
	c.ghiande = Progression.enemy_ghiande(data, c.level)
	c.xp = Progression.enemy_xp(data, c.level)
	c.rank = String(data.get("rango", ""))
	c.aggressiveness = float(data.get("aggressivita", 0.35))
	c.phase2 = data.get("fase2", {})
	c.rule = data.get("regola", {})
	c.weaknesses = data.get("debolezze", {})
	c.traits = Progression.traits(data, progress) if entry_side == Side.HEROES else {}
	if data.has("micelio"):
		c.action_ids = Progression.equipped(data, progress)
	else:
		for a in data.get("actions", ["attacca"]):
			c.action_ids.append(String(a))
	return c


## Il valore di un tratto (0 se non ce l'ha).
func trait_value(trait_name: String) -> int:
	return int(traits.get(trait_name, 0))


func is_alive() -> bool:
	return hp > 0


## Vero se qualcuno lo protegge ancora (Radice Madre con le sue radici).
func is_warded() -> bool:
	return wards.any(func(w: Combatant) -> bool: return w.is_alive())


## Quanto cambia la forza dei suoi colpi (in percentuale) per la sua regola: la muffa per terra, o
## le radici che proteggono ma tengono anche legati.
func rule_power() -> int:
	return might + (int(rule.get("forza_protetta", 0)) if is_warded() else 0)


## Cappello con i bonus degli stati.
func defense() -> int:
	return cappello + int(statuses.get("difesa", {}).get("valore", 0))


## La statistica che fa il danno di un'azione: "forza" (di base) o "spora", con i bonus degli stati.
func attack_stat(scale: String) -> int:
	if scale == "spora":
		return spora
	return forza + int(statuses.get("forza_su", {}).get("valore", 0))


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
	return cost * 10.0 / maxi(1, ifa + int(statuses.get("ifa_su", {}).get("valore", 0)))


## Moltiplicatore del danno di un elemento ("" = nessun elemento).
func weakness(element: String) -> float:
	return float(weaknesses.get(element, 1.0)) if element != "" else 1.0
