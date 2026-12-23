class_name Bonds
extends RefCounted
## I legami: il filo di micelio che cresce tra due eroi che combattono fianco a fianco. Non si
## comprano: ogni nemico battuto insieme li ispessisce. Logica pura; i dati sono in
## data/legami.json, lo stato in GameState.bonds ({"amanita+porcino": nemici battuti insieme}).
##
## Un legame ha tre gradi: filo (un po' di una statistica), treccia (il doppio), intreccio (anche
## un tratto). Vale per tutti e due, ma solo quando sono tutti e due in squadra.

const STEPS := [12, 60, 160]
const STEP_NAMES := ["Filo", "Treccia", "Intreccio"]


## La chiave di una coppia, sempre nello stesso ordine.
static func key(a: String, b: String) -> String:
	return a + "+" + b if GameData.bonds().has(a + "+" + b) else b + "+" + a


static func info(a: String, b: String) -> Dictionary:
	return GameData.bonds().get(key(a, b), {})


static func count(bonds: Dictionary, a: String, b: String) -> int:
	return int(bonds.get(key(a, b), 0))


## Grado del legame: 0 (ancora niente) - 3.
static func grade(bonds: Dictionary, a: String, b: String) -> int:
	var n := count(bonds, a, b)
	var g := 0
	for step in STEPS:
		if n >= step:
			g += 1
	return g


## Quello che un legame dà a ognuno dei due a un certo grado: {"bonus", "tratti"}.
static func gift(a: String, b: String, at_grade: int) -> Dictionary:
	var data := info(a, b)
	var bonus := {}
	for stat in data.get("bonus", {}):
		if at_grade > 0:
			bonus[stat] = int(data["bonus"][stat]) * mini(at_grade, 2)
	return {"bonus": bonus, "tratti": data.get("tratti", {}) if at_grade >= 3 else {}}


## Statistica in più di `hero` dai legami con chi è in squadra con lui.
static func bonus(bonds: Dictionary, party: Array, hero: String, stat: String) -> int:
	var total := 0
	if not hero in party:
		return 0
	for other in party:
		if other != hero:
			total += int(gift(hero, other, grade(bonds, hero, other))["bonus"].get(stat, 0))
	return total


## Dà a un eroe già pronto statistiche e tratti dei suoi legami con la squadra.
static func apply(bonds: Dictionary, party: Array, c: Combatant) -> void:
	var hp := bonus(bonds, party, c.id, "vigore")
	c.max_hp += hp
	c.hp += hp
	var sap := bonus(bonds, party, c.id, "linfa")
	c.max_linfa += sap
	c.linfa += sap
	c.forza += bonus(bonds, party, c.id, "forza")
	c.cappello += bonus(bonds, party, c.id, "cappello")
	c.spora += bonus(bonds, party, c.id, "spora")
	c.ifa += bonus(bonds, party, c.id, "ifa")
	for other in party:
		if other != c.id:
			Traits.add(c.traits, gift(c.id, other, grade(bonds, c.id, other))["tratti"])


## La squadra ha battuto `foes` nemici insieme: i legami crescono. Restituisce le coppie che sono
## salite di grado ([[a, b, grado], ...]).
static func grow(bonds: Dictionary, party: Array, foes: int) -> Array:
	var risen := []
	for i in party.size():
		for j in range(i + 1, party.size()):
			var a := String(party[i])
			var b := String(party[j])
			if info(a, b).is_empty():
				continue
			var before := grade(bonds, a, b)
			bonds[key(a, b)] = count(bonds, a, b) + foes
			var now := grade(bonds, a, b)
			if now > before:
				risen.append([a, b, now])
	return risen


## Una partita salvata prima dei legami: chi ha già combattuto insieme non riparte da zero. Dai
## nemici battuti del bestiario, metà a chi è in squadra e una fetta più piccola agli altri.
static func seed_from_history(bonds: Dictionary, recruited: Array, party: Array, beaten: int) -> void:
	for i in recruited.size():
		for j in range(i + 1, recruited.size()):
			var a := String(recruited[i])
			var b := String(recruited[j])
			if info(a, b).is_empty():
				continue
			var together: bool = a in party and b in party
			bonds[key(a, b)] = mini(beaten / 2, STEPS[2] - 20) if together else mini(beaten / 6, STEPS[1] - 10)
