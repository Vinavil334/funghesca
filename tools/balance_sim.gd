extends SceneTree
## Simulatore di bilanciamento: gioca da solo la campagna con scelte semi casuali (più goffe di un
## giocatore vero), punti Nutrienti spesi a caso, un oggetto raccolto per piano e qualche Goccia di
## rugiada comprata prima di partire. I dungeon si affrontano in ordine e si ritenta finché non si
## completano (al massimo 8 volte); chi si unisce alla squadra entra come nel gioco.
##   godot --headless --path . --script res://tools/balance_sim.gd -- 200
## L'argomento è il numero di campagne simulate; dopo si può aggiungere salta=grotta,... per
## lasciare fuori i dungeon facoltativi e vedere la campagna principale da sola. Stampa, per ogni dungeon, i tentativi medi,
## quante volte cade ogni guardiano al primo incontro e il livello medio della squadra alla fine.
## Con punti=forza (o un'altra statistica) tutti i Nutrienti vanno lì: è il giocatore che fa
## "min-maxing", e serve a controllare che puntare tutto su una statistica non rompa il gioco.
## Con "bravo" gli eroi scelgono le mosse come un giocatore esperto e sbloccano il Micelio
## nell'ordine consigliato (senza "bravo" i nodi si sbloccano a caso tra quelli aperti).
## Con "medio" si cresce come il bravo ma una mossa su due del capo è a caso (solo sulla mappa).
## Con parte=cappello|gambo|radici i Nutrienti vanno tutti a quella parte del corpo.
## Con ramo=N (0, 1 o 2) ogni eroe punta prima tutto sul suo ramo N: serve a vedere che ogni
## build regge, non solo quella pensata per l'eroe. L'equipaggiamento si compra alla Bottega (tenendo
## 40 ghiande per le gocce) e lo lasciano i guardiani; con senza_equip si gioca senza. Con facile si
## gioca in modalità facile (nemici più deboli, niente perso quando la squadra cade).
## Con pozzo simula solo il Pozzo delle ife: ogni eroe scende da solo dal livello 1 finché non cade
## (eroe=chiodino per uno solo); stampa il piano raggiunto (media, mediana, 10% e 90%). Con piani la
## discesa si gioca sui piani generati, come la campagna.
## Gli scontri si giocano dentro l'esplorazione (FieldCombat), come nel gioco: una stanza aperta
## con una colonna, i nemici a 5-7 caselle, il capo che sceglie come il giocatore simulato (una
## mossa o un passo) e i compagni e i nemici con la loro IA (FieldAI). Si perde quando cadono tutti.
## Con schermata si gioca invece la battaglia classica a turni (l'opzione "Schermata").
## Con squadra=esca,ovolo vanno in spedizione con Amanita quei compagni, appena si sono uniti (di base
## i primi due arrivati, Porcino e Chiodino).

const MAX_TRIES := 8
## PV recuperati camminando tra uno scontro e l'altro sulla mappa (circa 24 passi).
const WALK_REGEN := 6

var rng := RandomNumberGenerator.new()
## Dove vanno i Nutrienti: "" = a caso, altrimenti tutti su quella statistica.
var all_in := ""
## Con "bravo" gli eroi giocano come un giocatore esperto: curano in tempo e usano la mossa che
## fa più danni sul nemico più debole.
var smart := false
## Con "medio" cresce e si veste come il giocatore esperto, ma il capo sceglie a caso una mossa su due:
## è chi ha capito il gioco e gioca di fretta, a metà tra il goffo e il bravo.
var slips := 0.0
## Ramo del Micelio da far crescere per primo (-1 = nessuno).
var branch := -1
## Tra quali statistiche si dividono i Nutrienti (a caso); parte=gambo li tiene su una parte del corpo.
var body_stats: Array = ["vigore", "forza", "cappello", "spora", "linfa"]
## Con "senza_equip" il simulatore ignora l'equipaggiamento (per confrontare).
var use_gear := true
## "senza_migliorie": il villaggio resta com'è (per confrontare).
var use_upgrades := true
## Quante volte è stata costruita ogni miglioria (e quando, in tentativi di spedizione).
var upgrade_log := {}
## Nel pozzo: dove finiscono le discese (id del guardiano o "piano").
var deaths := {}
## Di base si combatte sulla mappa (FieldCombat), come nel gioco; con "schermata" nella battaglia
## classica a turni.
var field_mode := true
## Confronto mappa/schermata (confronta=<guardiano>): niente premi, si contano azioni e danni.
var dry := false
## Con traccia=N stampa giro per giro i primi N scontri sulla mappa del confronto.
var trace := 0
var trace_limit := 0
var trace_line := ""
var compare := ""
## Banco di prova dell'IA (banco=<variante>, con confronta=tutti o un guardiano): ogni scontro del
## confronto si gioca 20 volte con la variante accesa e 20 spenta, dallo stesso punto.
var bench := ""
## Tattica dei compagni (tattica=vicini; di base "liberi", vedi GameState.companion_tactic).
var tactic := "liberi"
## Compagni preferiti (squadra=esca,ovolo): al loro posto, finché mancano, vanno i primi arrivati.
var wanted: Array = []
## Le risposte alle scelte della storia, con un caso a parte: non spostano quello degli scontri.
var choice_rng := RandomNumberGenerator.new()
## Primo seme delle campagne o delle discese (semi_da=N): più copie in parallelo ne giocano di diverse.
var seed_offset := 0
var duel_stats := {}
var duel_moves := {}
var compare_totals := {}
## Guardiani già confrontati in questa campagna: finiti quelli chiesti, si passa alla prossima.
var compared := {}
## La stanza degli scontri sulla mappa (sempre la stessa: le distanze a piedi restano in memoria).
var arena: DungeonFloor = null


func hero_move(state: BattleState, hero: Combatant) -> Dictionary:
	return smart_move(state, hero) if smart else clumsy_move(state, hero)


## Il giocatore goffo: una mossa quasi a caso tra quelle che può fare.
func clumsy_move(state: BattleState, hero: Combatant) -> Dictionary:
	var foes := state.alive(Combatant.Side.ENEMIES)
	var allies := state.alive(Combatant.Side.HEROES)
	var weakest := allies[0]
	for a in allies:
		if a.hp * weakest.max_hp < weakest.hp * a.max_hp:
			weakest = a
	if weakest.hp * 3 < weakest.max_hp and int(state.inventory.get("rugiada", 0)) > 0:
		return {"kind": "item", "id": "rugiada", "target": weakest}
	var heals: Array[String] = []
	var others: Array[String] = []
	for id in hero.action_ids:
		if not state.can_use(hero, id):
			continue
		var action: Dictionary = state.actions[id]
		if action.get("effetti", {}).has("cura"):
			heals.append(id)
		elif action.get("effetti", {}).has("linfa_rec") or action.get("effetti", {}).has("anticipo"):
			if rng.randf() < 0.3:
				others.append(id)
		else:
			var effects: Dictionary = action.get("effetti", {})
			var buff := ""
			for b in ["forza_su", "difesa", "ifa_su", "esca"]:
				if effects.has(b):
					buff = b
			if buff == "" or not hero.statuses.has(buff):
				others.append(id)
	if not heals.is_empty() and weakest.hp * 2 < weakest.max_hp:
		return _move(state, hero, heals[rng.randi_range(0, heals.size() - 1)], foes, weakest)
	if not others.is_empty() and rng.randf() < 0.6:
		return _move(state, hero, others[rng.randi_range(0, others.size() - 1)], foes, weakest)
	return {"kind": "action", "id": "attacca", "target": foes[0]}


## Il giocatore esperto: cura chi è sotto il 40%, altrimenti la mossa con più danno atteso
## (contando i colpi e i bersagli multipli) sul nemico con meno vita.
func smart_move(state: BattleState, hero: Combatant) -> Dictionary:
	var foes := state.alive(Combatant.Side.ENEMIES)
	var allies := state.alive(Combatant.Side.HEROES)
	var weakest := allies[0]
	for a in allies:
		if a.hp * weakest.max_hp < weakest.hp * a.max_hp:
			weakest = a
	var low_foe := foes[0]
	for f in foes:
		if f.hp < low_foe.hp:
			low_foe = f
	if weakest.hp * 5 < weakest.max_hp * 2:
		for id in hero.action_ids:
			if state.can_use(hero, id) and state.actions[id].get("effetti", {}).has("cura"):
				return _move(state, hero, id, foes, weakest)
		if int(state.inventory.get("rugiada", 0)) > 0:
			return {"kind": "item", "id": "rugiada", "target": weakest}
	var best := "attacca"
	var best_value := 0.0
	for id in hero.action_ids + ["attacca"]:
		if not state.can_use(hero, id):
			continue
		var action: Dictionary = state.actions[id]
		var power := float(action.get("potenza", 0.0))
		if power <= 0.0:
			continue
		var value := hero.attack_stat(String(action.get("scala", "forza"))) * power * int(action.get("colpi", 1))
		if String(action["bersaglio"]) == "tutti_nemici":
			value *= foes.size()
		value /= float(action.get("costo", 1.0))
		if value > best_value:
			best_value = value
			best = id
	var kind: String = state.actions[best]["bersaglio"]
	return {"kind": "action", "id": best, "target": low_foe if kind == "nemico" else null}


func _move(state: BattleState, hero: Combatant, id: String, foes: Array[Combatant], weakest: Combatant) -> Dictionary:
	var kind: String = state.actions[id]["bersaglio"]
	var target: Combatant = null
	match kind:
		"nemico":
			target = foes[0]
			var bonus: Dictionary = state.actions[id].get("contro", {})
			for f in foes:
				for st in bonus:
					if f.statuses.has(st):
						target = f
		"alleato":
			target = weakest
		"sé":
			target = hero
	return {"kind": "action", "id": id, "target": target}


func foes_beaten(state: BattleState) -> int:
	return state.combatants.filter(func(c: Combatant) -> bool: return c.side == Combatant.Side.ENEMIES).size()


## `guardian` = il guardiano di dungeons.json quando il primo nemico è lui (vuoto per gli scontri normali).
func fight(gs: Node, ids: Array, level: int, bonus: int, guardian: Dictionary = {}) -> bool:
	if field_mode:
		return field_fight(gs, ids, level, bonus, guardian)
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	var soften: Dictionary = gs.current_dungeon().get("nemici_ridotti", {})
	if not guardian.is_empty():
		soften = gs.current_dungeon().get("guardiani_ridotti", soften)
	var state := BattleState.with_party(party, ids, rng.randi(), level, bonus, soften)
	state.inventory = gs.inventory
	while state.outcome() == "" and state.turn_count < 500:
		var actor := state.next_actor()
		state.start_turn(actor)
		if not actor.is_alive() or state.outcome() != "":
			continue
		var ev: Array[Dictionary] = []
		if actor.side == Combatant.Side.HEROES:
			var m := hero_move(state, actor)
			if m["kind"] == "item":
				ev = state.use_item(actor, m["id"], m["target"])
			else:
				ev = state.perform(actor, m["id"], m["target"])
		else:
			var m := state.choose_enemy_move(actor)
			ev = state.perform(actor, m["action"], m["target"])
		_note(actor, ev)
	if dry:
		return state.outcome() == "win"
	if state.outcome() != "win":
		return false
	if not gs.reward(state.total_xp(), state.total_ghiande(), foes_beaten(state)).is_empty():
		# i punti Micelio si spendono anche in spedizione (Tab, poi M)
		for hid in gs.recruited:
			unlock_micelio(GameData.combatants()["heroes"][hid], gs.hero_progress(hid))
	gs.store_party(party)
	return true


## Lo stesso scontro dentro l'esplorazione: stanza 16x10 con una colonna, squadra a sinistra,
## nemici a destra (il primo è il guardiano, se c'è). Ogni giro: il capo, i compagni, i nemici,
## ognuno secondo la sua velocità.
func field_fight(gs: Node, ids: Array, level: int, bonus: int, guardian: Dictionary) -> bool:
	if arena == null:
		arena = DungeonFloor.new(18, 12)
		arena.carve_rect(Rect2i(1, 1, 16, 10))
		arena.set_tile(Vector2i(8, 4), DungeonFloor.WALL)
		arena.rooms.append(Rect2i(1, 1, 16, 10))
	var floor_level: DungeonFloor = arena
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	var soften: Dictionary = gs.current_dungeon().get("nemici_ridotti", {})
	var fc := FieldCombat.new(party, floor_level, rng.randi(), level, soften)
	fc.tactic = tactic
	fc.guardian_soften = gs.current_dungeon().get("guardiani_ridotti", soften)
	fc.state.inventory = gs.inventory
	for i in party.size():
		fc.place(party[i], Vector2i(3, 4 + i))
	var foes: Array[FloorEnemies.MapEnemy] = []
	for i in ids.size():
		var e := FloorEnemies.MapEnemy.new(String(ids[i]), Vector2i(rng.randi_range(8, 10), 3 + i * 2))
		if not guardian.is_empty() and i == 0:
			e.guardian = {"nemico": ids[0], "sulla_scala": guardian.get("sulla_scala", false)}
			fc.level_bonus[e] = bonus
			arena.stairs = e.cell
		foes.append(e)
	fc.sync_enemies(foes)
	for e in foes:
		fc.enter(fc.combatant_for(e))
	var rounds := 0
	# se il capo cade guida il primo compagno in piedi: si perde quando cadono tutti
	while fc.hot() and not fc.state.alive(Combatant.Side.HEROES).is_empty() and rounds < 300:
		rounds += 1
		var leader: Combatant = fc.state.alive(Combatant.Side.HEROES)[0]
		if trace > 0 and trace_line != "":
			print(trace_line)
		trace_line = "G%d" % rounds
		fc.start(leader)
		var lead_at: Vector2i = fc.cells[leader]
		if leader.is_alive():
			_field_leader_turn(fc, leader)
		if trace > 0:
			trace_line += " CAPO %s %s" % [leader.id.substr(0, 5), "passo" if lead_at != fc.cells[leader] else "azione"]
		fc.begin_round(leader)
		var order: Array[Combatant] = []
		for c in party:
			if c != leader:
				order.append(c)
		order.append_array(fc.engaged())
		for c in order:
			fc.gain(c)
			for k in FieldCombat.MAX_TURNS:
				var kind := fc.turn_kind(c)
				if kind == FieldCombat.Turn.NONE or not c.is_alive() or not fc.hot() or fc.state.alive(Combatant.Side.HEROES).is_empty():
					break
				if kind == FieldCombat.Turn.FULL:
					fc.start(c)
				if not c.is_alive():
					break
				if kind == FieldCombat.Turn.FULL and c.side == Combatant.Side.HEROES and _field_heal(fc, c):
					fc.spend(c, "usa_oggetto")
					continue
				var at_before: Vector2i = fc.cells[c]
				var turn_done := fc.auto_turn(c, kind == FieldCombat.Turn.STEP)
				if turn_done["waited"]:
					break
				_note(c, turn_done["events"])
				if trace > 0:
					trace_line += " | %s %s %s" % [c.id.substr(0, 5), turn_done["action"] if turn_done["action"] != "" else ("passo" if at_before != fc.cells[c] else "FERMO"), fc.cells[c]]
	if trace > 0:
		print(trace_line)
		var hs: Array = []
		for c in fc.state.combatants:
			hs.append("%s %d/%d %s" % [c.id, c.hp, c.max_hp, fc.cells.get(c)])
		print("  fine: ", hs)
		trace -= 1
		trace_line = ""
	if dry:
		return not fc.state.alive(Combatant.Side.HEROES).is_empty()
	if fc.state.alive(Combatant.Side.HEROES).is_empty():
		return false
	var xp := 0
	var acorns := 0
	for e in foes:
		xp += fc.enemy_of[e].xp
		acorns += fc.enemy_of[e].ghiande
	for h in party:
		# camminando fino allo scontro dopo si recupera 1 PV ogni 4 passi (FieldCombat.REGEN_EVERY)
		var hp := mini(h.max_hp, h.hp + WALK_REGEN) if h.is_alive() else h.hp
		gs.party_status[h.id] = {"hp": hp, "linfa": h.linfa}
	if not gs.reward(xp, acorns, foes.size()).is_empty():
		for hid in gs.recruited:
			unlock_micelio(GameData.combatants()["heroes"][hid], gs.hero_progress(hid))
	# chi è a terra si rialza con 1 PV (come nel gioco, al piano dopo: qui subito, per semplicità)
	var fresh: Array[Combatant] = []
	fresh.assign(gs.build_party())
	gs.store_party(fresh, false)
	return true


## Il capo sulla mappa: il goffo sceglie la mossa come nella schermata e fa un passo verso dove
## arriva; il bravo sceglie come i compagni (FieldAI). Il costo dell'azione decide quanto dura il giro.
func _field_leader_turn(fc: FieldCombat, leader: Combatant) -> void:
	if _field_heal(fc, leader):
		fc.round_cost = float(fc.state.actions["usa_oggetto"]["costo"])
		return
	var sharp := smart and (slips == 0.0 or rng.randf() >= slips)
	if sharp:
		# il giocatore bravo sulla mappa sceglie come i compagni (FieldAI): la mossa che rende di
		# più da dove sta, altrimenti un passo verso il nemico più vicino
		var best := FieldAI.best_move(fc, leader)
		if best.has("step"):
			fc.steps_left = 1
			fc.move(leader, best["step"])
			fc.round_cost = 100.0
			fc.leader_stepped()
			return
		if not best.is_empty():
			_note(leader, fc.act(leader, String(best["action"]), best["center"]))
			fc.round_cost = BattleState.time_cost(leader, fc.state.actions[best["action"]])
			return
	if fc.nearest_opponent(leader) == null:
		return  # l'ultimo nemico è sott'acqua: si passa
	var m := {"kind": "action", "id": "attacca", "target": fc.nearest_opponent(leader)}
	if not sharp:
		m = clumsy_move(fc.state, leader)
	if m["kind"] != "action":
		m = {"kind": "action", "id": "attacca", "target": null}
	var target: Combatant = m["target"]
	var kind := String(fc.state.actions[m["id"]]["bersaglio"])
	if target == null or not target.is_alive() or target.is_warded() or fc.rules.submerged(target):
		target = leader if kind in ["sé", "alleato", "tutti_alleati"] else fc.nearest_opponent(leader)
	if target == null:
		return
	if kind in ["nemico", "tutti_nemici"] and target.side == leader.side:
		target = fc.nearest_opponent(leader)
	fc.steps_left = 1
	var plan := fc.auto_plan(leader, {"action": m["id"], "target": target})
	if plan.has("goal") and plan["goal"] != fc.cells[leader]:
		plan["action"] = ""
	var moved: bool = plan.has("goal") and plan["goal"] != fc.cells[leader]
	var events := fc.run_plan(leader, plan)
	_note(leader, events)
	fc.round_cost = 100.0
	if moved:
		fc.leader_stepped()
	for e in events:
		if String(e.get("type", "")) == "action":
			fc.round_cost = BattleState.time_cost(leader, fc.state.actions[e["action"]])
			break


## Conta azioni e danni per il confronto (confronta=<guardiano>).
func _note(actor: Combatant, events: Array) -> void:
	if not dry:
		return
	var side := "h" if actor.side == Combatant.Side.HEROES else "e"
	var acted := false
	for e in events:
		if String(e.get("type", "")) == "action":
			acted = true
			var id := String(e.get("action", ""))
			duel_moves[side + ":" + id] = int(duel_moves.get(side + ":" + id, 0)) + 1
		elif String(e.get("type", "")) == "damage" and (e["target"] as Combatant).side != actor.side:
			duel_stats[side + "_dmg"] = int(duel_stats.get(side + "_dmg", 0)) + int(e["amount"])
			if side == "e":
				var key := "m colpito:" + (e["target"] as Combatant).id
				duel_moves[key.substr(2)] = int(duel_moves.get(key.substr(2), 0)) + int(e["amount"])
		elif String(e.get("type", "")) == "defeated" and (e["target"] as Combatant).side == Combatant.Side.HEROES:
			var who := "caduto:" + (e["target"] as Combatant).id
			duel_moves[who] = int(duel_moves.get(who, 0)) + 1
	duel_stats[side + "_turni"] = int(duel_stats.get(side + "_turni", 0)) + 1
	if acted:
		duel_stats[side + "_azioni"] = int(duel_stats.get(side + "_azioni", 0)) + 1


## Prima del guardiano `compare`: lo stesso scontro giocato 20 volte sulla mappa e 20 nella
## schermata, dallo stesso stato, senza premi. Stampa vittorie, azioni e danni medi.
func _compare(gs: Node, ids: Array, level: int, bonus: int, g: Dictionary) -> void:
	var status: Dictionary = gs.party_status.duplicate(true)
	var bag: Dictionary = gs.inventory.duplicate(true)
	var mode := field_mode
	dry = true
	trace = trace_limit
	# con banco=<variante> si confronta l'IA con e senza quella variante (sempre sulla mappa)
	var variants: Array = ["mappa", "schermata"] if bench == "" else [bench, "senza_" + bench]
	for v in variants:
		field_mode = v != "schermata"
		_set_variant(bench, not String(v).begins_with("senza_"))
		duel_stats = {}
		duel_moves = {}
		var wins := 0
		for k in 20:
			gs.party_status = status.duplicate(true)
			gs.inventory = bag.duplicate(true)
			if fight(gs, ids, level, bonus, g):
				wins += 1
		var key := String(v) if not "," in compare else "%s %s" % [ids[0], v]
		if not compare_totals.has(key):
			compare_totals[key] = {"vinte": 0, "n": 0}
		compare_totals[key]["vinte"] += wins
		compare_totals[key]["n"] += 20
		for st in duel_stats:
			compare_totals[key][st] = int(compare_totals[key].get(st, 0)) + int(duel_stats[st])
		for mv in duel_moves:
			compare_totals[key]["m " + mv] = int(compare_totals[key].get("m " + mv, 0)) + int(duel_moves[mv])
	field_mode = mode
	_set_variant(bench, true)
	dry = false
	gs.party_status = status
	gs.inventory = bag


## Accende o spegne una variante dell'IA per il banco di prova (banco=<variante>).
func _set_variant(name: String, on: bool) -> void:
	match name:
		"guarda_avanti":
			FieldAI.lookahead = on
		"misura":
			FieldAI.measured = on
		"regole":
			GuardianRules.enabled = on


## Sulla mappa: una Goccia di rugiada al compagno più ferito quando scende sotto un terzo (costa
## il turno, come nel gioco).
func _field_heal(fc: FieldCombat, hero: Combatant) -> bool:
	if int(fc.state.inventory.get("rugiada", 0)) <= 0:
		return false
	for h in fc.heroes:
		if h.is_alive() and h.hp * 3 < h.max_hp and fc.distance(fc.cells[h], fc.cells[hero]) <= MapBattle.ITEM_RANGE:
			fc.use_item(hero, "rugiada", fc.cells[h])
			return true
	return false


## Una spedizione intera. Restituisce "completata" o "sconfitta"; registra i guardiani affrontati.
func expedition(gs: Node, id: String, guardians: Dictionary) -> String:
	var dungeon: Dictionary = GameData.dungeons()[id]
	gs.start_expedition(rng.randi() % 100000, id)
	for fl in range(1, int(dungeon["piani"]) + 1):
		gs.floor_number = fl
		if fl > 1:
			gs.rest_between_floors()
		var items: Array = dungeon["oggetti"]
		gs.add_item(items[rng.randi_range(0, items.size() - 1)])
		_specials(gs, dungeon, fl)
		var kinds := Progression.enemy_kinds(dungeon, fl)
		var level := Progression.enemy_level(dungeon, fl)
		for b in 3:
			var roll := rng.randf()
			var n := 1 if roll < 0.5 else (2 if roll < 0.85 or fl < 3 else 3)
			var ids := []
			for k in n:
				ids.append(kinds[rng.randi_range(0, kinds.size() - 1)])
			if not fight(gs, ids, level, 0):
				fallen_to = "piano"
				return "sconfitta"
		var g := Progression.guardian(dungeon, fl)
		if not g.is_empty():
			var ids: Array = [g["nemico"]]
			ids.append_array(g["scorta"])
			if (String(g["nemico"]) in compare.split(",") or compare == "tutti") and not guardians.is_empty():
				compared[g["nemico"]] = true
				_compare(gs, ids, level, int(g["livelli_extra"]), g)
			var won := fight(gs, ids, level, int(g["livelli_extra"]), g)
			var key: String = g["nemico"]
			if not guardians.has(key):
				guardians[key] = {"primo": 0, "vinto_primo": 0, "seen": {}}
			guardians[key]["primo"] += 1
			if won:
				guardians[key]["vinto_primo"] += 1
				for item_id in g.get("bottino", {}):
					gs.add_item(item_id, int(g["bottino"][item_id]))
				gs.guardian_gear(key)
				gs.guardian_amber(g)
			if not won:
				fallen_to = key
				return "sconfitta"
	return "completata"


## Le cose speciali dei dungeon avanzati, come le troverebbe un giocatore: metà degli scrigni
## nascosti, la stanza segreta se c'è il Fungo dell'esca in squadra, la fonte prima degli scontri.
func _specials(gs: Node, dungeon: Dictionary, fl: int) -> void:
	var spec: Dictionary = dungeon.get("speciali", {})
	if spec.is_empty():
		return
	var chests := 0
	for i in int(spec.get("scrigni", 0)):
		if rng.randf() < 0.5:
			chests += 1
	var secret: bool = rng.randf() < float(spec.get("stanza_segreta", 0.0)) and "esca" in gs.party_ids()
	for i in chests + (1 if secret else 0):
		var loot := FloorFeatures.chest_loot(dungeon, secret and i == chests, rng.randi())
		for id in loot["oggetti"]:
			gs.add_item(id, int(loot["oggetti"][id]))
		gs.ghiande += int(loot["ghiande"])
	if rng.randf() < float(spec.get("fonte", 0.0)):
		gs.drink_spring()
	# la stanza d'ambra: chi la trova di solito trova anche la chiave (qui 7 volte su 10)
	if rng.randf() < float(spec.get("stanza_dorata", 0.0)) * 0.7:
		var amber := FloorFeatures.chest_loot(dungeon, true, rng.randi(), true)
		for id in amber["oggetti"]:
			gs.add_item(id, int(amber["oggetti"][id]))
		gs.ghiande += int(amber["ghiande"])
		gs.ambra += int(amber.get("ambra", 0))


func prepare(gs: Node) -> void:
	# la storia in attesa si considera raccontata (apre migliorie e abitanti); alle scelte si
	# risponde a caso, perché qualcuna fa crescere un legame o dà ghiande
	while true:
		var moment: Dictionary = gs.next_story()
		if moment.is_empty():
			break
		for line in moment.get("battute", []):
			var asked := Choices.asked(line)
			if asked != "":
				var answers := Choices.options(asked)
				gs.choose(asked, String(answers[choice_rng.randi_range(0, answers.size() - 1)]["id"]))
	if not wanted.is_empty():
		var party: Array = ["amanita"]
		for hid in wanted + gs.recruited:
			if hid in gs.recruited and not hid in party and party.size() < int(GameData.combatants()["max_squadra"]):
				party.append(hid)
		gs.party.assign(party)
	for hid in gs.recruited:
		var pr: Dictionary = gs.hero_progress(hid)
		while true:
			# chi non ha abbastanza Nutrienti per il gradino scelto se li tiene per dopo
			var stat: String = all_in if all_in != "" else body_stats[rng.randi_range(0, body_stats.size() - 1)]
			if not Progression.spend_point(pr, stat):
				break
		unlock_micelio(GameData.combatants()["heroes"][hid], pr)
	if use_upgrades:
		# da Mastro Coprino appena ci sono ambra e ghiande (tenendone un po' per le gocce)
		for u in gs.available_upgrades():
			var id := String(u["id"])
			if Upgrades.blocker(gs.upgrades, id, gs.ghiande - 40, gs.ambra) == "":
				gs.build_upgrade(id)
				upgrade_log[id] = int(upgrade_log.get(id, 0)) + 1
				upgrade_log[id + "_dopo"] = int(upgrade_log.get(id + "_dopo", 0)) + gs.completed.size()
	var price := Upgrades.price(gs.upgrades, int(GameData.items()["rugiada"]["prezzo"]))
	while int(gs.inventory.get("rugiada", 0)) < 4 and gs.ghiande >= price:
		gs.ghiande -= price
		gs.add_item("rugiada")
	if use_gear:
		gear_up(gs)


## Quanto vale un pezzo per il giocatore simulato (le statistiche piccole come Vigore valgono meno).
func gear_score(id: String) -> float:
	var p := Equipment.piece(id)
	var score := 0.0
	var weights := {"vigore": 0.35, "linfa": 0.4, "forza": 1.0, "cappello": 1.0, "spora": 0.8, "ifa": 1.2}
	for stat in p.get("bonus", {}):
		score += float(p["bonus"][stat]) * float(weights[stat])
	var t: Dictionary = p.get("tratti", {})
	score += float(t.get("rigenera", 0)) * 2.0 + float(t.get("linfa_turno", 0)) * 2.0 + float(t.get("spore_inizio", 0)) * 3.0
	score += float(t.get("spine", 0)) * 0.7 + float(t.get("veleno_dimezzato", 0)) * 2.0 + float(t.get("rapido_inizio", 0)) * 2.0
	return score


## Compra alla Bottega (tenendo da parte le ghiande per le gocce) e veste la squadra: il bravo dà i
## pezzi migliori a chi va in spedizione, il goffo compra e veste un po' a caso.
func gear_up(gs: Node) -> void:
	var shop := Equipment.shop_ids(gs.completed, gs.gear)
	if smart:
		shop.sort_custom(func(a: String, b: String) -> bool: return gear_score(a) > gear_score(b))
	else:
		shop.shuffle()
	for id in shop:
		var cost := Upgrades.price(gs.upgrades, int(Equipment.piece(id)["prezzo"]))
		if gs.ghiande - cost >= 40 and (smart or rng.randf() < 0.5):
			gs.ghiande -= cost
			gs.add_gear(id)
	for hid in gs.recruited:
		gs.hero_progress(hid)["gear"] = {}
	var pieces: Array[String] = []
	for id in gs.gear:
		for k in int(gs.gear[id]):
			pieces.append(String(id))
	if smart:
		pieces.sort_custom(func(a: String, b: String) -> bool: return gear_score(a) > gear_score(b))
	else:
		pieces.shuffle()
	for id in pieces:
		var slot := String(Equipment.piece(id)["posto"])
		for hid in gs.party_ids():
			var pr: Dictionary = gs.hero_progress(hid)
			if not pr["gear"].has(slot):
				pr["gear"][slot] = id
				break


## Spende i punti Micelio: ramo scelto per primo, poi l'ordine consigliato (bravo) o a caso.
func unlock_micelio(data: Dictionary, pr: Dictionary) -> void:
	var before := Progression.learned(data, pr)
	if branch >= 0:
		var order: Array = []
		for node in Progression.branches(data)[branch]["nodi"]:
			order.append(node["id"])
		Progression.auto_unlock(data, pr, order)
	if smart:
		Progression.auto_unlock(data, pr)
	else:
		while true:
			var open: Array[String] = []
			for node in Progression.all_nodes(data):
				if Progression.unlock_problem(data, pr, String(node["id"])) == "":
					open.append(String(node["id"]))
			if open.is_empty():
				break
			Progression.unlock(data, pr, open[rng.randi_range(0, open.size() - 1)])
	var fresh: Array[String] = []
	for id in Progression.learned(data, pr):
		if not id in before:
			fresh.append(id)
	if smart and not fresh.is_empty():
		# il giocatore esperto porta in battaglia le abilità più nuove (sono le più forti)
		var known := Progression.learned(data, pr)
		var equip: Array[String] = Progression.equipped(data, pr)
		for id in fresh:
			if id in equip:
				continue
			if equip.size() < Progression.MAX_EQUIPPED:
				equip.append(id)
			else:
				var oldest := equip[0]
				for e in equip:
					if Progression.find_node(data, e)["livello"] < Progression.find_node(data, oldest)["livello"]:
						oldest = e
				equip[equip.find(oldest)] = id
		pr["equip"] = equip
		assert(known.size() >= equip.size())
	else:
		Progression.auto_equip(data, pr, fresh)


## Una discesa nel Pozzo delle ife: piani su piani finché l'eroe non cade. Restituisce il piano.
func endless_run(gs: Node) -> int:
	gs.start_expedition(rng.randi() % 100000, "pozzo")
	var fl := 0
	while fl < 300:
		fl += 1
		gs.floor_number = fl
		if fl > 1:
			gs.rest_between_floors()
		var dungeon: Dictionary = gs.current_dungeon()
		spend_points(gs)
		if real_floors:
			_specials(gs, dungeon, fl)
			if play_floor(gs, dungeon, fl, {}) != "scala":
				deaths[fallen_to] = int(deaths.get(fallen_to, 0)) + 1
				break
			continue
		var items: Array = dungeon["oggetti"]
		gs.add_item(items[rng.randi_range(0, items.size() - 1)])
		_specials(gs, dungeon, fl)
		var kinds := Progression.enemy_kinds(dungeon, fl)
		var level := Progression.enemy_level(dungeon, fl)
		var lost := false
		for b in 3:
			var ids := []
			for k in (1 if rng.randf() < 0.55 else int(dungeon.get("max_gruppo", 3))):
				ids.append(kinds[rng.randi_range(0, kinds.size() - 1)])
			if not fight(gs, ids, level, 0):
				lost = true
				deaths["piano"] = int(deaths.get("piano", 0)) + 1
				break
		var g := Progression.guardian(dungeon, fl)
		if not lost and not g.is_empty():
			var ids: Array = [g["nemico"]]
			ids.append_array(g["scorta"])
			if fight(gs, ids, level, int(g["livelli_extra"]), g):
				gs.endless_gear()
			else:
				lost = true
				deaths[g["nemico"]] = int(deaths.get(g["nemico"], 0)) + 1
		if lost:
			break
	gs.end_expedition("sconfitta")
	return fl


## Spende i punti Nutrienti e Micelio (nel pozzo si fa in spedizione, dopo ogni salita di livello).
func spend_points(gs: Node) -> void:
	for hid in gs.recruited:
		var pr: Dictionary = gs.hero_progress(hid)
		var turn := 0
		while int(pr["nutrienti"]) > 0:
			var stat: String = all_in
			if stat == "":
				# il bravo divide tra Vigore, Cappello e la statistica d'attacco dell'eroe (Forza o Spora)
				var growth: Dictionary = GameData.combatants()["heroes"][hid]["crescita"]
				var attack := "spora" if float(growth.get("spora", 0)) > float(growth.get("forza", 0)) else "forza"
				stat = ["vigore", attack, "cappello"][turn % 3] if smart else ["vigore", "forza", "cappello", "spora", "linfa"][rng.randi_range(0, 4)]
			turn += 1
			if not Progression.spend_point(pr, stat):
				break
		unlock_micelio(GameData.combatants()["heroes"][hid], pr)


func endless_report(gs: Node, runs: int, only: String) -> void:
	for hero in GameData.combatants()["heroes"]:
		if only != "" and hero != only:
			continue
		var floors: Array[int] = []
		for r in runs:
			rng.seed = r + seed_offset
			gs.new_game()
			for h in GameData.combatants()["heroes"]:
				gs.recruit(h)
			gs.completed["radici"] = true
			gs.endless_hero = hero
			floors.append(endless_run(gs))
		floors.sort()
		var total := 0
		for f in floors:
			total += f
		var ends := PackedStringArray()
		for key in deaths:
			ends.append("%s %d" % [key, deaths[key]])
		deaths = {}
		print("%-9s piano medio %.1f · mediana %d · 10%% %d · 90%% %d · massimo %d" % [hero, float(total) / runs, floors[runs / 2], floors[runs / 10], floors[runs * 9 / 10], floors[runs - 1]])
		print("          cade su: %s" % ", ".join(ends))


func _initialize() -> void:
	var gs := root.get_node("GameState")
	var runs := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 200
	var skip: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("salta="):
			skip = arg.substr(6).split(",")
		if arg.begins_with("punti="):
			all_in = arg.substr(6)
		if arg == "bravo":
			smart = true
		if arg == "medio":
			smart = true
			slips = 0.5
		if arg == "senza_equip":
			use_gear = false
		if arg == "facile":
			BattleState.easy = true
		if arg == "schermata":
			field_mode = false
		if arg == "piani":
			real_floors = true
		if arg == "ia=semplice":
			FieldAI.lookahead = false
		if arg == "ia=aiuti":
			FieldAI.measured = false
		if arg.begins_with("diagnosi="):
			diag_limit = int(arg.substr(9))
		if arg.begins_with("parte="):
			body_stats = Progression.body_part(arg.get_slice("=", 1))["stats"]
		if arg.begins_with("ramo="):
			branch = int(arg.substr(5))
		if arg.begins_with("confronta="):
			compare = arg.substr(10)
		if arg.begins_with("banco="):
			bench = arg.substr(6)
		if arg.begins_with("tattica="):
			tactic = arg.substr(8)
		if arg.begins_with("semi_da="):
			seed_offset = int(arg.substr(8))
		if arg.begins_with("squadra="):
			wanted = arg.substr(8).split(",")
		if arg.begins_with("traccia="):
			trace_limit = int(arg.substr(8))
		if arg == "senza_eventi":
			no_events = true
		if arg == "senza_migliorie":
			use_upgrades = false
	var stats := {}
	var guardians := {}
	var falls := {}
	if "pozzo" in OS.get_cmdline_user_args():
		var only := ""
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("eroe="):
				only = arg.substr(5)
		endless_report(gs, runs, only)
		quit()
		return
	for r in runs:
		rng.seed = r + seed_offset
		choice_rng.seed = r + seed_offset
		gs.new_game()
		compared.clear()
		for id in GameData.dungeon_ids():
			if not compared.is_empty() and compared.size() == compare.split(",").size() and compare != "tutti":
				break
			if id in skip or Endless.is_endless(GameData.dungeons()[id]):
				continue
			# Un dungeon chiuso da una missione: si fa come se il giocatore l'avesse già consegnata
			var gate := String(GameData.dungeons()[id].get("richiede_missione", ""))
			if gate != "" and not Missions.delivered(gs.missions, gate):
				Missions.accept(gs.missions, gate)
				gs.mission_found(gate)
				gs.deliver_mission(gate)
			if not stats.has(id):
				stats[id] = {"tentativi": 0, "completati": 0, "livello": 0.0}
				falls[id] = {}
			var tries := 0
			var done := false
			while tries < MAX_TRIES and not done:
				tries += 1
				prepare(gs)
				var how := floor_expedition(gs, id, guardians if tries == 1 else {}) if real_floors else expedition(gs, id, guardians if tries == 1 else {})
				gs.dungeon_id = id
				gs.end_expedition(how)
				done = how == "completata"
				if not done:
					var where := fallen_to if fallen_to != "piano" else "piano %d" % gs.floor_number
					falls[id][where] = int(falls[id].get(where, 0)) + 1
			stats[id]["tentativi"] += tries
			if not done:
				break
			stats[id]["completati"] += 1
			var lv := 0.0
			for h in gs.party_ids():
				lv += float(gs.hero_progress(h)["level"])
			stats[id]["livello"] += lv / gs.party_ids().size()
	for id in stats:
		var s: Dictionary = stats[id]
		var done: int = maxi(1, s["completati"])
		print("%-10s completato %3d/%d · tentativi medi %.2f · livello medio alla fine %.1f" % [id, s["completati"], runs, float(s["tentativi"]) / runs, s["livello"] / done])
	for id in falls:
		if not falls[id].is_empty():
			print("%-10s cade su: %s" % [id, ", ".join(falls[id].keys().map(func(k: String) -> String: return "%s %d" % [k, falls[id][k]]))])
	print_metrics()
	if not upgrade_log.is_empty():
		var built: Array[String] = []
		for u in Upgrades.all():
			var n := int(upgrade_log.get(String(u["id"]), 0))
			built.append("%s %d (dopo %.1f dungeon)" % [u["id"], n, float(upgrade_log.get(String(u["id"]) + "_dopo", 0)) / maxf(1.0, n)])
		print("migliorie costruite (su %d campagne): %s" % [runs, ", ".join(built)])
	for g in guardians:
		print("%-17s battuto al primo incontro %d/%d" % [g, guardians[g]["vinto_primo"], guardians[g]["primo"]])
	for key in compare_totals:
		var t: Dictionary = compare_totals[key]
		var n := float(t["n"])
		print("%s: vinte %d/%d · eroi %.1f azioni su %.1f turni (danno %.1f l'una) · nemici %.1f azioni su %.1f turni (danno %.1f l'una)" % [key, t["vinte"], t["n"],
				float(t.get("h_azioni", 0)) / n, float(t.get("h_turni", 0)) / n, float(t.get("h_dmg", 0)) / maxf(1.0, float(t.get("h_azioni", 0))),
				float(t.get("e_azioni", 0)) / n, float(t.get("e_turni", 0)) / n, float(t.get("e_dmg", 0)) / maxf(1.0, float(t.get("e_azioni", 0)))])
		var moves: Array = []
		for k in t:
			if String(k).begins_with("m "):
				moves.append("%s %.1f" % [String(k).substr(2), float(t[k]) / n])
		print("   danno subito %.1f a scontro" % (float(t.get("e_dmg", 0)) / n))
		if bench == "":
			print("   ", ", ".join(moves))
	quit()


# --- piani veri ("piani") ------------------------------------------------------------------------
## Con "piani" le spedizioni si giocano su piani generati come nel gioco: il capo esplora le stanze,
## raccoglie quello che trova, i nemici girano per il piano coi loro comportamenti ed entrano negli
## scontri quando vedono la squadra; il giro è quello di DungeonRun._field_round. Gli scontri
## nascono dove capitano (corridoi, porte, stanze), e si misura come si comportano compagni e
## nemici: turni passati fermi, tempo prima di dare una mano, scontri nei corridoi (stampa_metriche).
var real_floors := false
## Parte delle stanze che il capo visita prima di scendere (se ha già visto la scala).
const EXPLORE_SHARE := 0.7
## Metriche degli scontri sui piani veri.
var fm := {}
var generator := DungeonGenerator.new()
## Con diagnosi=N stampa i primi N casi di compagni fermi lontano dai nemici. Con ia=semplice i
## compagni (e il capo bravo) scelgono solo da dove stanno, senza guardare un passo avanti; con
## ia=aiuti danno agli aiuti il valore pieno anche da lontano, come prima di FieldAI.measured.
var diag_limit := 0
## "senza_eventi": piani senza atmosfere, trappole e mercante (per confrontare).
var no_events := false
## Esperienza in più sul piano (atmosfera "brulichio").
var xp_bonus := 1.0
## Chi ha fermato la squadra sull'ultimo piano: l'id del guardiano, o "piano".
var fallen_to := "piano"


## Combatant -> l'ultima mossa di quel compagno (vedi _note_companion).
var _last_kind := {}


func _count(key: String, amount: float = 1.0) -> void:
	fm[key] = float(fm.get(key, 0.0)) + amount


func floor_expedition(gs: Node, id: String, guardians: Dictionary) -> String:
	var dungeon: Dictionary = GameData.dungeons()[id]
	gs.start_expedition(rng.randi() % 100000, id)
	for fl in range(1, int(dungeon["piani"]) + 1):
		gs.floor_number = fl
		if fl > 1:
			gs.rest_between_floors()
		_specials(gs, dungeon, fl)
		if play_floor(gs, dungeon, fl, guardians) != "scala":
			return "sconfitta"
	return "completata"


## Un piano intero: "scala" se la squadra scende, "sconfitta" se cade.
func play_floor(gs: Node, dungeon: Dictionary, fl: int, guardians: Dictionary) -> String:
	var seed_value: int = gs.floor_seed()
	var plan := dungeon
	if no_events:
		plan = dungeon.duplicate()
		plan.erase("eventi")
	var setup := FloorSetup.new(generator, plan, fl, seed_value, _avg_level(gs))
	var level := setup.level
	level.dark_radius = Upgrades.dark_radius(gs.upgrades)
	var foes := setup.foes
	var loot := setup.loot
	var events := setup.events
	var boss := setup.boss
	var mood := events.mood_info()
	xp_bonus = setup.xp_bonus
	_count("atmosfera_" + (events.mood if events.mood != "" else "nessuna"))
	if events.has_merchant():
		_count("mercanti")
		# chi incontra Gambasecca compra una rugiada se le ghiande bastano con larghezza
		if events.stock.has("rugiada"):
			var price := int(events.stock["rugiada"]["prezzo"])
			if gs.ghiande >= price * 3 and events.buy("rugiada"):
				gs.ghiande -= price
				gs.add_item("rugiada")
	_sim_bumps(gs, setup)
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	var fc := FieldCombat.new(party, level, hash([seed_value, "scontri"]), setup.enemy_level, dungeon.get("nemici_ridotti", {}))
	if String(mood.get("effetto", "")) == "recupero":
		fc.regen_every = int(mood.get("ogni", 2))
	if setup.cold:
		fc.cold = true
		fc.cold_every = Upgrades.cold_every(gs.upgrades, FieldCombat.COLD_EVERY)
		_light_ember(gs, fc)
	fc.tactic = tactic
	fc.guardian_soften = dungeon.get("guardiani_ridotti", dungeon.get("nemici_ridotti", {}))
	fc.state.inventory = gs.inventory
	var trail := FollowerTrail.new()
	trail.place(level, level.start, party.size() - 1)
	fc.place(party[0], level.start)
	for i in range(1, party.size()):
		fc.place(party[i], trail.cells[i - 1])
	fc.sync_enemies(foes.enemies)
	fallen_to = "piano"
	var visited := {}
	var goal := Vector2i(-1, -1)
	var dist_cache := {}
	var fight := {}
	var result := ""
	for step in 5000:
		var alive := fc.state.alive(Combatant.Side.HEROES)
		if alive.is_empty():
			result = "sconfitta"
			break
		var leader: Combatant = alive[0]
		var here: Vector2i = fc.cells[leader]
		for r in level.rooms:
			if r.has_point(here):
				visited[r] = true
		if fc.hot():
			_count("giri_scontro")
			_field_leader_turn(fc, leader)
		else:
			if level.get_tile(here) == DungeonFloor.STAIRS and (boss == null or not boss in foes.enemies):
				result = "scala"
				break
			_pick(gs, loot, here)
			# la meta si tiene finché non si arriva (o ogni tanto si rivede: oggetti, guardiano)
			if here == goal or goal.x < 0 or step % 30 == 0:
				goal = _explore_goal(level, here, loot, visited, boss, foes)
			if not dist_cache.has(goal):
				dist_cache.clear()
				dist_cache[goal] = level.walk_distances(goal)
			var walk: Dictionary = dist_cache[goal]
			var next := here
			for d in DungeonFloor.DIRECTIONS:
				var n: Vector2i = here + d
				if walk.has(n) and int(walk[n]) < int(walk.get(next, 1 << 20)):
					next = n
			_count("passi")
			if diag_limit > 0 and step > 4980:
				print("  passo %d: capo %s meta %s prossima %s nemico lì %s hot %s" % [step, here, goal, next, foes.at(next) != null, fc.hot()])
			if foes.at(next) != null:
				_note(leader, fc.bump_attack(leader, next))
				fc.round_cost = float(fc.state.actions["attacca"].get("costo", 100))
			elif next != here:
				_leader_walk(fc, leader, here, next, trail)
				_pick(gs, loot, next)
				fc.leader_stepped()
				if _sim_trap(fc, events, foes, next):
					result = "scala"
					break
				_sim_place(gs, setup, next)
		_floor_round(gs, fc, foes, leader, boss, fight, guardians)
	gs.store_party(fc.heroes, false)
	if boss != null and diag_limit > 0:
		print("BOSS %s p%d ancora=%s risultato %s" % [boss.kind, fl, boss in foes.enemies, result])
	if result == "":
		_count("piani_bloccati")
		if diag_limit > 0:
			var es: Array[String] = []
			for c in fc.engaged():
				es.append("%s %s %d/%d" % [c.id, fc.cells[c], c.hp, c.max_hp])
			var hs: Array[String] = []
			for h in fc.heroes:
				hs.append("%s %s %d" % [h.id, fc.cells[h], h.hp])
			var lead: Combatant = fc.state.alive(Combatant.Side.HEROES)[0]
			var near: Array[String] = []
			for e in foes.enemies:
				if fc.distance(e.cell, fc.cells[lead]) <= 3:
					near.append("%s %s %s hid=%s" % [e.kind, e.cell, e.behavior, e.hidden])
			print("BLOCCATO %s p%d hot=%s eroi %s nemici %s scala %s visitate %d/%d meta %s raggiungibile %s vicini %s tile %d" % [dungeon["name"], fl, fc.hot(), hs, es, level.stairs, visited.size(), level.rooms.size(), goal, level.walk_distances(goal).has(fc.cells[lead]), near, level.get_tile(goal)])
		result = "sconfitta" if fc.state.alive(Combatant.Side.HEROES).is_empty() else "scala"
	return result


## Al freddo chi ha imparato la Brace la accende appena arriva, se gli resta linfa per combattere.
func _light_ember(gs: Node, fc: FieldCombat) -> void:
	var cost := int(GameData.actions()["brace"].get("linfa", 0))
	for h in fc.heroes:
		var learned := Progression.learned(GameData.combatants()["heroes"][h.id], gs.hero_progress(h.id))
		if h.is_alive() and "brace" in learned and h.linfa >= cost * 3:
			h.linfa -= cost
			fc.cold = false
			_count("bracieri")
			return


## Il capo cammina su `cell`: le trappole che si notano le gira intorno (qui: non scattano), le
## altre scattano come nel gioco. Vero se la squadra cade al piano di sotto (buca).
func _sim_trap(fc: FieldCombat, events: FloorEvents, foes: FloorEnemies, cell: Vector2i) -> bool:
	if events.trap_visible(cell):
		return false
	var trap := events.step_on(cell)
	if trap.is_empty():
		events.notice_near(cell)
		return false
	_count("trappole")
	match String(trap.get("effetto", "")):
		"danno", "buca":
			for h in fc.heroes:
				if h.is_alive():
					var lost := FloorEvents.trap_damage(h.hp, h.max_hp, float(trap.get("danno", 0.1)))
					h.hp -= lost
					_count("danno_trappole", lost)
		"allarme":
			foes.alarm = events.alarm
		"linfa":
			for h in fc.heroes:
				if h.is_alive():
					h.linfa = maxi(0, h.linfa - ceili(h.max_linfa * float(trap.get("danno", 0.15))))
	return String(trap.get("effetto", "")) == "buca"


## Il luogo del piano, quando il capo ci cammina sopra (le regole sono in FloorPlace, gli effetti
## come in PlaceEffects). Il ghiaccio, le buche e i soffioni non cambiano gli scontri: qui non contano.
func _sim_place(gs: Node, setup: FloorSetup, cell: Vector2i) -> void:
	var place := setup.place
	if place.kind == "gallerie":
		return
	var event := place.step_on(cell)
	if event.is_empty():
		return
	_count("luogo_" + place.kind)
	match place.kind:
		"mucchi":
			if event["trovato"] == "oggetto":
				gs.add_item(setup.random_item(rng))
			elif event["trovato"] == "ghiande":
				gs.ghiande += rng.randi_range(4, 10)
			else:
				_sim_ambush(setup, setup.random_kind(rng), cell)
		"dispensa":
			gs.add_item(event["oggetto"])
			if event["furto"]:
				_sim_ambush(setup, "formica", cell)
				_sim_ambush(setup, "formica", cell)
				setup.foes.alarm = FloorPlace.THEFT_STEPS
		"lucine":
			setup.level.dark_radius += 1
			setup.level.dark = setup.level.dark and not event["tutte"]
		"fuoco_fatuo":
			var loot := FloorFeatures.chest_loot(GameData.dungeons()[gs.dungeon_id], true, rng.randi())
			for id in loot["oggetti"]:
				gs.add_item(id, int(loot["oggetti"][id]))
			gs.ghiande += int(loot["ghiande"])


## Un nemico salta fuori accanto a `cell`.
func _sim_ambush(setup: FloorSetup, kind: String, cell: Vector2i) -> void:
	for d in DungeonFloor.DIRECTIONS:
		if setup.level.get_tile(cell + d) == DungeonFloor.FLOOR and setup.foes.at(cell + d) == null:
			setup.foes.enemies.append(FloorEnemies.MapEnemy.new(kind, cell + d))
			return


## I luoghi dove si urta qualcosa (e la stanzetta delle gallerie), come li userebbe un giocatore: due
## volte su tre, senza andarli a cercare a piedi. La barchetta no: qui i piani si giocano interi.
func _sim_bumps(gs: Node, setup: FloorSetup) -> void:
	var place := setup.place
	if not place.kind in ["nido", "dormiente", "gallerie", "spaventapasseri"]:
		return
	for cell in place.things if place.kind == "dormiente" else [Vector2i.ZERO]:
		if rng.randf() > 0.66:
			continue
		_count("luogo_" + place.kind)
		match place.kind:
			"spaventapasseri":
				setup.foes.scared = FloorPlace.SCARE_STEPS
			"nido":
				if int(gs.inventory.get(place.wants, 0)) > 0:
					gs.inventory[place.wants] -= 1
					gs.add_item(place.gives)
			_:
				var loot := FloorFeatures.chest_loot(GameData.dungeons()[gs.dungeon_id], true, rng.randi())
				for id in loot["oggetti"]:
					gs.add_item(id, int(loot["oggetti"][id]))
				if place.kind == "gallerie":
					gs.ghiande += int(loot["ghiande"])
				else:
					for c in gs.build_party():
						gs.party_status[c.id] = {"hp": c.hp, "linfa": maxi(0, c.linfa - ceili(c.max_linfa * FloorPlace.UNTIE_COST))}


func _pick(gs: Node, loot: FloorItems, cell: Vector2i) -> void:
	var found := loot.pick_up(cell)
	if found == "ghiande":
		gs.ghiande += int(GameData.items()["ghiande"].get("valuta", 3))
	elif found != "":
		gs.add_item(found)


func _avg_level(gs: Node) -> int:
	var total := 0
	for h in gs.party_ids():
		total += int(gs.hero_progress(h)["level"])
	return total / maxi(1, gs.party_ids().size())


## Dove va il capo fuori dagli scontri: un oggetto in vista lì vicino, la stanza non visitata più
## vicina (finché non ne ha viste abbastanza e la scala), il guardiano di metà dungeon, la scala.
func _explore_goal(level: DungeonFloor, here: Vector2i, loot: FloorItems, visited: Dictionary, boss: FloorEnemies.MapEnemy, foes: FloorEnemies) -> Vector2i:
	var walk := level.walk_distances(here)
	var best := Vector2i(-1, -1)
	var best_d := 7
	for c in loot.items:
		var d: int = walk.get(c, 1 << 20)
		if d < best_d and level.line_clear(here, c):
			best_d = d
			best = c
	if best.x >= 0:
		return best
	if boss != null and boss in foes.enemies and not boss.guardian.get("sulla_scala", false):
		return boss.cell
	if float(visited.size()) < level.rooms.size() * EXPLORE_SHARE:
		best_d = 1 << 20
		for r in level.rooms:
			if visited.has(r):
				continue
			var center: Vector2i = r.get_center()
			var d: int = walk.get(center, 1 << 20)
			if d < best_d:
				best_d = d
				best = center
		if best.x >= 0:
			return best
	return level.stairs


## Il capo fa un passo fuori dagli scontri: la fila lo segue (come DungeonRun._field_follow).
func _leader_walk(fc: FieldCombat, leader: Combatant, here: Vector2i, next: Vector2i, trail: FollowerTrail) -> void:
	var mates: Array[Combatant] = []
	for c in fc.state.alive(Combatant.Side.HEROES):
		if c != leader:
			mates.append(c)
	var before: Array[Vector2i] = []
	for i in mates.size():
		before.append(fc.cells[mates[i]])
	trail.cells.assign(before)
	trail.advance(here, next)
	for i in mates.size():
		var was: Vector2i = before[i]
		var want: Vector2i = trail.cells[i]
		if absi(want.x - was.x) + absi(want.y - was.y) > 1:
			trail.cells[i] = FollowerTrail.catch_up(fc.level, was, want, func(n: Vector2i) -> bool: return n == next or fc.at(n) != null)
		# mai due sulla stessa casella: chi la troverebbe occupata resta dov'è
		if trail.cells[i] == next or trail.cells.slice(0, i).has(trail.cells[i]):
			trail.cells[i] = was
		fc.place(mates[i], trail.cells[i])
	fc.place(leader, next)


## Il giro dopo la mossa del capo, come DungeonRun._field_round.
func _floor_round(gs: Node, fc: FieldCombat, foes: FloorEnemies, leader: Combatant, boss: FloorEnemies.MapEnemy, fight: Dictionary, guardians: Dictionary) -> void:
	fc.sync_enemies(foes.enemies)
	var was_hot := fc.hot()
	var boss_key := ""
	fc.begin_round(leader)
	if boss != null and boss in foes.enemies and not fc.is_engaged(fc.combatant_for(boss)) and _seen_by_party(fc, boss.cell, 4):
		_wake_boss(fc, foes, boss)
		boss_key = String(boss.kind)
		if not guardians.has(boss_key):
			guardians[boss_key] = {"primo": 0, "vinto_primo": 0, "seen": {}}
	var engageable: Array[FloorEnemies.MapEnemy] = []
	if foes.scared <= 0 and not foes.outclassed:
		var seen := {}
		for h in fc.state.alive(Combatant.Side.HEROES):
			if h == leader or fc.hot():
				for c in fc.level.visible_cells(fc.cells[h]):
					seen[c] = true
		for e in foes.enemies:
			if not e.hidden and not e.is_guardian() and not e.rare and e.behavior != "timido" and seen.has(e.cell):
				engageable.append(e)
	fc.update_engagement(engageable)
	if fc.hot() and not was_hot:
		_count("scontri")
		var keep := String(fight.get("boss", ""))
		fight.clear()
		if keep != "":
			fight["boss"] = keep
		fight["giri"] = 0
		if not fc.level.room_at(fc.cells[leader]).has_area():
			_count("scontri_in_corridoio")
		for c in fc.state.alive(Combatant.Side.HEROES):
			if c != leader:
				fight["primo_" + c.id] = -1
				# quanto lontano dal capo comincia ogni compagno
				var gap := int(fc.level.walk_distances(fc.cells[leader]).get(fc.cells[c], 99))
				_count("inizio_n")
				_count("inizio_dal_capo", gap)
				_count("inizio_lontani", 1.0 if gap > 4 else 0.0)
	if boss_key != "":
		fight["boss"] = boss_key
	if fc.hot():
		fight["giri"] = int(fight.get("giri", 0)) + 1
		for c in fc.state.alive(Combatant.Side.HEROES):
			if c == leader:
				continue
			fc.gain(c)
			var did := ""
			for k in FieldCombat.MAX_TURNS:
				var kind := fc.turn_kind(c)
				if kind == FieldCombat.Turn.NONE or not c.is_alive() or not fc.hot():
					break
				if kind == FieldCombat.Turn.FULL:
					fc.start(c)
				if not c.is_alive():
					break
				if kind == FieldCombat.Turn.FULL and _field_heal(fc, c):
					fc.spend(c, "usa_oggetto")
					did = "azione"
					continue
				var at_before: Vector2i = fc.cells[c]
				var turn := fc.auto_turn(c, kind == FieldCombat.Turn.STEP)
				if turn["waited"]:
					break
				_note(c, turn["events"])
				if String(turn["action"]) != "":
					_note_companion(fc, c, String(turn["action"]), int(fight["giri"]))
					did = "azione"
				elif at_before != fc.cells[c]:
					if did == "":
						did = "passo"
				elif kind == FieldCombat.Turn.FULL:
					did = "fermo" if did == "" else did
			if did == "":
				did = "attesa"
			# chi aspetta col nemico accanto sta solo prendendo tempo; chi aspetta lontano no
			if did == "attesa" or did == "fermo":
				var near := fc.nearest_opponent(c)
				if near != null and fc.distance(fc.cells[near], fc.cells[c]) > 1:
					did += "_lontano"
			_count("compagno_" + did)
			if did == "fermo_lontano" and int(fm.get("debug_fermo", 0)) < diag_limit:
				_count("debug_fermo")
				var near := fc.nearest_opponent(c)
				var best := FieldAI.best_move(fc, c)
				var ring: Array[String] = []
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n: Vector2i = fc.cells[c] + d
					ring.append("#" if not fc.level.is_walkable(n) else ("E" if fc.at(n) != null and fc.at(n).side != c.side else ("H" if fc.at(n) != null else ".")))
				print("FERMO %s at %s corr=%s foe %s at %s d=%d walk=%d best=%s ring=%s leader=%s" % [c.id, fc.cells[c], not fc.level.room_at(fc.cells[c]).has_area(), near.id, fc.cells[near], fc.distance(fc.cells[c], fc.cells[near]), int(fc.level.walk_distances(fc.cells[c]).get(fc.cells[near], -1)), best, "".join(ring), fc.cells[leader]])
			if did == "azione" and int(fight.get("primo_" + c.id, 0)) == -1:
				fight["primo_" + c.id] = int(fight["giri"])
				_count("primo_aiuto_giri", float(fight["giri"]))
				_count("primo_aiuto_n")
	var acted: Array = []
	for c in fc.engaged():
		var e := fc.map_enemy(c)
		if e == null:
			continue
		acted.append(e)
		fc.gain(c)
		for k in FieldCombat.MAX_TURNS:
			var kind := fc.turn_kind(c)
			if kind == FieldCombat.Turn.NONE or not c.is_alive() or fc.state.alive(Combatant.Side.HEROES).is_empty():
				break
			if kind == FieldCombat.Turn.FULL:
				fc.start(c)
			if not c.is_alive():
				break
			var at_before: Vector2i = fc.cells[c]
			var turn := fc.auto_turn(c, kind == FieldCombat.Turn.STEP)
			if turn["waited"]:
				_count("nemico_attesa")
				break
			_note(c, turn["events"])
			if String(turn["action"]) != "":
				_count("nemico_azione")
			elif at_before != fc.cells[c]:
				_count("nemico_passo")
			elif e.is_guardian() and e.guardian.get("sulla_scala", false):
				_count("nemico_sulla_scala")
			else:
				var near := fc.nearest_opponent(c)
				var far := near != null and fc.distance(fc.cells[near], fc.cells[c]) > 1
				_count("nemico_fermo" + ("_lontano" if far else ""))
				if far and int(fm.get("debug_nemico", 0)) < diag_limit:
					_count("debug_nemico")
					var ring: Array[String] = []
					for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						var n: Vector2i = fc.cells[c] + d
						ring.append("#" if not fc.level.is_walkable(n) else ("H" if fc.at(n) != null and fc.at(n).side != c.side else ("E" if fc.at(n) != null else ".")))
					print("NEMICO FERMO %s at %s verso %s at %s d=%d mossa %s ring=%s" % [c.id, fc.cells[c], near.id, fc.cells[near], fc.distance(fc.cells[c], fc.cells[near]), FieldAI.enemy_move(fc, c), "".join(ring)])
			for ev in turn["events"]:
				if String(ev.get("type", "")) == "damage" and (ev["target"] as Combatant).side == Combatant.Side.HEROES:
					_count("danno_subito", float(ev["amount"]))
			for s in turn["path"]:
				e.cell = s
	_floor_collect(gs, fc, foes, fight, guardians)
	if leader.is_alive():
		var occupied: Array[Vector2i] = []
		for h in fc.heroes:
			if h.is_alive():
				occupied.append(fc.cells[h])
		foes.take_turn(fc.cells[leader], occupied, acted)
		fc.sync_enemies(foes.enemies)
		fc.start(leader)
	fc.calm_turn()
	if was_hot and not fc.hot() and not fc.state.alive(Combatant.Side.HEROES).is_empty():
		_count("giri_per_scontro", float(fight.get("giri", 0)))
	# il guardiano: vinto quando cade, perso quando cade la squadra
	if fight.has("boss"):
		var key: String = fight["boss"]
		var down := not boss in foes.enemies
		if down or fc.state.alive(Combatant.Side.HEROES).is_empty():
			guardians[key]["primo"] += 1
			if down:
				guardians[key]["vinto_primo"] += 1
			else:
				fallen_to = key
			fight.erase("boss")


## Che mossa ha fatto un compagno: colpo, cura o aiuto (potenziamenti, difese, linfa, tempo),
## quante di fila sono aiuti e quante da lontano.
func _note_companion(fc: FieldCombat, c: Combatant, id: String, fight_round: int) -> void:
	var action: Dictionary = GameData.actions()[id]
	var kind := "colpo"
	if not MapBattle.is_offensive(action):
		kind = "aiuto" if FieldCombat.is_help(action) else "cura"
	_count("mossa_" + kind)
	_count("mossa_%s:%s" % [c.id, kind])
	if fight_round <= 2:
		_count("inizio_mossa_" + kind)
	if kind == "aiuto" and _last_kind.get(c, "") == "aiuto":
		_count("aiuti_di_fila")
	_last_kind[c] = kind
	var near := fc.nearest_opponent(c)
	if kind == "aiuto" and near != null and fc.distance(fc.cells[near], fc.cells[c]) > 3:
		_count("aiuti_da_lontano")
	if kind != "colpo":
		_count("aiuto:" + id)


func _party_hp(fc: FieldCombat) -> int:
	var total := 0
	for h in fc.heroes:
		total += maxi(0, h.hp)
	return total


func _seen_by_party(fc: FieldCombat, cell: Vector2i, radius: int) -> bool:
	for h in fc.state.alive(Combatant.Side.HEROES):
		if fc.distance(fc.cells[h], cell) <= radius and fc.sees(fc.cells[h], cell):
			return true
	return false


## Il guardiano si sveglia con la sua scorta accanto (come DungeonRun._field_wake_guardian).
func _wake_boss(fc: FieldCombat, foes: FloorEnemies, e: FloorEnemies.MapEnemy) -> void:
	fc.forget(e)
	fc.level_bonus[e] = int(e.guardian.get("livelli_extra", 0))
	fc.enter(fc.combatant_for(e))
	var free: Array[Vector2i] = []
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var spot: Vector2i = e.cell + d
		if fc.level.get_tile(spot) == DungeonFloor.FLOOR and foes.at(spot) == null and fc.at(spot) == null:
			free.append(spot)
	for kind in e.guardian.get("scorta", []):
		if free.is_empty():
			break
		var guard := FloorEnemies.MapEnemy.new(String(kind), free.pop_front())
		guard.alert = 2
		foes.enemies.append(guard)
		fc.level_bonus[guard] = 0
		fc.enter(fc.combatant_for(guard))


## Nemici caduti: esperienza, ghiande e bottino; i guardiani lasciano il loro.
func _floor_collect(gs: Node, fc: FieldCombat, foes: FloorEnemies, fight: Dictionary, guardians: Dictionary) -> void:
	for e in fc.fallen_enemies():
		var c: Combatant = fc.enemy_of[e]
		if not gs.reward(roundi(c.xp * xp_bonus), c.ghiande).is_empty():
			for hid in gs.recruited:
				unlock_micelio(GameData.combatants()["heroes"][hid], gs.hero_progress(hid))
		var dropped: Dictionary = GameData.combatants()["enemies"][e.kind].get("bottino", {})
		for item_id in dropped:
			gs.add_item(item_id, int(dropped[item_id]))
		if e.is_guardian():
			for item_id in e.guardian.get("bottino", {}):
				gs.add_item(item_id, int(e.guardian["bottino"][item_id]))
			if gs.in_endless():
				gs.endless_gear()
			else:
				gs.guardian_gear(e.kind)
				gs.guardian_amber(e.guardian)
		foes.remove(e)
		fc.forget(e)


func print_metrics() -> void:
	if fm.is_empty():
		return
	var fights := maxf(1.0, float(fm.get("scontri", 0)))
	print("passi fuori dagli scontri: %d" % int(fm.get("passi", 0)))
	print("scontri %d · %.1f giri l'uno · %.0f%% nei corridoi · danno subito %.1f a scontro · piani bloccati %d" % [fights,
			float(fm.get("giri_per_scontro", 0)) / fights, 100.0 * float(fm.get("scontri_in_corridoio", 0)) / fights,
			float(fm.get("danno_subito", 0)) / fights, int(fm.get("piani_bloccati", 0))])
	print("eventi: trappole scattate %d (PV persi %d) · mercanti %d · atmosfere %s" % [int(fm.get("trappole", 0)),
			int(fm.get("danno_trappole", 0)), int(fm.get("mercanti", 0)),
			", ".join(fm.keys().filter(func(k: String) -> bool: return k.begins_with("atmosfera_")).map(func(k: String) -> String: return "%s %d" % [k.substr(10), int(fm[k])]))])
	print("luoghi: " + ", ".join(fm.keys().filter(func(k: String) -> bool: return k.begins_with("luogo_")).map(func(k: String) -> String: return "%s %d" % [k.substr(6), int(fm[k])])))
	var turns := 0.0
	for k in fm:
		if String(k).begins_with("compagno_"):
			turns += float(fm[k])
	var parts: Array[String] = []
	for k in ["azione", "passo", "attesa", "attesa_lontano", "fermo", "fermo_lontano"]:
		parts.append("%s %.1f%%" % [k, 100.0 * float(fm.get("compagno_" + k, 0)) / maxf(1.0, turns)])
	print("giri dei compagni negli scontri: " + " · ".join(parts))
	var et := 0.0
	for k in ["azione", "passo", "attesa", "fermo", "fermo_lontano"]:
		et += float(fm.get("nemico_" + k, 0))
	var eparts: Array[String] = []
	for k in ["azione", "passo", "attesa", "fermo", "fermo_lontano"]:
		eparts.append("%s %.1f%%" % [k, 100.0 * float(fm.get("nemico_" + k, 0)) / maxf(1.0, et)])
	print("turni dei nemici negli scontri: " + " · ".join(eparts))
	print("primo aiuto di un compagno dopo %.2f giri in media" % (float(fm.get("primo_aiuto_giri", 0)) / maxf(1.0, float(fm.get("primo_aiuto_n", 0)))))
	var started := maxf(1.0, float(fm.get("inizio_n", 0)))
	print("compagni a inizio scontro: %.1f caselle dal capo in media · oltre 4 caselle %.0f%%" % [float(fm.get("inizio_dal_capo", 0)) / started, 100.0 * float(fm.get("inizio_lontani", 0)) / started])
	print("mosse dei compagni: %s · nei primi due giri: %s" % [_shares("mossa_"), _shares("inizio_mossa_")])
	for h in GameData.combatants()["heroes"]:
		if fm.has("mossa_%s:colpo" % h):
			print("  %s: %s" % [h, _shares("mossa_%s:" % h)])
	var helps := maxf(1.0, float(fm.get("mossa_aiuto", 0)))
	print("aiuti: %.0f%% subito dopo un altro aiuto · %.0f%% con i nemici oltre 3 caselle" % [100.0 * float(fm.get("aiuti_di_fila", 0)) / helps, 100.0 * float(fm.get("aiuti_da_lontano", 0)) / helps])
	var used: Array = fm.keys().filter(func(k: String) -> bool: return k.begins_with("aiuto:"))
	used.sort_custom(func(a: String, b: String) -> bool: return fm[a] > fm[b])
	print("  più usati: " + ", ".join(used.slice(0, 10).map(func(k: String) -> String: return "%s %d" % [k.substr(6), int(fm[k])])))


## "colpo 70% · cura 10% · aiuto 20%" dalle metriche che cominciano con `prefix`.
func _shares(prefix: String) -> String:
	var kinds := ["colpo", "cura", "aiuto"]
	var total := 0.0
	for k in kinds:
		total += float(fm.get(prefix + k, 0))
	return " · ".join(kinds.map(func(k: String) -> String: return "%s %.0f%%" % [k, 100.0 * float(fm.get(prefix + k, 0)) / maxf(1.0, total)]))
