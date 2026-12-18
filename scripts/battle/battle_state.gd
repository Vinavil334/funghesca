class_name BattleState
extends RefCounted
## Battaglia a turni con linea di iniziativa, senza nodi né grafica.
## Ogni combattente ha un'attesa (wait): agisce chi arriva per primo a zero,
## poi l'azione scelta gli aggiunge un'attesa proporzionale al suo costo e inversa all'Ifa.
## Stesso seme, stesse scelte: stessa battaglia.
##
## Ogni azione restituisce una lista di eventi (Dictionary con "type") che la grafica
## mette in scena: damage, heal, linfa, status, delay, guard, defeated, expired, phase.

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
## Minaccia di ogni eroe agli occhi dei nemici: danni fatti e cure date in questa battaglia.
var threat: Dictionary = {}
## Quanta parte del Cappello (difesa) del bersaglio si toglie da ogni colpo.
const DEFENSE_SHARE := 0.6
## Chi ha colpito per ultimo ogni nemico (il nemico tende a rispondergli).
var last_hit_by: Dictionary = {}
## Modalità facile (opzione): i nemici hanno meno vita, forza e spora ("facile" in combatants.json).
static var easy := false


func _init(heroes: Array[Combatant], enemies: Array[Combatant], seed_value: int, action_data: Dictionary = {}, item_data: Dictionary = {}) -> void:
	rng.seed = seed_value
	actions = action_data if not action_data.is_empty() else GameData.actions()
	items = item_data if not item_data.is_empty() else GameData.items()
	combatants.append_array(heroes)
	combatants.append_array(enemies)
	for c in combatants:
		# primo turno: metà di un'attesa normale, con un piccolo scarto per non avere pareggi fissi
		c.wait = c.delay_for(100) * 0.5 + rng.randf_range(0.0, 2.0)
		# equipaggiamento: radichette svelte (primo turno subito), spore in più per la squadra
		if c.traits.has("rapido_inizio"):
			c.wait = rng.randf_range(0.0, 1.0)
		spore = mini(MAX_SPORE, spore + int(c.traits.get("spore_inizio", 0)))


## Crea la squadra e i nemici dai dati in data/combatants.json.
static func from_ids(party_ids: Array, enemy_ids: Array, seed_value: int) -> BattleState:
	var data := GameData.combatants()
	var heroes: Array[Combatant] = []
	for id in party_ids:
		heroes.append(Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES))
	return with_party(heroes, enemy_ids, seed_value)


## Come from_ids, ma con una squadra già pronta (PV e linfa attuali).
## `enemy_level` = livello dei nemici (cresce con i piani del dungeon); `leader_bonus` = livelli in più
## solo per il primo nemico (il guardiano, quando c'è: la scorta resta al livello del piano).
## `soften` = moltiplicatori in più per vita, forza e spora dei nemici (il pozzo, dove si va da soli).
static func with_party(heroes: Array[Combatant], enemy_ids: Array, seed_value: int, enemy_level: int = 1, leader_bonus: int = 0, soften: Dictionary = {}) -> BattleState:
	var data := GameData.combatants()
	var enemies: Array[Combatant] = []
	for i in enemy_ids.size():
		var lv := enemy_level + (leader_bonus if i == 0 else 0)
		var foe := Combatant.from_data(enemy_ids[i], data["enemies"][enemy_ids[i]], Combatant.Side.ENEMIES, {"level": lv})
		# difficoltà generale dei nemici (combatants.json, "nemici"): moltiplica vita, forza e spora;
		# entra piano piano, del tutto dal livello "pieno_dal_livello" (la Lettiera resta gentile)
		var tuning: Dictionary = data.get("nemici", {})
		var ramp := clampf(float(lv) / float(tuning.get("pieno_dal_livello", 1)), 0.0, 1.0)
		var scale := func(stat: String) -> float: return 1.0 + (float(tuning.get(stat, 1.0)) - 1.0) * ramp
		var soft: Dictionary = data.get("facile", {}) if easy else {}
		var less := func(stat: String) -> float: return float(soft.get(stat, 1.0)) * float(soften.get(stat, 1.0))
		foe.max_hp = maxi(1, roundi(foe.max_hp * scale.call("vigore") * less.call("vigore")))
		foe.hp = foe.max_hp
		foe.forza = roundi(foe.forza * scale.call("forza") * less.call("forza"))
		foe.spora = roundi(foe.spora * scale.call("spora") * less.call("spora"))
		enemies.append(foe)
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
	for dot in ["veleno", "brucia"]:
		if not actor.statuses.has(dot) or not actor.is_alive():
			continue
		var tick := int(actor.statuses[dot]["danno"])
		if actor.traits.has("veleno_dimezzato"):
			tick = maxi(1, tick / 2)
		var dmg := mini(actor.hp, tick)
		actor.hp -= dmg
		events.append({"type": "damage", "target": actor, "amount": dmg, "source": dot})
		if not actor.is_alive():
			actor.statuses.clear()
			events.append({"type": "defeated", "target": actor})
		events.append_array(_check_phase(actor))
	if not actor.is_alive():
		return events
	# equipaggiamento: PV e linfa a ogni turno
	if actor.traits.has("rigenera") and actor.hp < actor.max_hp:
		events.append({"type": "heal", "target": actor, "amount": actor.heal(int(actor.traits["rigenera"]))})
	if actor.traits.has("linfa_turno") and actor.linfa < actor.max_linfa:
		events.append({"type": "linfa", "target": actor, "amount": actor.restore_linfa(int(actor.traits["linfa_turno"]))})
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
	return perform_on(actor, action_id, _resolve_targets(actor, String(actions[action_id]["bersaglio"]), target))


## Esegue un'azione su bersagli già scelti (lo scontro sulla mappa li sceglie con gittata e area).
func perform_on(actor: Combatant, action_id: String, targets: Array[Combatant]) -> Array[Dictionary]:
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
		for t in targets:
			if float(action.get("potenza", 0.0)) > 0.0:
				var power := float(action["potenza"]) * t.weakness(String(action.get("elemento", "")))
				var bonus: Dictionary = action.get("contro", {})
				for st in bonus:
					if t.statuses.has(st):
						power *= float(bonus[st])
				for hit in int(action.get("colpi", 1)):
					if not t.is_alive():
						break
					var hit_events := _hit(actor, t, power, String(action.get("scala", "forza")))
					# per la grafica: chi colpisce e se il colpo prende una debolezza o una resistenza
					for e in hit_events:
						if e["type"] == "damage" and not e.has("source"):
							e["actor"] = actor
							e["mult"] = t.weakness(String(action.get("elemento", "")))
					events.append_array(hit_events)
					if action.has("assorbe"):
						var dealt := 0
						for e in hit_events:
							if e["type"] == "damage":
								dealt += int(e["amount"])
						var gain := actor.heal(roundi(dealt * float(action["assorbe"])))
						if gain > 0:
							events.append({"type": "heal", "target": actor, "amount": gain})
			if t.is_alive():
				events.append_array(_apply_effects(t, action.get("effetti", {}), actor))
	if actor.side == Combatant.Side.HEROES and action.has("spore_gain"):
		spore = mini(MAX_SPORE, spore + int(action["spore_gain"]))
	actor.wait += actor.delay_for(float(action["costo"]))
	_note_threat(actor, events)
	return events


## Tiene il conto di chi fa male ai nemici (o cura gli amici): i nemici se ne ricordano.
func _note_threat(actor: Combatant, events: Array[Dictionary]) -> void:
	if actor.side != Combatant.Side.HEROES:
		return
	for e in events:
		if not e.has("target") or not e.has("amount"):
			continue
		var t: Combatant = e["target"]
		if e["type"] == "damage" and t.side == Combatant.Side.ENEMIES:
			threat[actor] = int(threat.get(actor, 0)) + int(e["amount"])
			last_hit_by[t] = actor
		elif e["type"] == "heal" and t.side == Combatant.Side.HEROES:
			threat[actor] = int(threat.get(actor, 0)) + int(e["amount"]) / 2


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
	return _apply_effects(target, item.get("effetti", {}), null)


## Scelta dei nemici:
## - chi ha una mossa che lo cura la usa quando è sotto metà vita;
## - le mosse di veleno cercano un bersaglio non ancora avvelenato, i potenziamenti chi non li ha;
## - se un eroe ha "esca", i colpi singoli vanno su di lui; altrimenti il bersaglio si sceglie
##   a caso, pesato: chi fa più danni (o cura di più), chi ha appena colpito questo nemico e chi
##   è quasi a terra attirano di più, ma nessuno viene ignorato (vedi `pick_target`);
## - a volte (35%, i guardiani di più) usano una mossa speciale invece di Attacca.
func choose_enemy_move(actor: Combatant) -> Dictionary:
	var heroes := alive(opponents_of(actor))
	var target := pick_target(actor, heroes)
	var options: Array[String] = []
	for id in actor.action_ids:
		if id == "attacca" or not can_use(actor, id):
			continue
		var action: Dictionary = actions[id]
		var effects: Dictionary = action.get("effetti", {})
		if effects.has("cura") and String(action["bersaglio"]) in ["sé", "alleato", "tutti_alleati"]:
			if actor.hp * 2 < actor.max_hp and rng.randf() < 0.7:
				return {"action": id, "target": actor}
			continue
		var buff := ""
		for b in ["difesa", "forza_su"]:
			if effects.has(b):
				buff = b
		if buff != "" and actor.statuses.has(buff):
			continue
		options.append(id)
	if options.is_empty() or rng.randf() >= actor.aggressiveness:
		return {"action": "attacca", "target": target}
	var action_id := options[rng.randi_range(0, options.size() - 1)]
	var chosen: Dictionary = actions[action_id]
	if chosen.get("effetti", {}).has("veleno") and String(chosen["bersaglio"]) == "nemico" and target.statuses.has("veleno"):
		for h in heroes:
			if not h.statuses.has("veleno"):
				target = h
				break
	if String(chosen["bersaglio"]) in ["sé", "alleato", "tutti_alleati"]:
		target = actor
	return {"action": action_id, "target": target}


## Bersaglio di un nemico tra gli eroi in piedi. Chi ha "esca" attira tutti i colpi singoli.
func pick_target(actor: Combatant, heroes: Array[Combatant]) -> Combatant:
	for h in heroes:
		if h.statuses.has("esca"):
			return h
	var total_threat := 0
	for h in heroes:
		total_threat += int(threat.get(h, 0))
	var weights: Array[float] = []
	var sum := 0.0
	for h in heroes:
		var w := 1.0
		if total_threat > 0:
			w += 2.5 * float(threat.get(h, 0)) / total_threat
		if last_hit_by.get(actor) == h:
			w += 0.8
		if h.hp * 3 < h.max_hp:
			w += 1.5  # quasi a terra: va finito
		if h.guarding:
			w *= 0.5  # chi è al riparo non conviene
		weights.append(w)
		sum += w
	var roll := rng.randf() * sum
	for i in heroes.size():
		roll -= weights[i]
		if roll <= 0.0:
			return heroes[i]
	return heroes[heroes.size() - 1]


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


func _hit(actor: Combatant, target: Combatant, power: float, scale: String = "forza") -> Array[Dictionary]:
	var raw := actor.attack_stat(scale) * power * rng.randf_range(0.85, 1.15) - target.defense() * DEFENSE_SHARE
	var damage := maxi(1, roundi(raw))
	if target.guarding:
		damage = maxi(1, damage / 2)
		target.guarding = false
	var events := _raw_damage(target, damage)
	# equipaggiamento: chi colpisce con la forza si punge sulle spine
	if scale == "forza" and target.traits.has("spine") and actor.is_alive():
		var pricks := _raw_damage(actor, mini(actor.hp, int(target.traits["spine"])))
		pricks[0]["source"] = "spine"
		events.append_array(pricks)
	return events


func _raw_damage(target: Combatant, damage: int) -> Array[Dictionary]:
	target.hp = maxi(0, target.hp - damage)
	var events: Array[Dictionary] = [{"type": "damage", "target": target, "amount": damage}]
	if not target.is_alive():
		target.statuses.clear()
		events.append({"type": "defeated", "target": target})
	events.append_array(_check_phase(target))
	return events


## Seconda fase di un guardiano: scatta una volta, quando i PV scendono sotto la soglia.
## Potenzia il guardiano con i suoi effetti e gli dà mosse nuove.
func _check_phase(c: Combatant) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if c.phase2.is_empty() or c.phase2_done or not c.is_alive():
		return events
	if c.hp > c.max_hp * float(c.phase2.get("soglia", 0.5)):
		return events
	c.phase2_done = true
	events.append({"type": "phase", "target": c, "text": String(c.phase2.get("messaggio", ""))})
	for id in c.phase2.get("mosse", []):
		if not String(id) in c.action_ids:
			c.action_ids.append(String(id))
	c.linfa = c.max_linfa
	events.append_array(_apply_effects(c, c.phase2.get("effetti", {})))
	return events


## Applica gli effetti di un'azione o di un oggetto. Con un `caster` (chi agisce) la sua Spora
## rinforza veleno, cure, difese, potenziamenti e rallentamenti; gli oggetti (caster null) no.
static func _apply_effects(target: Combatant, effects: Dictionary, caster: Combatant = null) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var sp := caster.spora if caster != null else 0
	if effects.has("cura_veleno"):
		for dot in ["veleno", "brucia"]:
			if target.statuses.has(dot):
				target.statuses.erase(dot)
				events.append({"type": "expired", "target": target, "status": dot})
	if effects.has("cura"):
		events.append({"type": "heal", "target": target, "amount": target.heal(int(effects["cura"]) + sp / 2)})
	if effects.has("linfa_rec"):
		events.append({"type": "linfa", "target": target, "amount": target.restore_linfa(int(effects["linfa_rec"]))})
	if effects.has("veleno"):
		target.statuses["veleno"] = {"turni": int(effects["veleno"]["turni"]), "danno": int(effects["veleno"]["danno"]) + sp / 4}
		events.append({"type": "status", "target": target, "status": "veleno"})
	if effects.has("brucia"):
		target.statuses["brucia"] = {"turni": int(effects["brucia"]["turni"]), "danno": int(effects["brucia"]["danno"]) + sp / 4}
		events.append({"type": "status", "target": target, "status": "brucia"})
	if effects.has("ifa_su"):
		target.statuses["ifa_su"] = {"turni": int(effects["ifa_su"]["turni"]), "valore": int(effects["ifa_su"]["valore"]) + sp / 6}
		events.append({"type": "status", "target": target, "status": "ifa_su"})
	if effects.has("anticipo"):
		var amount := float(effects["anticipo"]) + sp * 2
		target.wait = maxf(0.0, target.wait - amount)
		events.append({"type": "status", "target": target, "status": "anticipo", "amount": amount})
	if effects.has("difesa"):
		var value := int(effects["difesa"]["valore"])
		value += sp / 6 if value > 0 else -sp / 6
		target.statuses["difesa"] = {"turni": int(effects["difesa"]["turni"]), "valore": value}
		events.append({"type": "status", "target": target, "status": "difesa"})
	if effects.has("forza_su"):
		target.statuses["forza_su"] = {"turni": int(effects["forza_su"]["turni"]), "valore": int(effects["forza_su"]["valore"]) + sp / 5}
		events.append({"type": "status", "target": target, "status": "forza_su"})
	if effects.has("esca"):
		target.statuses["esca"] = {"turni": int(effects["esca"])}
		events.append({"type": "status", "target": target, "status": "esca"})
	if effects.has("riparo"):
		target.guarding = true
		events.append({"type": "guard", "target": target})
	if effects.has("ritardo"):
		var amount := float(effects["ritardo"]) + sp * 2
		target.wait += amount
		target.statuses["lento"] = {"turni": 1}
		events.append({"type": "delay", "target": target, "amount": amount})
	return events
