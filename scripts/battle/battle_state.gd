class_name BattleState
extends RefCounted
## Battaglia a turni con linea di iniziativa, senza nodi né grafica.
## Ogni combattente ha un'attesa (wait): agisce chi arriva per primo a zero,
## poi l'azione scelta gli aggiunge un'attesa proporzionale al suo costo e inversa all'Ifa.
## Stesso seme, stesse scelte: stessa battaglia.

var combatants: Array[Combatant] = []
var actions: Dictionary
var rng := RandomNumberGenerator.new()
var turn_count := 0


func _init(heroes: Array[Combatant], enemies: Array[Combatant], seed_value: int, action_data: Dictionary = {}) -> void:
	rng.seed = seed_value
	actions = action_data if not action_data.is_empty() else GameData.actions()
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
	var enemies: Array[Combatant] = []
	for id in enemy_ids:
		enemies.append(Combatant.from_data(id, data["enemies"][id], Combatant.Side.ENEMIES))
	return BattleState.new(heroes, enemies, seed_value)


func alive(side: Combatant.Side) -> Array[Combatant]:
	var result: Array[Combatant] = []
	for c in combatants:
		if c.side == side and c.is_alive():
			result.append(c)
	return result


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
	return actor.linfa >= int(actions[action_id].get("linfa", 0))


## Esegue un'azione e restituisce cosa è successo, per la grafica e il registro.
func perform(actor: Combatant, action_id: String, target: Combatant) -> Dictionary:
	var action: Dictionary = actions[action_id]
	var result := {"actor": actor, "action": action_id, "target": target, "damage": 0, "defeated": false}
	actor.linfa -= int(action.get("linfa", 0))
	actor.guarding = false
	if action.get("riparo", false):
		actor.guarding = true
		result["target"] = actor
	else:
		var raw := actor.forza * float(action["potenza"]) * rng.randf_range(0.85, 1.15) - target.cappello * 0.5
		var damage := maxi(1, roundi(raw))
		if target.guarding:
			damage = maxi(1, damage / 2)
			target.guarding = false
		target.hp = maxi(0, target.hp - damage)
		result["damage"] = damage
		result["defeated"] = not target.is_alive()
	actor.wait += actor.delay_for(float(action["costo"]))
	return result


## Scelta dei nemici: colpiscono l'eroe con meno vita; ogni tanto un colpo pesante se lo conoscono.
func choose_enemy_move(actor: Combatant) -> Dictionary:
	var targets := alive(Combatant.Side.HEROES)
	targets.sort_custom(func(a: Combatant, b: Combatant) -> bool: return a.hp < b.hp)
	var action_id := "attacca"
	if actor.action_ids.has("colpo_pesante") and can_use(actor, "colpo_pesante") and rng.randf() < 0.3:
		action_id = "colpo_pesante"
	return {"action": action_id, "target": targets[0]}


func total_xp() -> int:
	var total := 0
	for c in combatants:
		if c.side == Combatant.Side.ENEMIES:
			total += c.xp
	return total
