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
## Con ramo=N (0, 1 o 2) ogni eroe punta prima tutto sul suo ramo N: serve a vedere che ogni
## build regge, non solo quella pensata per l'eroe. L'equipaggiamento si compra alla Bottega (tenendo
## 40 ghiande per le gocce) e lo lasciano i guardiani; con senza_equip si gioca senza. Con facile si
## gioca in modalità facile (nemici più deboli, niente perso quando la squadra cade).
## Con pozzo simula solo il Pozzo delle ife: ogni eroe scende da solo dal livello 1 finché non cade
## (eroe=chiodino per uno solo); stampa il piano raggiunto (media, mediana, 10% e 90%).
## Con campo gli scontri della Lettiera si giocano dentro l'esplorazione (FieldCombat, l'opzione
## "Sulla mappa"): una stanza aperta, i nemici a 4-6 caselle, il capo e i compagni che agiscono da
## soli; se cade il capo la squadra si ritira.

const MAX_TRIES := 8

var rng := RandomNumberGenerator.new()
## Dove vanno i Nutrienti: "" = a caso, altrimenti tutti su quella statistica.
var all_in := ""
## Con "bravo" gli eroi giocano come un giocatore esperto: curano in tempo e usano la mossa che
## fa più danni sul nemico più debole.
var smart := false
## Ramo del Micelio da far crescere per primo (-1 = nessuno).
var branch := -1
## Con "senza_equip" il simulatore ignora l'equipaggiamento (per confrontare).
var use_gear := true
## Nel pozzo: dove finiscono le discese (id del guardiano o "piano").
var deaths := {}
## Con "campo" la Lettiera si combatte sulla mappa (FieldCombat).
var field_mode := false


func hero_move(state: BattleState, hero: Combatant) -> Dictionary:
	if smart:
		return smart_move(state, hero)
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


func fight(gs: Node, ids: Array, level: int, bonus: int, guardian := false) -> bool:
	if field_mode and gs.dungeon_id == "lettiera":
		return field_fight(gs, ids, level, bonus, guardian)
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	var soften: Dictionary = gs.current_dungeon().get("nemici_ridotti", {})
	if guardian:
		soften = gs.current_dungeon().get("guardiani_ridotti", soften)
	var state := BattleState.with_party(party, ids, rng.randi(), level, bonus, soften)
	state.inventory = gs.inventory
	while state.outcome() == "" and state.turn_count < 500:
		var actor := state.next_actor()
		state.start_turn(actor)
		if not actor.is_alive() or state.outcome() != "":
			continue
		if actor.side == Combatant.Side.HEROES:
			var m := hero_move(state, actor)
			if m["kind"] == "item":
				state.use_item(actor, m["id"], m["target"])
			else:
				state.perform(actor, m["id"], m["target"])
		else:
			var m := state.choose_enemy_move(actor)
			state.perform(actor, m["action"], m["target"])
	if state.outcome() != "win":
		return false
	if not gs.reward(state.total_xp(), state.total_ghiande()).is_empty():
		# i punti Micelio si spendono anche in spedizione (Tab, poi M)
		for hid in gs.recruited:
			unlock_micelio(GameData.combatants()["heroes"][hid], gs.hero_progress(hid))
	gs.store_party(party)
	return true


## Lo stesso scontro dentro l'esplorazione: stanza 16x10 con una colonna, squadra a sinistra,
## nemici a destra (il primo è il guardiano, se c'è). Ogni giro: il capo, i compagni, i nemici,
## ognuno secondo la sua velocità.
func field_fight(gs: Node, ids: Array, level: int, bonus: int, guardian: bool) -> bool:
	var floor_level := DungeonFloor.new(18, 12)
	floor_level.carve_rect(Rect2i(1, 1, 16, 10))
	floor_level.set_tile(Vector2i(8, 4), DungeonFloor.WALL)
	floor_level.rooms.append(Rect2i(1, 1, 16, 10))
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	var soften: Dictionary = gs.current_dungeon().get("nemici_ridotti", {})
	var fc := FieldCombat.new(party, floor_level, rng.randi(), level, soften)
	fc.guardian_soften = gs.current_dungeon().get("guardiani_ridotti", soften)
	fc.state.inventory = gs.inventory
	for i in party.size():
		fc.place(party[i], Vector2i(3, 4 + i))
	var foes: Array[FloorEnemies.MapEnemy] = []
	for i in ids.size():
		var e := FloorEnemies.MapEnemy.new(String(ids[i]), Vector2i(rng.randi_range(8, 10), 3 + i * 2))
		if guardian and i == 0:
			e.guardian = {"nemico": ids[0]}
			fc.level_bonus[e] = bonus
		foes.append(e)
	fc.sync_enemies(foes)
	for e in foes:
		fc.state.combatants.append(fc.combatant_for(e))
	var rounds := 0
	# se il capo cade guida il primo compagno in piedi: si perde quando cadono tutti
	while fc.hot() and not fc.state.alive(Combatant.Side.HEROES).is_empty() and rounds < 300:
		rounds += 1
		var leader: Combatant = fc.state.alive(Combatant.Side.HEROES)[0]
		var order: Array[Combatant] = [leader]
		for c in party:
			if c != leader:
				order.append(c)
		order.append_array(fc.engaged())
		for c in order:
			var times := 1 if c == leader else fc.actions_this_round(c, leader)
			for k in times:
				if not c.is_alive() or not fc.hot() or fc.state.alive(Combatant.Side.HEROES).is_empty():
					break
				fc.start(c)
				if not c.is_alive():
					break
				if c.side == Combatant.Side.HEROES and _field_heal(fc, c):
					continue
				fc.auto_turn(c)
	if fc.state.alive(Combatant.Side.HEROES).is_empty():
		return false
	var xp := 0
	var acorns := 0
	for e in foes:
		xp += fc.enemy_of[e].xp
		acorns += fc.enemy_of[e].ghiande
	for h in party:
		gs.party_status[h.id] = {"hp": h.hp, "linfa": h.linfa}
	if not gs.reward(xp, acorns).is_empty():
		for hid in gs.recruited:
			unlock_micelio(GameData.combatants()["heroes"][hid], gs.hero_progress(hid))
	# chi è a terra si rialza con 1 PV (come nel gioco, al piano dopo: qui subito, per semplicità)
	var fresh: Array[Combatant] = []
	fresh.assign(gs.build_party())
	gs.store_party(fresh, false)
	return true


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
				return "sconfitta"
		var g := Progression.guardian(dungeon, fl)
		if not g.is_empty():
			var ids: Array = [g["nemico"]]
			ids.append_array(g["scorta"])
			var won := fight(gs, ids, level, int(g["livelli_extra"]))
			var key: String = g["nemico"]
			if not guardians.has(key):
				guardians[key] = {"primo": 0, "vinto_primo": 0, "seen": {}}
			guardians[key]["primo"] += 1
			if won:
				guardians[key]["vinto_primo"] += 1
				for item_id in g.get("bottino", {}):
					gs.add_item(item_id, int(g["bottino"][item_id]))
				gs.guardian_gear(key)
			if not won:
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


func prepare(gs: Node) -> void:
	for hid in gs.recruited:
		var pr: Dictionary = gs.hero_progress(hid)
		while int(pr["nutrienti"]) > 0:
			var stat: String = all_in if all_in != "" else ["vigore", "forza", "cappello", "spora", "linfa"][rng.randi_range(0, 4)]
			Progression.spend_point(pr, stat)
		unlock_micelio(GameData.combatants()["heroes"][hid], pr)
	var price := int(GameData.items()["rugiada"]["prezzo"])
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
		var cost := int(Equipment.piece(id)["prezzo"])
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
			for r in Progression.branches(data):
				for node in r["nodi"]:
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
			if fight(gs, ids, level, int(g["livelli_extra"]), true):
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
			Progression.spend_point(pr, stat)
		unlock_micelio(GameData.combatants()["heroes"][hid], pr)


func endless_report(gs: Node, runs: int, only: String) -> void:
	for hero in GameData.combatants()["heroes"]:
		if only != "" and hero != only:
			continue
		var floors: Array[int] = []
		for r in runs:
			rng.seed = r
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
		if arg == "senza_equip":
			use_gear = false
		if arg == "facile":
			BattleState.easy = true
		if arg == "campo":
			field_mode = true
		if arg.begins_with("ramo="):
			branch = int(arg.substr(5))
	var stats := {}
	var guardians := {}
	if "pozzo" in OS.get_cmdline_user_args():
		var only := ""
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("eroe="):
				only = arg.substr(5)
		endless_report(gs, runs, only)
		quit()
		return
	for r in runs:
		rng.seed = r
		gs.new_game()
		for id in GameData.dungeon_ids():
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
			var tries := 0
			var done := false
			while tries < MAX_TRIES and not done:
				tries += 1
				prepare(gs)
				var how := expedition(gs, id, guardians if tries == 1 else {})
				gs.dungeon_id = id
				gs.end_expedition(how)
				done = how == "completata"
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
	for g in guardians:
		print("%-17s battuto al primo incontro %d/%d" % [g, guardians[g]["vinto_primo"], guardians[g]["primo"]])
	quit()
