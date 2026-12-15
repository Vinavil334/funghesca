extends SceneTree
## Simulatore di bilanciamento: gioca da solo 300 spedizioni nella Lettiera di foglie, con scelte
## semi casuali (più goffe di un giocatore vero), punti Nutrienti spesi a caso e un oggetto per piano.
##   godot --headless --path . --script res://tools/balance_sim.gd -- 1
## L'argomento è quante spedizioni di fila fa lo stesso salvataggio (1 = prima spedizione).
## Stampa vittorie, sconfitte per piano, guardiani battuti e livello medio.

func hero_move(state: BattleState, hero: Combatant, rng: RandomNumberGenerator) -> Dictionary:
	var foes := state.alive(Combatant.Side.ENEMIES)
	var allies := state.alive(Combatant.Side.HEROES)
	var weakest := allies[0]
	for a in allies:
		if a.hp * weakest.max_hp < weakest.hp * a.max_hp:
			weakest = a
	var ok := func(id: String) -> bool: return id in hero.action_ids and state.can_use(hero, id)
	if weakest.hp * 3 < weakest.max_hp and int(state.inventory.get("rugiada", 0)) > 0:
		return {"kind": "item", "id": "rugiada", "target": weakest}
	var clean: Combatant = null
	var poisoned: Combatant = null
	for f in foes:
		if f.statuses.has("veleno"): poisoned = f
		elif clean == null: clean = f
	var opts := []
	if hero.id == "amanita":
		if ok.call("ardore") and not hero.statuses.has("forza_su"): opts.append({"id": "ardore", "target": hero})
		if ok.call("infestazione") and foes.size() > 1 and clean != null: opts.append({"id": "infestazione", "target": null})
		if ok.call("pioggia_di_spore") and foes.size() > 1: opts.append({"id": "pioggia_di_spore", "target": null})
		if ok.call("fioritura_tossica") and poisoned != null: opts.append({"id": "fioritura_tossica", "target": poisoned})
		if ok.call("spore_velenose") and clean != null and clean.hp > 8: opts.append({"id": "spore_velenose", "target": clean})
		if ok.call("colpo_pesante"): opts.append({"id": "colpo_pesante", "target": foes[0]})
	else:
		if ok.call("rete_micelica") and weakest.hp * 2 < weakest.max_hp: return {"kind": "action", "id": "rete_micelica", "target": null}
		if ok.call("micelio_curativo") and weakest.hp * 2 < weakest.max_hp: return {"kind": "action", "id": "micelio_curativo", "target": weakest}
		if ok.call("odore_di_tartufo") and not hero.statuses.has("esca") and weakest != hero: opts.append({"id": "odore_di_tartufo", "target": hero})
		if ok.call("cappello_largo") and not hero.statuses.has("difesa"): opts.append({"id": "cappello_largo", "target": null})
		if ok.call("terra_smossa") and foes.size() > 1: opts.append({"id": "terra_smossa", "target": null})
		if ok.call("radici"): opts.append({"id": "radici", "target": foes[0]})
	if not opts.is_empty() and rng.randf() < 0.6:
		var o: Dictionary = opts[rng.randi_range(0, opts.size() - 1)]
		return {"kind": "action", "id": o["id"], "target": o["target"]}
	return {"kind": "action", "id": "attacca", "target": foes[0]}


func _initialize() -> void:
	var gs = root.get_node("GameState")
	var dungeon: Dictionary = GameData.dungeons()["lettiera"]
	var runs := 300
	var wins := 0
	var lost_floor := {}
	var lv_sum := 0.0
	var turn_sum := 0
	var battles := 0
	var lv_at_floor := {}
	var boss_fights := {}
	var boss_wins := {}
	var carry_runs := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1
	for r in runs:
		gs.new_game()
		var rng := RandomNumberGenerator.new()
		rng.seed = r
		var finished := false
		for run_i in carry_runs:  # spedizioni consecutive con lo stesso salvataggio
			gs.start_expedition(r * 10 + run_i)
			gs.inventory = {"rugiada": 2, "seme_scoppiettante": 1}
			finished = true
			for fl in range(1, int(dungeon["piani"]) + 1):
				gs.floor_number = fl
				if fl > 1: gs.rest_between_floors()
				gs.add_item(["rugiada", "linfa_dolce", "seme_scoppiettante", "muschio_morbido"][rng.randi_range(0, 3)])
				for hid in ["amanita", "porcino"]:
					var pr: Dictionary = gs.hero_progress(hid)
					while int(pr["nutrienti"]) > 0:
						Progression.spend_point(pr, ["vigore", "forza", "cappello", "spora", "linfa"][rng.randi_range(0, 4)])
				var kinds := Progression.enemy_kinds(dungeon, fl)
				var g := Progression.guardian(dungeon, fl)
				for b in (4 if not g.is_empty() else 3):  # circa tre scontri per piano, più il guardiano
					var roll := rng.randf()
					var n := 1 if roll < 0.5 else (2 if roll < 0.85 or fl < 3 else 3)
					var ids := []
					for k in n: ids.append(kinds[rng.randi_range(0, kinds.size() - 1)])
					var bonus := 0
					if b == 3:
						ids = [g["nemico"]]
						ids.append_array(g["scorta"])
						bonus = int(g["livelli_extra"])
					var party: Array[Combatant] = []
					party.assign(gs.build_party())
					var state := BattleState.with_party(party, ids, rng.randi(), Progression.enemy_level(dungeon, fl), bonus)
					state.inventory = gs.inventory
					battles += 1
					while state.outcome() == "" and state.turn_count < 400:
						var actor := state.next_actor()
						state.start_turn(actor)
						if not actor.is_alive() or state.outcome() != "": continue
						if actor.side == Combatant.Side.HEROES:
							var m := hero_move(state, actor, rng)
							if m["kind"] == "item": state.use_item(actor, m["id"], m["target"])
							else: state.perform(actor, m["id"], m["target"])
						else:
							var m := state.choose_enemy_move(actor)
							state.perform(actor, m["action"], m["target"])
					turn_sum += state.turn_count
					if b == 3:
						boss_fights[fl] = int(boss_fights.get(fl, 0)) + 1
						if state.outcome() == "win": boss_wins[fl] = int(boss_wins.get(fl, 0)) + 1
					if state.outcome() != "win":
						lost_floor[fl] = int(lost_floor.get(fl, 0)) + 1
						finished = false
						break
					gs.reward(state.total_xp(), state.total_ghiande())
					gs.store_party(party)
				lv_at_floor[fl] = float(lv_at_floor.get(fl, 0.0)) + float(gs.hero_progress("amanita")["level"])
				if not finished: break
			gs.party_status.clear()
		if finished: wins += 1
		lv_sum += float(gs.hero_progress("amanita")["level"])
	print("spedizioni consecutive: %d  vittorie dell'ultima: %d/%d  sconfitte per piano: %s" % [carry_runs, wins, runs, lost_floor])
	print("guardiani affrontati %s, battuti %s" % [boss_fights, boss_wins])
	print("livello medio finale: %.2f  turni medi per battaglia: %.1f" % [lv_sum / runs, float(turn_sum) / battles])
	quit()
