class_name BattleState
extends RefCounted
## Battaglia a turni con linea di iniziativa, senza nodi né grafica.
## Ogni combattente ha un'attesa (wait): agisce chi arriva per primo a zero,
## poi l'azione scelta gli aggiunge un'attesa proporzionale al suo costo e inversa all'Ifa.
## Stesso seme, stesse scelte: stessa battaglia.
##
## Ogni azione restituisce una lista di eventi (Dictionary con "type") che la grafica
## mette in scena: damage, heal, linfa, status, delay, guard, defeated, expired.

const MAX_SPORE := 5

var combatants: Array[Combatant] = []
var actions: Dictionary
var items: Dictionary
var rng := RandomNumberGenerator.new()
var turn_count := 0
## Spore della squadra: si guadagnano attaccando, si spendono per le abilità forti.
var spore := 0
## Zaino della squadra: id oggetto -> quantità. Condiviso con GameState: lo modifichiamo direttamente.
var inventory: Dictionary = {}


func _init(heroes: Array[Combatant], enemies: Array[Combatant], seed_value: int, action_data: Dictionary = {}, item_data: Dictionary = {}) -> void:
	rng.seed = seed_value
	actions = action_data if not action_data.is_empty() else GameData.actions()
	items = item_data if not item_data.is_empty() else GameData.items()
	combatants.append_array(heroes)
	combatants.append_array(enemies)
	for c in combatants:
		# primo turno: metà di un'attesa normale, con un piccolo scarto per non avere pareggi fissi
		c.wait = c.delay_for(100) * 0.5 + rng.randf_range(0.0, 2.0)


## Crea la squadra e i nemici dai dati in data/combatants.json.
static func from_ids(party_ids: Array, enemy_ids: Array, seed_value: int) -> BattleState:
	var data := GameData.combatants()
	var heroes: Array[Combatant] = []
	for id in party_ids:
		heroes.append(Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES))
	return with_party(heroes, enemy_ids, seed_value)


## Come from_ids, ma con una squadra già pronta (PV e linfa attuali).
static func with_party(heroes: Array[Combatant], enemy_ids: Array, seed_value: int) -> BattleState:
	var data := GameData.combatants()
	var enemies: Array[Combatant] = []
	for id in enemy_ids:
		enemies.append(Combatant.from_data(id, data["enemies"][id], Combatant.Side.ENEMIES))
	return BattleState.new(heroes, enemies, seed_value)


func alive(side: int) -> Array[Combatant]:
	var result: Array[Combatant] = []
	for c in combatants:
		if c.side == side and c.is_alive():
			result.append(c)
	return result


func opponents_of(c: Combatant) -> int:
	return Combatant.Side.ENEMIES if c.side == Combatant.Side.HEROES else Combatant.Side.HEROES


## "win", "lose" oppure "" se la battaglia continua.
func outcome() -> String:
	if alive(Combatant.Side.ENEMIES).is_empty():
		return "win"
	if alive(Combatant.Side.HEROES).is_empty():
		return "lose"
	return ""


## Fa scorrere il tempo fino al prossimo combattente e lo restituisce.
func next_actor() -> Combatant:
	var best: Combatant = null
	for c in combatants:
		if c.is_alive() and (best == null or c.wait < best.wait - 0.0001):
			best = c
	var elapsed := best.wait
	for c in combatants:
		if c.is_alive():
			c.wait -= elapsed
	turn_count += 1
	return best


## Effetti di inizio turno (veleno, stati che scadono). Può mettere fuori combattimento.
func start_turn(actor: Combatant) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if actor.statuses.has("veleno"):
		var poison: Dictionary = actor.statuses["veleno"]
		var dmg := mini(actor.hp, int(poison["danno"]))
		actor.hp -= dmg
		events.append({"type": "damage", "target": actor, "amount": dmg, "source": "veleno"})
		if not actor.is_alive():
			events.append({"type": "defeated", "target": actor})
	for name in actor.statuses.keys():
		var st: Dictionary = actor.statuses[name]
		st["turni"] = int(st["turni"]) - 1
		if st["turni"] <= 0:
			actor.statuses.erase(name)
			events.append({"type": "expired", "target": actor, "status": name})
	return events


## I prossimi `count` turni previsti, supponendo che tutti usino azioni di costo normale.
## Serve alla linea di iniziativa sullo schermo.
func preview_order(count: int) -> Array[Combatant]:
	var waits := {}
	for c in combatants:
		if c.is_alive():
			waits[c] = c.wait
	var order: Array[Combatant] = []
	while order.size() < count and not waits.is_empty():
		var best: Combatant = null
		for c in waits:
			if best == null or waits[c] < waits[best] - 0.0001:
				best = c
		order.append(best)
		waits[best] += best.delay_for(100)
	return order


func can_use(actor: Combatant, action_id: String) -> bool:
	var action: Dictionary = actions[action_id]
	if actor.linfa < int(action.get("linfa", 0)):
		return false
	if actor.side == Combatant.Side.HEROES and spore < int(action.get("spore", 0)):
		return false
	return true


## A chi può essere rivolta un'azione o un oggetto con quel tipo di bersaglio.
func valid_targets(actor: Combatant, target_kind: String) -> Array[Combatant]:
	match target_kind:
		"nemico", "tutti_nemici":
			return alive(opponents_of(actor))
		"alleato", "tutti_alleati":
			return alive(actor.side)
		_:
			return [actor] as Array[Combatant]


## Esegue un'azione. `target` serve solo per i bersagli singoli.
func perform(actor: Combatant, action_id: String, target: Combatant) -> Array[Dictionary]:
	var action: Dictionary = actions[action_id]
	var events: Array[Dictionary] = [{"type": "action", "actor": actor, "action": action_id, "name": action["name"]}]
	actor.linfa -= int(action.get("linfa", 0))
	if actor.side == Combatant.Side.HEROES:
		spore = maxi(0, spore - int(action.get("spore", 0)))
	actor.guarding = false
	if action.get("riparo", false):
		actor.guarding = true
		events.append({"type": "guard", "target": actor})
	else:
		for t in _resolve_targets(actor, String(action["bersaglio"]), target):
			if float(action.get("potenza", 0.0)) > 0.0:
				events.append_array(_hit(actor, t, float(action["potenza"])))
			if t.is_alive():
				events.append_array(_apply_effects(t, action.get("effetti", {})))
	if actor.side == Combatant.Side.HEROES and action.has("spore_gain"):
		spore = mini(MAX_SPORE, spore + int(action["spore_gain"]))
	actor.wait += actor.delay_for(float(action["costo"]))
	return events


## Usa un oggetto dello zaino. Consuma l'oggetto e un turno corto.
func use_item(actor: Combatant, item_id: String, target: Combatant) -> Array[Dictionary]:
	var item: Dictionary = items[item_id]
	var events: Array[Dictionary] = [{"type": "action", "actor": actor, "action": "usa_oggetto", "name": item["name"], "item": item_id}]
	inventory[item_id] = int(inventory.get(item_id, 0)) - 1
	if inventory[item_id] <= 0:
		inventory.erase(item_id)
	actor.guarding = false
	for t in _resolve_targets(actor, String(item["bersaglio"]), target):
		if item.has("danno"):
			events.append_array(_raw_damage(t, int(item["danno"])))
		if t.is_alive():
			events.append_array(_apply_effects(t, item.get("effetti", {})))
	actor.wait += actor.delay_for(float(actions["usa_oggetto"]["costo"]))
	return events


## Effetti di un oggetto fuori dalla battaglia (sulla mappa): solo cure e linfa.
static func apply_item_outside(item: Dictionary, target: Combatant) -> Array[Dictionary]:
	return _apply_effects(target, item.get("effetti", {}))


## Scelta dei nemici: colpiscono l'eroe con meno vita; a volte usano un'altra mossa che conoscono.
func choose_enemy_move(actor: Combatant) -> Dictionary:
	var targets := alive(opponents_of(actor))
	targets.sort_custom(func(a: Combatant, b: Combatant) -> bool: return a.hp < b.hp)
	var options: Array[String] = []
	for id in actor.action_ids:
		if id != "attacca" and can_use(actor, id):
			options.append(id)
	var action_id := "attacca"
	if not options.is_empty() and rng.randf() < 0.35:
		action_id = options[rng.randi_range(0, options.size() - 1)]
	return {"action": action_id, "target": targets[0]}


func total_ghiande() -> int:
	var total := 0
	for c in combatants:
		if c.side == Combatant.Side.ENEMIES:
			total += c.ghiande
	return total


func total_xp() -> int:
	var total := 0
	for c in combatants:
		if c.side == Combatant.Side.ENEMIES:
			total += c.xp
	return total


# ------------------------------------------------------------------ interni

func _resolve_targets(actor: Combatant, kind: String, target: Combatant) -> Array[Combatant]:
	match kind:
		"tutti_nemici", "tutti_alleati":
			return valid_targets(actor, kind)
		"sé":
			return [actor] as Array[Combatant]
		_:
			return [target] as Array[Combatant]


func _hit(actor: Combatant, target: Combatant, power: float) -> Array[Dictionary]:
	var raw := actor.forza * power * rng.randf_range(0.85, 1.15) - target.defense() * 0.5
	var damage := maxi(1, roundi(raw))
	if target.guarding:
		damage = maxi(1, damage / 2)
		target.guarding = false
	return _raw_damage(target, damage)


func _raw_damage(target: Combatant, damage: int) -> Array[Dictionary]:
	target.hp = maxi(0, target.hp - damage)
	var events: Array[Dictionary] = [{"type": "damage", "target": target, "amount": damage}]
	if not target.is_alive():
		target.statuses.clear()
		events.append({"type": "defeated", "target": target})
	return events


static func _apply_effects(target: Combatant, effects: Dictionary) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if effects.has("cura_veleno") and target.statuses.has("veleno"):
		target.statuses.erase("veleno")
		events.append({"type": "expired", "target": target, "status": "veleno"})
	if effects.has("cura"):
		events.append({"type": "heal", "target": target, "amount": target.heal(int(effects["cura"]))})
	if effects.has("linfa_rec"):
		events.append({"type": "linfa", "target": target, "amount": target.restore_linfa(int(effects["linfa_rec"]))})
	if effects.has("veleno"):
		target.statuses["veleno"] = {"turni": int(effects["veleno"]["turni"]), "danno": int(effects["veleno"]["danno"])}
		events.append({"type": "status", "target": target, "status": "veleno"})
	if effects.has("difesa"):
		target.statuses["difesa"] = {"turni": int(effects["difesa"]["turni"]), "valore": int(effects["difesa"]["valore"])}
		events.append({"type": "status", "target": target, "status": "difesa"})
	if effects.has("ritardo"):
		target.wait += float(effects["ritardo"])
		target.statuses["lento"] = {"turni": 1}
		events.append({"type": "delay", "target": target, "amount": float(effects["ritardo"])})
	return events
