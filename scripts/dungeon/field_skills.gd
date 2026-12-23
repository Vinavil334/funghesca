class_name FieldSkills
extends RefCounted
## Abilità che servono anche fuori dal combattimento, sulla mappa del dungeon (tasto F).
## Un'abilità ha il campo "esplorazione" in actions.json: {effetto, passi}. Si usa se l'eroe
## è in squadra e l'ha imparata (anche se non è tra le 4 portate in battaglia), pagando la sua linfa
## (o esplorazione.linfa, per le abilità che in battaglia costano spore).
## Effetti: rivela_oggetti, rivela_scala, rivela_pianta, luce, intimidire, disfare, cura.


## Le abilità di esplorazione della squadra: [{hero, id, name, linfa, effect, steps, desc}].
static func options(party: Array[Combatant], learned_by_hero: Dictionary) -> Array[Dictionary]:
	var actions := GameData.actions()
	var result: Array[Dictionary] = []
	for hero in party:
		for id in learned_by_hero.get(hero.id, []):
			var action: Dictionary = actions[id]
			if not action.has("esplorazione"):
				continue
			result.append({
				"hero": hero, "id": String(id), "name": String(action["name"]),
				"linfa": int(action["esplorazione"].get("linfa", action.get("linfa", 0))),
				"effect": String(action["esplorazione"]["effetto"]),
				"steps": int(action["esplorazione"].get("passi", 0)),
				"desc": String(action.get("desc_esplorazione", action.get("desc", ""))),
			})
	return result


static func can_use(option: Dictionary) -> bool:
	var hero: Combatant = option["hero"]
	return hero.is_alive() and hero.linfa >= int(option["linfa"])


## Paga la linfa e applica quello che riguarda la squadra (la cura). Restituisce il messaggio;
## gli effetti sulla mappa (rivelare, luce, intimidire) li applica chi chiama, in base a option.effect.
static func use(option: Dictionary, party: Array[Combatant]) -> String:
	if not can_use(option):
		return Lang.t("%s non ha abbastanza linfa.") % option["hero"].name
	var hero: Combatant = option["hero"]
	hero.linfa -= int(option["linfa"])
	match String(option["effect"]):
		"cura":
			var amount := 12 + hero.spora / 2
			for c in party:
				if c.is_alive():
					c.hp = mini(c.max_hp, c.hp + amount)
			return Lang.t("%s: la squadra recupera %d PV.") % [option["name"], amount]
		"rivela_oggetti":
			return Lang.t("%s: gli oggetti del piano sono segnati sulla mappa.") % option["name"]
		"rivela_scala":
			return Lang.t("%s: la scala è segnata sulla mappa.") % option["name"]
		"rivela_pianta":
			return Lang.t("%s: le stanze del piano sono segnate sulla mappa.") % option["name"]
		"disfare":
			return Lang.t("%s: trappole e radici secche del piano marciscono.") % option["name"]
		"luce":
			return Lang.t("%s: il buio si dirada per tutto il piano.") % option["name"]
		"intimidire":
			return Lang.t("%s: per %d passi i nemici vi stanno alla larga.") % [option["name"], int(option["steps"])]
	return String(option["name"])
