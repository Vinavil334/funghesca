class_name FieldAI
extends RefCounted
## Come sceglie chi combatte da solo sulla mappa (i compagni e i nemici), logica pura.
##
## Ogni mossa possibile da dove si sta (abilità, casella su cui puntarla) riceve un valore in
## "punti vita equivalenti": il danno atteso su chi sta nell'area, gli stati (veleno, bruciature,
## rallentamenti, potenziamenti) stimati in danni fatti o evitati, le cure in PV utili. Il valore
## si divide per il costo in tempo della mossa e si toglie un po' per la linfa e le spore spese.
## - I compagni prendono la mossa migliore (con un filo di caso tra quelle quasi uguali) e tengono
##   da parte la linfa se lo scontro è facile.
## - I nemici restano più istintivi: scelgono l'azione come in battaglia (BattleState.choose_enemy_move,
##   con la loro aggressività), ma la puntano dove prende più eroi e non la sprecano dove non
##   arriva: allora attaccano chi hanno accanto o si avvicinano.

## Sotto questo valore una mossa non vale il turno (meglio avvicinarsi).
const MIN_VALUE := 0.5


## Guardare un passo avanti: i compagni valutano anche le mosse da ogni casella a un passo (per
## mirare meglio, prendere più nemici con un'area, allontanarsi se sono feriti). Con false
## scelgono solo da dove stanno (per i confronti nel simulatore: ia=semplice).
static var lookahead := true

## Aiuti con misura: potenziamenti, difese e spinte dei compagni valgono solo per i turni in cui
## serviranno davvero (vedi _useful_turns) e sempre meno se se ne fanno di fila. Con false valgono
## per tutta la loro durata, ovunque siano i nemici (per i confronti nel simulatore: banco=misura).
static var measured := true
## Quanto resta del valore di un aiuto per ogni aiuto già fatto di fila dallo stesso compagno.
const HELP_AGAIN := 0.5


## La mossa di `actor`: {"action", "center", "value"} per agire da dove sta, {"step", "value"} per
## fare un passo verso una casella da cui agirà meglio (o verso il capo, con la tattica "vicini"),
## {"hold": true} per restare dov'è, o vuoto (avvicinarsi al nemico più vicino).
## Con `only` si considera solo quell'azione, da dove sta.
static func best_move(fc: FieldCombat, actor: Combatant, only: String = "") -> Dictionary:
	var best := best_action(fc, actor, only)
	if only != "" or actor.side != Combatant.Side.HEROES:
		return best
	var from: Vector2i = fc.cells[actor]
	# "vicini": i compagni restano a pochi passi dal capo (tornano da lui se si sono allontanati)
	var lead := fc.leader
	var close := fc.tactic == "vicini" and lead != null and lead != actor and lead.is_alive() and fc.cells.has(lead)
	if close and fc.distance(from, fc.cells[lead]) > FieldCombat.LEASH and best.is_empty():
		var back := _step_toward(fc, actor, fc.cells[lead])
		if back != from:
			return {"step": back, "value": 0.0}
	var best_value := float(best.get("value", MIN_VALUE)) - _risk(fc, actor, from)
	if lookahead:
		# un passo e poi l'azione: dura mezzo turno in più, ma da lì può rendere di più
		for n in fc.reachable(actor, 1):
			if n == from or (close and fc.distance(n, fc.cells[lead]) > FieldCombat.LEASH):
				continue
			fc.cells[actor] = n
			var there := best_action(fc, actor, "")
			var risk := _risk(fc, actor, n)
			fc.cells[actor] = from
			var cost := float(there.get("cost", 100.0))
			var value := float(there.get("value", 0.0)) * cost / (cost + FieldCombat.STEP_COST) - risk
			if value > best_value + 0.25:
				best_value = value
				best = {"step": n, "value": value}
	if best.has("step"):
		return best
	# lontano dai nemici una mossa debole (un po' di linfa, un rallentamento) può valere meno di
	# qualche passo e poi un colpo: si confronta il danno per turno (ogni passo costa mezzo turno).
	# Se la strada è chiusa (un compagno davanti in un corridoio) si fa quello che si può da qui.
	var near := fc.nearest_opponent(actor)
	if close and near != null and fc.distance(fc.cells[near], fc.cells[lead]) > FieldCombat.LEASH + 1:
		# "vicini": il nemico è lontano dal capo, non si va a cercarlo; si resta accanto al capo
		if fc.distance(from, fc.cells[lead]) > 1 and best.is_empty():
			var stay := _step_toward(fc, actor, fc.cells[lead])
			if stay != from:
				return {"step": stay, "value": 0.0}
		return best if not best.is_empty() else {"hold": true}
	if near != null and fc.distance(fc.cells[near], from) > 1:
		var steps := fc.approach_steps(actor, fc.cells[near], 1)
		if steps > 0 and (actor.hp * 5 >= actor.max_hp * 3 or actor.statuses.has("esca")):
			var reach := expected_damage(actor, near, fc.state.actions["attacca"]) / (1.0 + steps * FieldCombat.STEP_COST / 100.0)
			if best_value < reach:
				return {}
	return best


## La casella a un passo che avvicina di più a `goal` (a piedi), o quella dove si sta.
static func _step_toward(fc: FieldCombat, actor: Combatant, goal: Vector2i) -> Vector2i:
	var from: Vector2i = fc.cells[actor]
	var walk := fc.level.walk_distances(goal)
	var best := from
	for n in fc.reachable(actor, 1):
		if int(walk.get(n, 1 << 20)) < int(walk.get(best, 1 << 20)):
			best = n
	return best


## L'azione migliore di `actor` da dove sta: {"action", "center", "value", "cost"}, o vuoto.
static func best_action(fc: FieldCombat, actor: Combatant, only: String = "") -> Dictionary:
	var best := {}
	var best_value := MIN_VALUE
	var ids: Array[String] = []
	if only != "":
		ids.append(only)
	else:
		ids.assign(actor.action_ids)
		if not "attacca" in ids:
			ids.append("attacca")
	var cautious := actor.side == Combatant.Side.HEROES and not _big_fight(fc)
	for id in ids:
		if not fc.state.can_use(actor, id):
			continue
		var action: Dictionary = fc.state.actions[id]
		var cost := float(action.get("costo", 100))
		for center in _centers(fc, actor, action):
			var value := action_value(fc, actor, id, center)
			if value <= 0.0:
				continue
			value /= maxf(0.4, cost / 100.0)
			if actor.side == Combatant.Side.HEROES:
				value -= _resource_cost(fc, actor, action, cautious)
				# un filo di caso: due mosse quasi uguali non vengono scelte sempre allo stesso modo
				value *= fc.state.rng.randf_range(0.92, 1.08)
			if value > best_value:
				best_value = value
				best = {"action": id, "center": center, "value": value, "cost": cost}
	return best


## Quanto costa a un eroe ferito stare in `cell`: il danno che gli avversari ci possono portare al
## prossimo giro, pesato da quanto è ferito (sopra il 60% dei PV non conta; chi fa da esca non
## scappa); in più, il colpo di chi sta per uscire dall'acqua.
static func _risk(fc: FieldCombat, actor: Combatant, cell: Vector2i) -> float:
	if actor.side != Combatant.Side.HEROES:
		return 0.0
	# dove salgono le bolle non si resta, nemmeno in salute
	var splash := fc.rules.danger(fc, actor, cell)
	if actor.statuses.has("esca"):
		return splash
	var share := float(actor.hp) / float(maxi(1, actor.max_hp))
	if share >= 0.6:
		return splash
	return splash + danger_at(fc, actor, cell) * (0.6 - share) / 0.6 * 0.8


## Danno che `actor` può aspettarsi in `cell` al prossimo giro: chi arriva lì con un passo e la sua
## gittata più lunga.
static func danger_at(fc: FieldCombat, actor: Combatant, cell: Vector2i) -> float:
	var total := 0.0
	for o in fc.state.alive(fc.state.opponents_of(actor)):
		if not fc.cells.has(o):
			continue
		if fc.distance(fc.cells[o], cell) <= 1 + _longest_range(fc, o):
			total += maxf(1.0, maxf(float(o.attack_stat("forza")), float(o.spora)) - actor.defense() * BattleState.DEFENSE_SHARE)
	return total


## La gittata più lunga delle mosse offensive di `c` (almeno 1).
static func _longest_range(fc: FieldCombat, c: Combatant) -> int:
	var best := 1
	for id in c.action_ids:
		var a: Dictionary = fc.state.actions[id]
		if MapBattle.is_offensive(a):
			best = maxi(best, MapBattle.range_of(a))
	return best


## Caselle su cui ha senso puntare l'azione: sé stessi per le azioni senza gittata, altrimenti le
## caselle a tiro dove c'è qualcuno (o vicino a qualcuno, per le aree).
static func _centers(fc: FieldCombat, actor: Combatant, action: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if MapBattle.range_of(action) == 0 or String(action.get("bersaglio", "")) == "sé":
		result.append(fc.cells[actor])
		return result
	var wanted := fc.state.opponents_of(actor) if MapBattle.is_offensive(action) else actor.side
	var radius := int(MapBattle.area_of(action).get("raggio", 0))
	if String(MapBattle.area_of(action).get("forma", "singolo")) == "linea":
		radius = 0
	var r := MapBattle.range_of(action)
	var from: Vector2i = fc.cells[actor]
	for c in fc.state.alive(wanted):
		if not fc.cells.has(c):
			continue
		var spot: Vector2i = fc.cells[c]
		if fc.distance(spot, from) > r + radius * 2:
			continue
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				var cell := spot + Vector2i(x, y)
				if cell in result:
					continue
				var d := fc.distance(cell, from)
				if d <= r and fc.level.is_walkable(cell) and (r <= 1 or fc.sees(from, cell)):
					result.append(cell)
	return result


## Valore (PV equivalenti) di usare `id` puntato su `center`, senza contare il tempo.
static func action_value(fc: FieldCombat, actor: Combatant, id: String, center: Vector2i) -> float:
	var action: Dictionary = fc.state.actions[id]
	var targets := fc.affected(actor, action, center)
	if targets.is_empty():
		return 0.0
	var total := 0.0
	if action.get("riparo", false):
		return _incoming(fc, actor) * 0.5
	for t in targets:
		total += _value_on(fc, actor, action, t)
	total += fc.rules.burnable(fc, actor, action, center).size() * GuardianRules.MOLD_WORTH
	return total


static func _value_on(fc: FieldCombat, actor: Combatant, action: Dictionary, t: Combatant) -> float:
	var value := 0.0
	var foe := t.side != actor.side
	if foe and t.is_warded():
		return 0.0
	var sp := actor.spora
	var power := float(action.get("potenza", 0.0))
	if power > 0.0 and foe:
		var dmg := expected_damage(actor, t, action)
		var dealt := minf(dmg, float(t.hp))
		value += dealt
		if dmg >= t.hp:
			value += 4.0 + t.max_hp * 0.15  # chi cade non colpisce più
		if action.has("assorbe"):
			value += minf(dealt * float(action["assorbe"]), float(actor.max_hp - actor.hp)) * 0.8
	var effects: Dictionary = action.get("effetti", {})
	if effects.is_empty():
		return value
	var alive_after := not foe or power <= 0.0 or expected_damage(actor, t, action) < t.hp
	if foe and alive_after:
		for dot in ["veleno", "brucia"]:
			if effects.has(dot) and not t.statuses.has(dot):
				value += (float(effects[dot]["danno"]) + sp / 4) * float(effects[dot]["turni"]) * 0.7
		if effects.has("ritardo"):
			var lost := BattleState.shift_amount(t, float(effects["ritardo"]) + sp * 2, t.slowed) / t.delay_for(100.0)
			value += lost * _threat_of(fc, t) * 0.8
		if effects.has("difesa") and int(effects["difesa"]["valore"]) < 0 and not t.statuses.has("difesa"):
			value += absf(float(effects["difesa"]["valore"]) - sp / 6) * DEFENSE_HITS * float(effects["difesa"]["turni"]) * 0.4
	if not foe:
		var missing := float(t.max_hp - t.hp)
		if effects.has("cura"):
			var heal := minf(missing, float(effects["cura"]) + sp / 2)
			var urgency := 1.6 if t.hp * 2 < t.max_hp else (1.0 if t.hp * 4 < t.max_hp * 3 else 0.3)
			value += heal * urgency
		if effects.has("cura_veleno"):
			for dot in ["veleno", "brucia"]:
				if t.statuses.has(dot):
					value += float(t.statuses[dot]["danno"]) * float(t.statuses[dot]["turni"])
		var fighting := fc.hot() or actor.side == Combatant.Side.ENEMIES
		var help := 0.0
		if fighting:
			if effects.has("forza_su") and not t.statuses.has("forza_su"):
				help += (float(effects["forza_su"]["valore"]) + sp / 5) * _useful_turns(fc, actor, t, float(effects["forza_su"]["turni"])) * 0.7
			if effects.has("difesa") and int(effects["difesa"]["valore"]) > 0 and not t.statuses.has("difesa"):
				help += (float(effects["difesa"]["valore"]) + sp / 6) * DEFENSE_SHARE_AI * _useful_turns(fc, actor, t, float(effects["difesa"]["turni"])) * _attackers(fc, t) * 0.8
			if effects.has("ifa_su") and not t.statuses.has("ifa_su"):
				help += (float(effects["ifa_su"]["valore"]) + sp / 6) / float(maxi(1, t.ifa)) * _useful_turns(fc, actor, t, float(effects["ifa_su"]["turni"])) * _threat_of(fc, t) * 0.8
			if effects.has("anticipo") and t != actor:
				help += BattleState.shift_amount(t, float(effects["anticipo"]) + sp * 2, t.hurried) / t.delay_for(100.0) * _threat_of(fc, t) * 0.8 * _useful_turns(fc, actor, t, 1.0)
			if effects.has("esca") and not t.statuses.has("esca") and t.hp * 3 > t.max_hp * 2:
				help += 3.0 * _useful_turns(fc, actor, t, float(effects["esca"])) * _weaker_allies(fc, t)
			if effects.has("riparo") and not t.guarding:
				help += _incoming(fc, t) * 0.5
		if effects.has("linfa_rec") and t.max_linfa > 0:
			help += minf(float(t.max_linfa - t.linfa), float(effects["linfa_rec"])) * (0.8 if t.linfa * 3 < t.max_linfa else 0.2)
		if measured and actor.side == Combatant.Side.HEROES:
			help *= pow(HELP_AGAIN, int(fc.helps.get(actor, 0)))
		value += help
	return value


## Quanti dei `turns` turni di un aiuto serviranno a `t`: non quelli che passano prima che arrivi a
## contatto coi nemici (un passo vale mezzo turno, e ci si viene incontro), né quelli dopo la fine
## dello scontro (stimata dalla vita dei nemici e dai colpi della squadra). I nemici non fanno
## questi conti.
static func _useful_turns(fc: FieldCombat, actor: Combatant, t: Combatant, turns: float) -> float:
	if not measured or actor.side != Combatant.Side.HEROES:
		return turns
	var gap := 1 << 20
	var foes_hp := 0.0
	for f in fc.engaged():
		foes_hp += f.hp
		if fc.cells.has(f) and not fc.rules.submerged(f):
			gap = mini(gap, fc.distance(fc.cells[f], fc.cells[t]) - 1)
	var blows := 0.0
	for h in fc.state.alive(Combatant.Side.HEROES):
		blows += _threat_of(fc, h)
	# contro un guardiano lo scontro è lungo e metà dei turni se ne va a camminare: gli aiuti rendono
	var left := foes_hp / maxf(1.0, blows) * (2.0 if _guardian_here(fc) else 1.0)
	return clampf(minf(turns, left) - gap * 0.5 * FieldCombat.STEP_COST / 100.0, 0.0, turns)


## Vero se nello scontro c'è un guardiano.
static func _guardian_here(fc: FieldCombat) -> bool:
	return fc.engaged().any(func(f: Combatant) -> bool: return f.rank != "")


## Quanta parte della difesa toglie un colpo (come BattleState.DEFENSE_SHARE).
const DEFENSE_SHARE_AI := 0.6
## Colpi presi da un nemico mentre dura un Cappello abbassato (stima).
const DEFENSE_HITS := 1.5


## Danno atteso di un'azione su un bersaglio (media, colpi compresi).
static func expected_damage(actor: Combatant, t: Combatant, action: Dictionary) -> float:
	if t.is_warded():
		return 0.0
	var power := float(action.get("potenza", 0.0)) * t.weakness(String(action.get("elemento", "")))
	var bonus: Dictionary = action.get("contro", {})
	for st in bonus:
		if t.statuses.has(st):
			power *= float(bonus[st])
	power *= BattleState.trait_power(actor, t)
	var one := maxf(1.0, actor.attack_stat(String(action.get("scala", "forza"))) * power - t.defense() * BattleState.DEFENSE_SHARE)
	if t.guarding:
		one *= 0.5
	return one * int(action.get("colpi", 1))


## Danno che un combattente fa in un turno con un colpo normale (per pesare rallentamenti e simili).
static func _threat_of(fc: FieldCombat, c: Combatant) -> float:
	var best := 0.0
	for o in fc.state.alive(fc.state.opponents_of(c)):
		best = maxf(best, c.attack_stat("forza") - o.defense() * BattleState.DEFENSE_SHARE)
	return maxf(best, maxf(float(c.attack_stat("forza")), float(c.spora)) * 0.6)


## Danno che `t` può aspettarsi al prossimo colpo (il più forte degli avversari vicini).
static func _incoming(fc: FieldCombat, t: Combatant) -> float:
	var worst := 0.0
	for o in fc.state.alive(fc.state.opponents_of(t)):
		if fc.cells.has(o) and fc.distance(fc.cells[o], fc.cells[t]) <= 3:
			worst = maxf(worst, maxf(float(o.attack_stat("forza")), float(o.spora)) - t.defense() * BattleState.DEFENSE_SHARE)
	return worst


## Quanti avversari minacciano `t` da vicino (almeno uno).
static func _attackers(fc: FieldCombat, t: Combatant) -> float:
	var n := 0
	for o in fc.state.alive(fc.state.opponents_of(t)):
		if fc.cells.has(o) and fc.distance(fc.cells[o], fc.cells[t]) <= 4:
			n += 1
	return float(maxi(1, n))


## Quanti compagni di `t` sono più fragili di lui (l'esca li protegge).
static func _weaker_allies(fc: FieldCombat, t: Combatant) -> float:
	var n := 0
	for a in fc.state.alive(t.side):
		if a != t and a.max_hp < t.max_hp:
			n += 1
	return float(n)


## Uno scontro impegnativo: un guardiano, tanti nemici o la squadra già malconcia.
static func _big_fight(fc: FieldCombat) -> bool:
	if _guardian_here(fc) or fc.engaged().size() >= 3:
		return true
	var hp := 0
	var max_hp := 0
	for h in fc.state.alive(Combatant.Side.HEROES):
		hp += h.hp
		max_hp += h.max_hp
	return hp * 2 < max_hp


## Quanto pesa spendere linfa e spore: poco negli scontri difficili, di più in quelli facili, dove
## conviene tenerle per dopo.
static func _resource_cost(fc: FieldCombat, actor: Combatant, action: Dictionary, cautious: bool) -> float:
	var linfa := float(BattleState.linfa_cost(actor, action))
	var spore := float(action.get("spore", 0))
	if linfa <= 0.0 and spore <= 0.0:
		return 0.0
	var scarcity := 1.0
	if actor.max_linfa > 0 and actor.linfa * 2 < actor.max_linfa:
		scarcity = 2.0
	var weight := 1.2 if cautious else 0.35
	return (linfa * weight * scarcity) + spore * (2.0 if cautious else 0.8)


# --- i nemici -----------------------------------------------------------------------------------

## La mossa di un nemico: l'azione scelta come in battaglia, puntata dove prende di più.
## {"action", "center"} se può agire da dove sta, altrimenti {"target"} verso cui avvicinarsi.
static func enemy_move(fc: FieldCombat, actor: Combatant) -> Dictionary:
	# chi sa curare gli alleati cura chi è sotto metà vita (il più delle volte)
	for id in actor.action_ids:
		var a: Dictionary = fc.state.actions[id]
		if String(a.get("bersaglio", "")) in ["alleato", "tutti_alleati"] and a.get("effetti", {}).has("cura") and fc.state.can_use(actor, id):
			for ally in fc.engaged():
				if ally.hp * 2 < ally.max_hp and fc.state.rng.randf() < 0.7:
					var heal := best_move(fc, actor, id)
					if not heal.is_empty():
						return heal
					break
	var choice := fc.choose(actor)
	if choice.is_empty():
		return {}
	var id := String(choice["action"])
	var action: Dictionary = fc.state.actions[id]
	var target: Combatant = choice["target"]
	var kind := String(action.get("bersaglio", "nemico"))
	if kind == "sé":
		return {"action": id, "center": fc.cells[actor]}
	if kind in ["alleato", "tutti_alleati"]:
		var help := best_move(fc, actor, id)
		if not help.is_empty():
			return help
		id = "attacca"
		action = fc.state.actions[id]
	if MapBattle.area_of(action).get("forma", "singolo") != "singolo":
		# le aree: dove prendono più eroi, purché ne prendano almeno uno
		var spot := _best_area(fc, actor, id)
		if spot.x != -9999:
			return {"action": id, "center": spot}
	elif target != null and fc.can_aim(actor, id, fc.cells[target]):
		return {"action": id, "center": fc.cells[target]}
	else:
		# il bersaglio scelto non è a tiro: la stessa mossa su un altro che lo è
		var other := best_move(fc, actor, id)
		if not other.is_empty():
			return other
	var plain := best_move(fc, actor, "attacca")
	if not plain.is_empty():
		return plain
	# niente a tiro: ci si avvicina con la mossa scelta se arriva lontano, altrimenti per colpire
	var chosen: Dictionary = fc.state.actions[id]
	var single := String(MapBattle.area_of(chosen).get("forma", "singolo")) == "singolo"
	var approach := id if MapBattle.is_offensive(chosen) and single and MapBattle.range_of(chosen) > 1 else "attacca"
	if target == null or not target.is_alive() or target.side == actor.side:
		target = fc.nearest_opponent(actor)
	# la strada è chiusa (un altro nemico davanti in un corridoio): meglio qualunque mossa utile da qui
	if target != null and fc.approach_steps(actor, fc.cells[target], MapBattle.range_of(fc.state.actions[approach])) < 0:
		var any := best_action(fc, actor)
		if not any.is_empty():
			return any
	return {"target": target, "action": approach}


## La casella su cui un'azione ad area di `actor` prende più avversari (a parità, più danno).
static func _best_area(fc: FieldCombat, actor: Combatant, id: String) -> Vector2i:
	var action: Dictionary = fc.state.actions[id]
	var best := Vector2i(-9999, -9999)
	var best_value := 0.0
	for center in _centers(fc, actor, action):
		var hit := fc.affected(actor, action, center)
		var value := 0.0
		for t in hit:
			value += 10.0 + float(t.max_hp - t.hp) * 0.01
		if value > best_value:
			best_value = value
			best = center
	return best
