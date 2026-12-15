extends SceneTree
## Simulatore di bilanciamento: gioca da solo la campagna con scelte semi casuali (più goffe di un
## giocatore vero), punti Nutrienti spesi a caso, un oggetto raccolto per piano e qualche Goccia di
## rugiada comprata prima di partire. I dungeon si affrontano in ordine e si ritenta finché non si
## completano (al massimo 8 volte); chi si unisce alla squadra entra come nel gioco.
##   godot --headless --path . --script res://tools/balance_sim.gd -- 200
## L'argomento è il numero di campagne simulate; dopo si può aggiungere salta=grotta,... per
## lasciare fuori i dungeon facoltativi e vedere la campagna principale da sola. Stampa, per ogni dungeon, i tentativi medi,
## quante volte cade ogni guardiano al primo incontro e il livello medio della squadra alla fine.

const MAX_TRIES := 8

var rng := RandomNumberGenerator.new()


func hero_move(state: BattleState, hero: Combatant) -> Dictionary:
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


func fight(gs: Node, ids: Array, level: int, bonus: int) -> bool:
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	var state := BattleState.with_party(party, ids, rng.randi(), level, bonus)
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
	gs.reward(state.total_xp(), state.total_ghiande())
	gs.store_party(party)
	return true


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
			if not won:
				return "sconfitta"
	return "completata"


func prepare(gs: Node) -> void:
	for hid in gs.recruited:
		var pr: Dictionary = gs.hero_progress(hid)
		while int(pr["nutrienti"]) > 0:
			Progression.spend_point(pr, ["vigore", "forza", "cappello", "spora", "linfa"][rng.randi_range(0, 4)])
	var price := int(GameData.items()["rugiada"]["prezzo"])
	while int(gs.inventory.get("rugiada", 0)) < 4 and gs.ghiande >= price:
		gs.ghiande -= price
		gs.add_item("rugiada")


func _initialize() -> void:
	var gs := root.get_node("GameState")
	var runs := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 200
	var skip: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("salta="):
			skip = arg.substr(6).split(",")
	var stats := {}
	var guardians := {}
	for r in runs:
		rng.seed = r
		gs.new_game()
		for id in GameData.dungeon_ids():
			if id in skip:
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
