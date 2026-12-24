extends SceneTree
## Test senza dipendenze esterne. Da riga di comando:
##   godot --headless --path . --script res://tests/run_tests.gd
## Esce con codice 0 se tutto passa, 1 altrimenti.

var failures := 0


func _initialize() -> void:
	Lang.use("it")
	test_generator_is_deterministic()
	test_text_fits_the_paper()
	test_every_floor_is_connected()
	test_floor_layouts()
	test_dungeon_shapes()
	test_lair()
	test_map_battle()
	test_field_combat()
	test_stairs_guardian_steps_out()
	test_mold_guardian()
	test_rooted_guardian()
	test_diving_guardian()
	test_stairs_are_far_from_start()
	test_entering_a_room_reveals_it()
	test_corridor_reveals_only_nearby()
	test_faster_combatant_acts_more_often()
	test_heavy_action_delays_next_turn()
	test_battle_is_deterministic()
	test_guard_halves_damage()
	test_enemies_spawn_away_from_start()
	test_poison_ticks_and_expires()
	test_spore_are_earned_and_spent()
	test_area_skill_hits_every_enemy()
	test_roots_push_enemy_turn_back()
	test_items_are_consumed_and_heal()
	test_items_spawn_and_are_picked_up()
	test_levels_and_nutrienti()
	test_progress_changes_stats()
	test_enemies_chase_player_in_view()
	test_skills_learned_by_level()
	test_micelio_trees_are_sound()
	test_guardian_scenes()
	test_floor_features()
	test_amber_vault()
	test_floor_events()
	test_own_floors()
	test_floor_places()
	test_tutorial()
	test_village_upgrades()
	test_key_bindings()
	test_save_slots()
	test_conditions_and_build_scenes()
	test_new_villagers_and_missions()
	test_scene_staging()
	test_equip_limit()
	test_spora_strengthens_effects()
	test_enemy_level_scaling()
	test_bait_draws_enemy_attacks()
	test_hurt_enemy_heals_itself()
	test_poison_bonus_damage()
	test_data_is_consistent()
	test_guardian_second_phase()
	test_guardian_on_stairs_stays_put()
	test_guardian_fights_with_escort()
	test_follower_trail()
	test_story_unlocks_heroes_and_dungeons()
	test_party_choice()
	test_multi_hit_drain_and_fire()
	test_burn_speed_and_haste()
	test_missions_board_and_limit()
	test_missions_progress_and_delivery()
	test_mission_unlocks_dungeon_and_story()
	test_villagers_and_their_lines()
	test_old_lines_go_quiet()
	test_dark_floor_shows_only_nearby()
	test_new_data_is_consistent()
	test_relationship_moments_wait_for_level()
	test_field_skills()
	test_scared_enemies_keep_away()
	test_enemy_behaviors()
	test_special_floors()
	test_journal()
	test_language()
	test_equipment()
	test_equipment_traits()
	test_every_dungeon_is_reachable()
	test_endless()
	test_easy_mode()
	test_save_roundtrip()
	test_village_layout()
	test_steps_cost_more_and_more()
	test_slowing_in_a_row_fades()
	test_body_rings()
	test_old_progress_migrates()
	test_micelio_weaves()
	test_traits_in_battle()
	test_bonds()
	test_new_skill_can_replace_old()
	test_enemies_spread_their_attacks()
	test_cold_floors()
	test_winter_traps_and_moods()
	test_chatter()
	test_village_reacts()
	test_reactions_data()
	test_seasons_and_sprout()
	test_second_part_story()
	test_choices()
	test_guardians_say_goodbye()
	test_sound_bank()
	print("OK" if failures == 0 else "FALLITI: %d" % failures)
	quit(1 if failures > 0 else 0)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("  FALLITO: ", message)


func test_generator_is_deterministic() -> void:
	var gen := DungeonGenerator.new()
	var a := gen.generate(1234)
	var b := gen.generate(1234)
	check(a.tiles == b.tiles, "stesso seme deve dare lo stesso piano")
	check(a.start == b.start and a.stairs == b.stairs, "stesso seme deve dare stessi ingresso e scala")


func test_every_floor_is_connected() -> void:
	var gen := DungeonGenerator.new()
	for seed_value in 200:
		var level := gen.generate(seed_value)
		check(level != null, "seme %d: piano non generato" % seed_value)
		if level == null:
			continue
		var reachable := level.walk_distances(level.start).size()
		check(reachable == level.walkable_count(), "seme %d: caselle irraggiungibili" % seed_value)
		check(level.rooms.size() >= 2, "seme %d: meno di due stanze" % seed_value)



## Ogni schema dà piani connessi, senza corridoi a vicolo cieco, con la scala in una stanza.
func test_floor_layouts() -> void:
	for layout in DungeonGenerator.LAYOUTS:
		var used := 0
		for seed_value in 60:
			var gen := DungeonGenerator.new()
			gen.configure({"schemi": {layout: 1}})
			var level := gen.generate(seed_value)
			check(level != null, "%s seme %d: piano non generato" % [layout, seed_value])
			if level == null:
				continue
			if level.layout == layout:
				used += 1
			var again := gen.generate(seed_value)
			check(again.tiles == level.tiles and again.stairs == level.stairs, "%s: stesso seme, stesso piano" % layout)
			check(level.walk_distances(level.start).size() == level.walkable_count(), "%s seme %d: caselle irraggiungibili" % [layout, seed_value])
			check(level.room_at(level.stairs).has_area(), "%s seme %d: la scala sta in una stanza" % [layout, seed_value])
			check(level.room_at(level.start).has_area(), "%s seme %d: si parte in una stanza" % [layout, seed_value])
			var dead_ends := 0
			for y in level.height:
				for x in level.width:
					var c := Vector2i(x, y)
					if not level.is_walkable(c) or level.room_at(c).has_area():
						continue
					var exits := 0
					for d in DungeonFloor.DIRECTIONS:
						if level.is_walkable(c + d):
							exits += 1
					if exits <= 1:
						dead_ends += 1
			check(dead_ends == 0, "%s seme %d: %d corridoi a vicolo cieco" % [layout, seed_value, dead_ends])
		check(used >= 55, "lo schema %s si usa davvero (%d su 60)" % [layout, used])


## Le forme dei dungeon di dungeons.json funzionano tutte, e la stanza segreta trova posto.
func test_dungeon_shapes() -> void:
	var dungeons := GameData.dungeons()
	for id in dungeons:
		if not dungeons[id] is Dictionary or not dungeons[id].has("forma"):
			continue
		var d: Dictionary = dungeons[id]
		if not d.has("forma"):
			continue
		var secrets := 0
		for seed_value in 30:
			var gen := DungeonGenerator.new()
			gen.configure(d["forma"])
			var level := gen.generate(seed_value)
			check(level != null and level.rooms.size() >= 2, "%s seme %d: piano non valido" % [id, seed_value])
			if level == null:
				continue
			check(level.width == int(d["forma"].get("larghezza", 48)), "%s: larghezza dalla forma" % id)
			var f := FloorFeatures.new(level, seed_value, {"stanza_segreta": 1.0}, {level.stairs: true})
			if not f.secret_rooms.is_empty():
				secrets += 1
		check(secrets >= 20, "%s: la stanza segreta trova posto quasi sempre (%d su 30)" % [id, secrets])


## La tana: nemici nascosti che saltano fuori tutti insieme quando la squadra entra nella stanza.
func test_lair() -> void:
	var level := DungeonGenerator.new().generate(8)
	var foes := FloorEnemies.new(level, 1, ["lombrico"] as Array[String], 0)
	check(not foes.add_lair(["lombrico"] as Array[String], 3, 0.0, 5).has_area(), "con probabilità 0 la tana non c'è")
	var lair := foes.add_lair(["lombrico"] as Array[String], 3, 1.0, 5)
	check(lair.has_area(), "con probabilità 1 la tana c'è")
	check(not lair.has_point(level.start) and not lair.has_point(level.stairs), "la tana non è nella stanza dell'ingresso o della scala")
	check(foes.enemies.size() == 3, "tre nemici nella tana (%d)" % foes.enemies.size())
	for e in foes.enemies:
		check(e.hidden and lair.has_point(e.cell), "i nemici della tana sono nascosti dentro la stanza")
	# appena fuori dalla tana non succede niente, dentro saltano fuori tutti
	foes.take_turn(level.start)
	check(foes.enemies.all(func(e: FloorEnemies.MapEnemy) -> bool: return e.hidden), "da lontano la tana resta nascosta")
	var inside := Vector2i(-1, -1)
	for y in range(lair.position.y, lair.end.y):
		for x in range(lair.position.x, lair.end.x):
			var c := Vector2i(x, y)
			if inside.x < 0 and level.get_tile(c) == DungeonFloor.FLOOR and foes.at(c) == null:
				inside = c
	foes.take_turn(inside)
	check(foes.enemies.all(func(e: FloorEnemies.MapEnemy) -> bool: return not e.hidden), "entrando nella tana i nemici saltano fuori")
	check(foes.events.size() == 1 and foes.events[0]["tipo"] == "tana", "un solo avviso per la tana")


## Scontro sulla mappa: movimento, vista, gittata, aree e nemici che si avvicinano.
func test_map_battle() -> void:
	var level := DungeonFloor.new(20, 12)
	level.carve_rect(Rect2i(1, 1, 18, 10))
	level.set_tile(Vector2i(10, 4), DungeonFloor.WALL)
	level.set_tile(Vector2i(10, 5), DungeonFloor.WALL)
	level.rooms.append(Rect2i(1, 1, 18, 10))
	var state := BattleState.from_ids(["amanita"], ["lumachino", "lumachino"], 3)
	var hero := state.combatants[0]
	var foe_a := state.combatants[1]
	var foe_b := state.combatants[2]
	var mb := MapBattle.new(state, level, {hero: Vector2i(3, 5), foe_a: Vector2i(14, 5), foe_b: Vector2i(15, 5)})
	# movimento: passi contati, niente caselle occupate da avversari
	mb.steps_left = 3
	var reach := mb.reachable(hero, 3)
	check(reach.has(Vector2i(6, 5)) and not reach.has(Vector2i(7, 5)), "con 3 passi si arriva a 3 caselle")
	check(mb.move(hero, Vector2i(5, 6)).size() == 3 and mb.steps_left == 0, "muoversi consuma i passi")
	check(mb.move(hero, Vector2i(5, 7)).is_empty(), "senza passi non ci si muove")
	# vista: la colonna in mezzo copre
	check(not mb.sees(Vector2i(8, 4), Vector2i(12, 4)), "la colonna blocca la vista")
	check(mb.sees(Vector2i(8, 7), Vector2i(12, 7)), "dove non c'è niente si vede")
	check(mb.sees(Vector2i(12, 4), Vector2i(8, 4)) == mb.sees(Vector2i(8, 4), Vector2i(12, 4)), "la vista è simmetrica")
	# gittata e aree dai dati, o dedotte dal bersaglio
	check(MapBattle.range_of(state.actions["attacca"]) == 1, "Attacca è in mischia")
	check(MapBattle.range_of(state.actions["spore_velenose"]) >= 3, "le spore arrivano lontano")
	check(MapBattle.area_of(state.actions["pioggia_di_spore"])["forma"] != "singolo", "Pioggia di spore ha un'area")
	var rain: Dictionary = state.actions["pioggia_di_spore"]
	var both := mb.affected(hero, rain, Vector2i(14, 5))
	check(foe_a in both and foe_b in both, "un'area prende i nemici vicini")
	check(not hero in both, "le aree offensive non toccano i compagni")
	check(not mb.can_aim(hero, "attacca", Vector2i(14, 5)), "Attacca da lontano non arriva")
	# i nemici si avvicinano fino ad avere l'eroe a portata
	mb.cells[hero] = Vector2i(11, 5)
	mb.current = foe_a
	mb.steps_left = 3
	var plan := mb.auto_plan(foe_a)
	var before: Vector2i = mb.cells[foe_a]
	mb.run_plan(foe_a, plan)
	check(mb.distance(mb.cells[foe_a], mb.cells[hero]) < mb.distance(before, mb.cells[hero]) or mb.distance(before, mb.cells[hero]) == 1, "il nemico si avvicina")
	# un turno completo finisce: la battaglia va avanti fino in fondo
	var guard := 0
	while state.outcome() == "" and guard < 300:
		guard += 1
		mb.begin_turn()
		if not mb.current.is_alive():
			continue
		mb.run_plan(mb.current, mb.auto_plan(mb.current))
	check(state.outcome() != "", "lo scontro sulla mappa finisce (%d turni)" % guard)
	var a := BattleState.from_ids(["amanita"], ["lumachino"], 9)
	var b := BattleState.from_ids(["amanita"], ["lumachino"], 9)
	var ma := MapBattle.new(a, level, {a.combatants[0]: Vector2i(2, 2), a.combatants[1]: Vector2i(16, 8)})
	var mbb := MapBattle.new(b, level, {b.combatants[0]: Vector2i(2, 2), b.combatants[1]: Vector2i(16, 8)})
	for i in 40:
		if a.outcome() != "":
			break
		ma.begin_turn()
		mbb.begin_turn()
		if ma.current.is_alive():
			ma.run_plan(ma.current, ma.auto_plan(ma.current))
			mbb.run_plan(mbb.current, mbb.auto_plan(mbb.current))
	check(ma.cells.values() == mbb.cells.values() and a.combatants[0].hp == b.combatants[0].hp, "stesso seme, stesso scontro sulla mappa")

func test_field_combat() -> void:
	var level := DungeonFloor.new(24, 12)
	level.carve_rect(Rect2i(1, 1, 22, 10))
	level.rooms.append(Rect2i(1, 1, 22, 10))
	var party: Array[Combatant] = []
	var data := GameData.combatants()
	for id in ["amanita", "porcino"]:
		party.append(Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES))
	var fc := FieldCombat.new(party, level, 5)
	fc.place(party[0], Vector2i(3, 5))
	fc.place(party[1], Vector2i(2, 7))
	var near := FloorEnemies.MapEnemy.new("lumachino", Vector2i(7, 5))
	var far := FloorEnemies.MapEnemy.new("lumachino", Vector2i(20, 9))
	var list: Array[FloorEnemies.MapEnemy] = [near, far]
	fc.sync_enemies(list)
	check(not fc.hot(), "senza nemici vicini non c'è scontro")
	var joined := fc.update_engagement(list)
	check(joined.size() == 1 and fc.is_engaged(fc.enemy_of[near]) and not fc.is_engaged(fc.enemy_of[far]), "entra nello scontro solo chi vede la squadra da vicino")
	# il nemico si avvicina di una casella per giro
	var slug: Combatant = fc.enemy_of[near]
	var turn := fc.auto_turn(slug)
	check((turn["path"] as Array).size() <= 1 and fc.distance(fc.cells[slug], Vector2i(3, 5)) < 4, "il nemico si avvicina di un passo")
	# il compagno va verso il nemico più vicino
	var porcino := party[1]
	var start: Vector2i = fc.cells[porcino]
	fc.auto_turn(porcino)
	check(fc.distance(fc.cells[porcino], fc.cells[slug]) < fc.distance(start, fc.cells[slug]) or fc.distance(start, fc.cells[slug]) <= 1, "il compagno va incontro al nemico")
	# urtare un nemico lo attacca; chi colpisce da sveglio un nemico lontano lo tira nello scontro
	near.cell = Vector2i(4, 5)
	fc.sync_enemies(list)
	fc.place(porcino, Vector2i(2, 5))
	var hp_before := slug.hp
	var events := fc.bump_attack(party[0], Vector2i(4, 5))
	check(slug.hp < hp_before and not events.is_empty(), "urtare un nemico è un attacco")
	check(fc.bump_attack(party[0], Vector2i(5, 5)).is_empty(), "nel vuoto non si attacca")
	# finché il nemico è in piedi gli si torna addosso; quando cade va tolto dal piano
	var guard := 0
	while slug.is_alive() and guard < 50:
		guard += 1
		fc.bump_attack(party[0], fc.cells[slug])
		if slug.is_alive():
			fc.auto_turn(slug)
	var fallen := fc.fallen_enemies()
	check(fallen.size() == 1 and fallen[0] == near, "il nemico sconfitto è pronto da togliere")
	fc.forget(near)
	check(not fc.hot() and not fc.enemy_of.has(near), "tolto il nemico lo scontro finisce")
	party[0].hp = 5
	for i in FieldCombat.REGEN_EVERY:
		fc.calm_turn()
	check(party[0].hp == 6, "camminando fuori dagli scontri si recupera un po' di vita")
	party[0].traits = {"rigenera": 1, "linfa_turno": 1}
	party[0].linfa = 0
	var recovery := fc.start(party[0])
	check(recovery.size() >= 2 and FieldCombat.only_recovery(recovery), "il recupero di ogni turno non ferma la corsa")
	party[0].statuses["veleno"] = {"danno": 1, "turni": 3}
	check(not FieldCombat.only_recovery(fc.start(party[0])), "il veleno invece si mostra con la sua pausa")
	_field_time_and_ai()


## Uno scontro di prova con un guardiano e la sua scorta in una stanza vuota.
func _guardian_fight(kind: String, escort: Array, heroes: Array = ["amanita", "porcino"]) -> FieldCombat:
	var level := DungeonFloor.new(20, 14)
	level.carve_rect(Rect2i(1, 1, 18, 12))
	level.rooms.append(Rect2i(1, 1, 18, 12))
	var data := GameData.combatants()
	var party: Array[Combatant] = []
	for id in heroes:
		party.append(Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES, {"level": 20}))
	var fc := FieldCombat.new(party, level, 9, 5)
	for i in party.size():
		fc.place(party[i], Vector2i(5, 5 + i))
	var boss := FloorEnemies.MapEnemy.new(kind, Vector2i(8, 5))
	boss.guardian = {"nemico": kind}
	var list: Array[FloorEnemies.MapEnemy] = [boss]
	for i in escort.size():
		list.append(FloorEnemies.MapEnemy.new(String(escort[i]), Vector2i(8, 6 + i)))
	fc.sync_enemies(list)
	for e in list.duplicate():
		fc.enter(fc.combatant_for(e))
	return fc


func test_stairs_guardian_steps_out() -> void:
	var fc := _guardian_fight("tarlo_antico", [])
	var boss := fc.engaged()[0]
	fc.level.stairs = fc.cells[boss]
	fc.level.set_tile(fc.level.stairs, DungeonFloor.STAIRS)
	fc.map_enemy(boss).guardian["sulla_scala"] = true
	var hero := fc.heroes[0]
	fc.place(hero, Vector2i(3, 5))
	fc.place(fc.heroes[1], Vector2i(3, 6))
	fc.auto_turn(boss)
	check(fc.cells[boss] != fc.level.stairs, "chi custodisce la scala va incontro a chi lo colpisce da lontano")
	for i in 12:
		fc.auto_turn(boss)
	check(fc.distance(fc.cells[boss], fc.level.stairs) <= FieldCombat.GUARD_LEASH, "ma non si allontana dalla scala")
	fc.place(hero, fc.level.stairs + Vector2i.DOWN)
	check(fc.stairs_closed() and not fc.reachable(hero, 1).has(fc.level.stairs), "finché è in piedi nessuno gli passa alle spalle")
	fc.state._raw_damage(boss, 99999)
	check(not fc.stairs_closed() and fc.reachable(hero, 1).has(fc.level.stairs), "caduto lui, la scala è libera")


func test_mold_guardian() -> void:
	var fc := _guardian_fight("grigiore", [])
	var boss := fc.rules.foe
	var hero := fc.heroes[0]
	check(fc.rules.mold.size() == 5 and boss.might < 0, "all'inizio la muffa è poca e lui è più debole")
	var weak := FieldAI.expected_damage(boss, hero, fc.state.actions["attacca"])
	for i in 30:
		fc.begin_round(hero)
	check(fc.rules.mold.size() == int(boss.rule["massimo"]), "la muffa si allarga fino al massimo (%d)" % fc.rules.mold.size())
	check(FieldAI.expected_damage(boss, hero, fc.state.actions["attacca"]) > weak, "più muffa, colpi più forti")
	hero.action_ids.append("brace")
	hero.linfa = hero.max_linfa
	fc.place(hero, Vector2i(7, 5))
	var before := fc.rules.mold.size()
	var might := boss.might
	var events := fc.act(hero, "brace", Vector2i(8, 5))
	check(fc.rules.mold.size() < before and boss.might < might, "il fuoco brucia la muffa e lo indebolisce")
	var burnt: Array = events.filter(func(e: Dictionary) -> bool: return e["type"] == "mold_burnt")
	check(burnt.size() == 1, "la grafica sa quali caselle bruciano")
	fc.begin_round(hero)
	check(burnt[0]["cells"].all(func(c: Vector2i) -> bool: return not fc.rules.mold.has(c)), "dove è passato il fuoco non ricresce subito")
	check(fc.rules.burnable(fc, hero, fc.state.actions["attacca"], Vector2i(8, 5)).is_empty(), "un colpo normale non brucia niente")


func test_rooted_guardian() -> void:
	var fc := _guardian_fight("radice_madre", ["radice_grigia", "radice_grigia"])
	var boss := fc.rules.foe
	var hero := fc.heroes[0]
	fc.place(hero, Vector2i(7, 5))
	check(boss.is_warded() and boss.wards.size() == 2, "le sue radici la proteggono")
	var events := fc.bump_attack(hero, Vector2i(8, 5))
	check(boss.hp == boss.max_hp and events.any(func(e: Dictionary) -> bool: return e["type"] == "warded"), "protetta non sente i colpi")
	check(fc.nearest_opponent(hero) != boss, "i compagni vanno prima dalle radici")
	# una radice qualunque che arriva dopo non conta
	fc.begin_round(hero)
	fc.spawn("radice_grigia", Vector2i(15, 10))
	check(boss.wards.size() == 2, "chi arriva a scontro iniziato non la protegge")
	fc.state._raw_damage(boss.wards[0], 9999)
	check(boss.is_warded(), "ne basta una")
	events = fc.state._raw_damage(boss.wards[1], 9999)
	check(not boss.is_warded() and events.any(func(e: Dictionary) -> bool: return e["type"] == "exposed"), "senza radici è scoperta")
	var hp := boss.hp
	fc.bump_attack(hero, Vector2i(8, 5))
	check(boss.hp < hp, "scoperta, i colpi arrivano")
	boss.hp = boss.max_hp / 2 + 1
	events = fc.bump_attack(hero, Vector2i(8, 5))
	check(boss.phase2_done and boss.is_warded() and events.any(func(e: Dictionary) -> bool: return e["type"] == "sprout"), "in seconda fase le radici ricrescono")
	# nella schermata classica vale la stessa protezione
	var classic := BattleState.with_party(fc.heroes, ["radice_madre", "radice_grigia"], 3, 5)
	check(classic.alive(Combatant.Side.ENEMIES)[0].is_warded(), "anche nella schermata le radici la proteggono")


func test_diving_guardian() -> void:
	var fc := _guardian_fight("ditisco", [], ["amanita"])
	var boss := fc.rules.foe
	var hero := fc.heroes[0]
	hero.max_hp = 9999
	hero.hp = 9999
	var guard := 0
	while not fc.rules.submerged(boss) and guard < 20:
		guard += 1
		fc.energy[boss] = boss.delay_for(100.0)
		fc.auto_turn(boss)
	check(fc.rules.submerged(boss), "ogni tanti turni si immerge")
	check(fc.rules.bubbles == fc.cells[hero] and fc.at(Vector2i(8, 5)) == null, "le bolle salgono sotto un eroe, lui non c'è più")
	check(fc.nearest_opponent(hero) == null and fc.hot(), "sott'acqua non si raggiunge, ma lo scontro continua")
	check(FieldAI.best_move(fc, hero).has("step"), "chi sta sulle bolle si sposta")
	# un passo solo non basta a farlo uscire, due sì: c'è il tempo di andarsene
	var bubbles := fc.rules.bubbles
	fc.leader_stepped()
	fc.begin_round(hero)
	fc.gain(boss)
	check(fc.auto_turn(boss)["waited"], "dopo un passo è ancora sotto")
	fc.place(hero, bubbles + Vector2i(2, 0))
	fc.leader_stepped()
	fc.begin_round(hero)
	fc.gain(boss)
	var hp := hero.hp
	var turn := fc.auto_turn(boss)
	check(not fc.rules.submerged(boss) and turn["action"] == "emersione" and fc.cells[boss] == bubbles, "dopo due passi esce dalle bolle")
	check(hero.hp == hp, "chi si è spostato non prende niente")
	# chi resta viene travolto, e lui esce accanto
	guard = 0
	while not fc.rules.submerged(boss) and guard < 20:
		guard += 1
		fc.energy[boss] = boss.delay_for(100.0)
		fc.auto_turn(boss)
	hp = hero.hp
	fc.begin_round(hero)
	fc.gain(boss)
	fc.auto_turn(boss)
	check(hero.hp < hp and fc.distance(fc.cells[boss], fc.cells[hero]) == 1, "chi resta sulle bolle viene colpito")


## Tempo dei turni sulla mappa (costo delle mosse, rallentamenti) e scelte dell'IA (FieldAI).
func _field_time_and_ai() -> void:
	var level := DungeonFloor.new(16, 10)
	level.carve_rect(Rect2i(1, 1, 14, 8))
	level.rooms.append(Rect2i(1, 1, 14, 8))
	var data := GameData.combatants()
	var party: Array[Combatant] = []
	for id in ["amanita", "porcino"]:
		party.append(Combatant.from_data(id, data["heroes"][id], Combatant.Side.HEROES, {"level": 8}))
	var fc := FieldCombat.new(party, level, 3)
	fc.place(party[0], Vector2i(3, 4))
	fc.place(party[1], Vector2i(2, 4))
	# stessa Ifa: un passo del capo, un'azione per l'altro; un colpo lento del capo, di più
	var mate := party[1]
	mate.ifa = party[0].ifa
	var count := 0
	for i in 10:
		fc.begin_round(party[0])
		count += fc.actions_this_round(mate)
	check(count == 10, "a pari Ifa un'azione a testa per giro (erano %d)" % count)
	count = 0
	for i in 10:
		fc.round_cost = 200.0
		fc.begin_round(party[0])
		count += fc.actions_this_round(mate)
	check(count >= 18, "se il capo usa una mossa lenta gli altri agiscono di più (%d)" % count)
	fc.lose_time(mate, mate.delay_for(100.0))
	fc.begin_round(party[0])
	check(fc.actions_this_round(mate) == 0, "chi viene rallentato perde un'azione")
	# la squadra cammina insieme: anche un compagno lento fa un passo per ogni passo del capo
	var slow := party[1]
	slow.ifa = 6
	fc.energy.clear()
	var steps := 0
	for i in 10:
		fc.leader_stepped()
		fc.begin_round(party[0])
		fc.gain(slow)
		if fc.turn_kind(slow) != FieldCombat.Turn.NONE:
			fc.spend(slow, "passo")
			steps += 1
	check(steps == 10, "un compagno lento tiene il passo del capo (%d passi su 10)" % steps)
	# ma agisce meno spesso di uno veloce
	fc.energy.clear()
	var hits := 0
	for i in 10:
		fc.begin_round(party[0])
		hits += fc.actions_this_round(slow)
	check(hits <= 7, "chi ha poca Ifa agisce meno spesso (%d azioni in 10 giri)" % hits)
	slow.ifa = party[0].ifa
	# l'IA: un'area si punta dove prende più nemici
	var a := FloorEnemies.MapEnemy.new("lumachino", Vector2i(6, 4))
	var b := FloorEnemies.MapEnemy.new("lumachino", Vector2i(6, 5))
	var list: Array[FloorEnemies.MapEnemy] = [a, b]
	fc.sync_enemies(list)
	for e in list:
		fc.state.combatants.append(fc.combatant_for(e))
	var spot := FieldAI._best_area(fc, party[0], "infestazione")
	var hit := fc.affected(party[0], fc.state.actions["infestazione"], spot)
	check(hit.size() == 2, "l'area si punta dove prende tutti e due i nemici")
	# un compagno con una cura la usa su chi è molto ferito
	if not "micelio_curativo" in mate.action_ids:
		mate.action_ids.append("micelio_curativo")
	fc.state.spore = 5
	party[0].hp = party[0].max_hp / 5
	var move := FieldAI.best_move(fc, mate)
	check(String(move.get("action", "")) == "micelio_curativo" and move["center"] == fc.cells[party[0]], "il compagno cura chi è quasi a terra (sceglie %s)" % move.get("action", ""))
	# con tutti in salute non spreca la cura
	party[0].hp = party[0].max_hp
	check(String(FieldAI.best_move(fc, mate).get("action", "")) != "micelio_curativo", "con tutti in salute la cura resta da parte")
	_measured_help(fc, mate, party[0])
	# tattica "vicini": un nemico lontano dal capo non si va a cercare, e chi si è allontanato torna
	var far := FloorEnemies.MapEnemy.new("lumachino", Vector2i(13, 7))
	var alone: Array[FloorEnemies.MapEnemy] = [far]
	fc.sync_enemies(alone)
	fc.state.combatants.append(fc.combatant_for(far))
	fc.place(party[0], Vector2i(2, 2))
	fc.place(mate, Vector2i(6, 5))
	mate.action_ids.assign(["attacca"])
	fc.begin_round(party[0])
	fc.tactic = "vicini"
	var before: Vector2i = fc.cells[mate]
	var turn := fc.auto_turn(mate)
	check(fc.distance(fc.cells[mate], fc.cells[party[0]]) < fc.distance(before, fc.cells[party[0]]), "con la tattica vicini il compagno torna verso il capo")
	fc.tactic = "liberi"
	fc.place(mate, Vector2i(3, 2))
	before = fc.cells[mate]
	turn = fc.auto_turn(mate)
	check(fc.distance(fc.cells[mate], far.cell) < fc.distance(before, far.cell), "con la tattica liberi il compagno va incontro al nemico")


## Aiuti con misura: da lontano ci si avvicina, da vicino un potenziamento vale, di fila vale meno.
func _measured_help(fc: FieldCombat, mate: Combatant, lead: Combatant) -> void:
	var actions: Array[String] = mate.action_ids.duplicate()
	var cells := fc.cells.duplicate()
	mate.action_ids.assign(["attacca", "brace_eterna"])
	fc.state.spore = 5
	for f in fc.engaged():
		f.max_hp = 200
		f.hp = 200
	fc.place(lead, Vector2i(13, 1))
	fc.place(mate, Vector2i(13, 2))
	check(String(FieldAI.best_move(fc, mate).get("action", "")) != "brace_eterna", "coi nemici lontani il compagno si avvicina invece di potenziare")
	fc.place(lead, Vector2i(5, 4))
	fc.place(mate, Vector2i(5, 5))
	var once := FieldAI.action_value(fc, mate, "brace_eterna", fc.cells[mate])
	check(once > 0.0, "accanto ai nemici potenziare la squadra vale ancora")
	fc.helps[mate] = 1
	check(FieldAI.action_value(fc, mate, "brace_eterna", fc.cells[mate]) < once, "un secondo aiuto di fila vale meno")
	fc.helps.clear()
	for f in fc.engaged():
		f.hp = 1
	check(FieldAI.action_value(fc, mate, "brace_eterna", fc.cells[mate]) < once, "a scontro quasi finito un potenziamento vale meno")
	fc.act(mate, "brace_eterna", fc.cells[mate])
	check(int(fc.helps.get(mate, 0)) == 1, "un aiuto si conta")
	fc.act(mate, "attacca", fc.cells[fc.engaged()[0]])
	check(not fc.helps.has(mate), "dopo un colpo si ricomincia da capo")
	mate.action_ids.assign(actions)
	fc.cells = cells


func test_stairs_are_far_from_start() -> void:
	var gen := DungeonGenerator.new()
	for seed_value in 50:
		var level := gen.generate(seed_value)
		var distances := level.walk_distances(level.start)
		check(level.get_tile(level.stairs) == DungeonFloor.STAIRS, "seme %d: scala mancante" % seed_value)
		check(distances.get(level.stairs, 0) >= 10, "seme %d: scala troppo vicina all'ingresso" % seed_value)


func test_entering_a_room_reveals_it() -> void:
	var level := DungeonGenerator.new().generate(42)
	var room := level.rooms[0]
	check(not level.is_explored(room.get_center()), "all'inizio nulla è esplorato")
	level.reveal_from(room.get_center())
	check(level.is_explored(room.position), "entrando si vede tutta la stanza")
	check(level.is_explored(room.end - Vector2i.ONE), "entrando si vede tutta la stanza (angolo opposto)")
	check(level.is_explored(room.position - Vector2i.ONE), "si vedono anche le pareti della stanza")


func test_corridor_reveals_only_nearby() -> void:
	var level := DungeonGenerator.new().generate(42)
	var corridor := Vector2i(-1, -1)
	for y in level.height:
		for x in level.width:
			var c := Vector2i(x, y)
			if level.get_tile(c) == DungeonFloor.FLOOR and not level.room_at(c).has_area():
				corridor = c
				break
		if corridor.x >= 0:
			break
	check(corridor.x >= 0, "il piano deve avere almeno un corridoio")
	level.reveal_from(corridor)
	var r := DungeonFloor.SIGHT_CORRIDOR + 1
	for d in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r)]:
		check(not level.is_explored(corridor + d), "in corridoio non si vede oltre %d caselle" % DungeonFloor.SIGHT_CORRIDOR)
	# dietro una parete non si vede: una stanza chiusa da muri pieni
	var box := DungeonFloor.new(12, 7)
	box.carve_rect(Rect2i(1, 1, 4, 5))
	box.carve_rect(Rect2i(7, 1, 4, 5))
	check(not box.visible_cells(Vector2i(2, 3)).has(Vector2i(8, 3)), "il muro copre la stanza accanto")
	check(box.visible_cells(Vector2i(2, 3)).has(Vector2i(4, 1)), "nella stessa stanza si vede tutto")


func _dummy(name: String, ifa: int, side: int) -> Combatant:
	return Combatant.from_data(name, {"name": name, "vigore": 50, "forza": 6, "cappello": 2, "ifa": ifa}, side)


func test_faster_combatant_acts_more_often() -> void:
	var fast := _dummy("veloce", 12, Combatant.Side.HEROES)
	var slow := _dummy("lento", 6, Combatant.Side.ENEMIES)
	var state := BattleState.new([fast] as Array[Combatant], [slow] as Array[Combatant], 1)
	var counts := {fast: 0, slow: 0}
	for i in 30:
		var actor := state.next_actor()
		counts[actor] += 1
		state.perform(actor, "riparo", actor)
	check(counts[fast] > counts[slow] * 1.6, "Ifa doppia deve dare quasi il doppio dei turni (%d contro %d)" % [counts[fast], counts[slow]])


func test_heavy_action_delays_next_turn() -> void:
	var a := _dummy("a", 10, Combatant.Side.HEROES)
	var b := _dummy("b", 10, Combatant.Side.ENEMIES)
	var state := BattleState.new([a] as Array[Combatant], [b] as Array[Combatant], 2)
	var actor := state.next_actor()
	var other := b if actor == a else a
	state.perform(actor, "colpo_pesante", other)
	check(state.preview_order(2)[0] == other, "dopo un colpo pesante l'altro agisce per primo")
	check(state.preview_order(3)[1] == other, "e con la stessa Ifa agisce anche una seconda volta prima")


func test_battle_is_deterministic() -> void:
	var log_a := _simulate(77)
	var log_b := _simulate(77)
	check(log_a == log_b, "stesso seme e stesse scelte devono dare la stessa battaglia")
	check(log_a[-1] in ["win", "lose"], "la battaglia simulata deve finire")


func _simulate(seed_value: int) -> Array:
	var state := BattleState.from_ids(["amanita", "porcino"], ["lumachino", "coleottero"], seed_value)
	var log := []
	for i in 200:
		if state.outcome() != "":
			break
		var actor := state.next_actor()
		var move: Dictionary
		if actor.side == Combatant.Side.HEROES:
			move = {"action": "attacca", "target": state.alive(Combatant.Side.ENEMIES)[0]}
		else:
			move = state.choose_enemy_move(actor)
		var events := state.perform(actor, move["action"], move["target"])
		for e in events:
			if e["type"] == "damage":
				log.append("%s>%s:%d" % [actor.id, e["target"].id, e["amount"]])
	log.append(state.outcome())
	return log


func test_guard_halves_damage() -> void:
	var a := _dummy("a", 10, Combatant.Side.HEROES)
	var b := _dummy("b", 10, Combatant.Side.ENEMIES)
	var state := BattleState.new([a] as Array[Combatant], [b] as Array[Combatant], 3)
	state.perform(b, "riparo", b)
	check(b.guarding, "riparo attiva la difesa")
	var dmg := _damage_in(state.perform(a, "attacca", b))
	check(dmg <= 3, "col riparo il danno si dimezza (%d)" % dmg)
	check(not b.guarding, "il riparo vale per un solo colpo")


func test_enemies_spawn_away_from_start() -> void:
	for seed_value in 30:
		var level := DungeonGenerator.new().generate(seed_value)
		var foes := FloorEnemies.new(level, seed_value, ["lumachino"], 4)
		var start_room := level.room_at(level.start)
		for e in foes.enemies:
			check(not start_room.has_point(e.cell), "seme %d: nemico nella stanza di partenza" % seed_value)
			check(level.get_tile(e.cell) == DungeonFloor.FLOOR, "seme %d: nemico fuori dal pavimento" % seed_value)


func test_enemies_chase_player_in_view() -> void:
	var level := DungeonGenerator.new().generate(5)
	var foes := FloorEnemies.new(level, 5, ["lumachino"], 0)
	var room := level.rooms[0]
	var player := room.position
	var enemy := FloorEnemies.MapEnemy.new("lumachino", room.end - Vector2i.ONE)
	foes.enemies.append(enemy)
	var before := absi(enemy.cell.x - player.x) + absi(enemy.cell.y - player.y)
	foes.take_turn(player)
	var after := absi(enemy.cell.x - player.x) + absi(enemy.cell.y - player.y)
	check(after == before - 1, "un nemico che ti vede si avvicina di una casella")
	var touching: FloorEnemies.MapEnemy = null
	for i in 40:
		touching = foes.take_turn(player)
		if touching != null:
			break
	check(touching == enemy, "prima o poi il nemico ti raggiunge e parte la battaglia")


func _damage_in(events: Array) -> int:
	var total := 0
	for e in events:
		if e["type"] == "damage":
			total += int(e["amount"])
	return total


## L'autoload GameState senza nominarne il tipo (gli script --script si compilano prima degli autoload).
func _game_state() -> Node:
	return root.get_node("GameState")


func _pair(seed_value: int) -> BattleState:
	return BattleState.from_ids(["amanita", "porcino"], ["lumachino", "coleottero"], seed_value)


func test_poison_ticks_and_expires() -> void:
	var state := _pair(4)
	var amanita := state.combatants[0]
	var snail := state.combatants[2]
	state.perform(amanita, "spore_velenose", snail)
	check(snail.statuses.has("veleno"), "Spore velenose avvelena")
	var hp_before := snail.hp
	var events := state.start_turn(snail)
	check(snail.hp == hp_before - 3, "il veleno toglie 3 PV all'inizio del turno")
	state.start_turn(snail)
	state.start_turn(snail)
	check(not snail.statuses.has("veleno"), "il veleno finisce dopo 3 turni")
	check(events.size() >= 1 and events[0]["type"] == "damage", "il veleno produce un evento di danno")


func test_spore_are_earned_and_spent() -> void:
	var state := _pair(5)
	var amanita := state.combatants[0]
	var snail := state.combatants[2]
	check(not state.can_use(amanita, "pioggia_di_spore"), "senza spore niente Pioggia di spore")
	snail.hp = 999
	snail.max_hp = 999
	for i in 3:
		state.perform(amanita, "attacca", snail)
	check(state.spore == 3, "ogni attacco dà una spora (%d)" % state.spore)
	check(state.can_use(amanita, "pioggia_di_spore"), "con 3 spore si può usare Pioggia di spore")
	state.perform(amanita, "pioggia_di_spore", null)
	check(state.spore == 0, "Pioggia di spore costa 3 spore")


func test_area_skill_hits_every_enemy() -> void:
	var state := _pair(6)
	state.spore = 3
	var events := state.perform(state.combatants[0], "pioggia_di_spore", null)
	var hit := {}
	for e in events:
		if e["type"] == "damage":
			hit[e["target"]] = true
	check(hit.size() == 2, "Pioggia di spore colpisce entrambi i nemici")


func test_roots_push_enemy_turn_back() -> void:
	var state := _pair(7)
	var porcino := state.combatants[1]
	var beetle := state.combatants[3]
	var before := beetle.wait
	state.perform(porcino, "radici", beetle)
	var expected := minf(75.0 + porcino.spora * 2, beetle.delay_for(100.0) * BattleState.MAX_SHIFT)
	check(beetle.wait >= before + expected, "Radici allungano l'attesa del nemico, al massimo di una parte del suo turno")


func test_items_are_consumed_and_heal() -> void:
	var state := _pair(8)
	state.inventory = {"rugiada": 1}
	var porcino := state.combatants[1]
	porcino.hp = 10
	state.use_item(state.combatants[0], "rugiada", porcino)
	check(porcino.hp == 25, "la rugiada cura 15 PV (%d)" % porcino.hp)
	check(not state.inventory.has("rugiada"), "l'ultimo oggetto usato sparisce dallo zaino")
	state.inventory = {"seme_scoppiettante": 2}
	var snail := state.combatants[2]
	var hp_before := snail.hp
	state.use_item(state.combatants[0], "seme_scoppiettante", snail)
	check(snail.hp == maxi(0, hp_before - 12), "il seme fa 12 danni")
	check(state.inventory["seme_scoppiettante"] == 1, "ne resta uno")


func test_items_spawn_and_are_picked_up() -> void:
	var level := DungeonGenerator.new().generate(11)
	var loot := FloorItems.new(level, 11, ["rugiada", "linfa_dolce"], 3)
	check(loot.items.size() == 3, "3 oggetti per piano")
	var spot: Vector2i = loot.items.keys()[0]
	var kind: String = loot.items[spot]
	check(loot.pick_up(spot) == kind, "raccogliere restituisce l'oggetto")
	check(loot.pick_up(spot) == "", "e poi la casella è vuota")


func test_levels_and_nutrienti() -> void:
	var progress := Progression.new_progress()
	check(Progression.add_xp(progress, 5) == 0, "5 punti esperienza non bastano per salire")
	var gained := Progression.add_xp(progress, Progression.xp_to_next(1) + Progression.xp_to_next(2) - 5)
	check(gained == 2, "l'esperienza dei primi due livelli dà 2 livelli (%d)" % gained)
	check(progress["level"] == 3 and progress["nutrienti"] == 6, "livello 3 con 6 punti Nutrienti")
	check(Progression.spend_point(progress, "forza"), "si può spendere un punto")
	check(progress["nutrienti"] == 5 and progress["bonus"]["forza"] == 1, "il punto va in Forza")
	Progression.refund(progress)
	check(progress["nutrienti"] == 6 and progress["bonus"].is_empty(), "all'Anello si riprendono tutti i punti")


func test_progress_changes_stats() -> void:
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var base := Combatant.from_data("amanita", data, Combatant.Side.HEROES)
	var progress := {"level": 3, "xp": 0, "nutrienti": 0, "bonus": {"vigore": 2}}
	var grown := Combatant.from_data("amanita", data, Combatant.Side.HEROES, progress)
	check(grown.max_hp == base.max_hp + 3 * 2 + 3 * 2, "PV: +3 per livello e +3 per punto (%d)" % grown.max_hp)
	check(grown.forza == base.forza + 2, "Forza: +1 per livello")


func test_skills_learned_by_level() -> void:
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var pr := Progression.new_progress()
	var lv1 := Progression.learned(data, pr)
	check(Array(lv1) == ["colpo_pesante", "spore_velenose"], "all'inizio Amanita sa le due abilità di partenza (%s)" % [lv1])
	check(Progression.micelio_free(data, pr) == 0, "al livello 1 nessun punto Micelio")
	pr["level"] = 3
	check(Progression.micelio_free(data, pr) == 2, "un punto Micelio per livello dopo il primo")
	check(Progression.unlock_problem(data, pr, "infestazione") == "Serve il livello 4.", "serve il livello del nodo")
	check(Progression.unlock_problem(data, pr, "volva_vorace").begins_with("Serve il livello"), "il livello si controlla per primo")
	pr["level"] = 10
	check(Progression.unlock_problem(data, pr, "polvere_rossa").begins_with("Prima va sbloccato"), "serve il nodo prima nello stesso ramo")
	Progression.unlock(data, pr, "pioggia_di_spore")
	check("pioggia_di_spore" in Progression.learned(data, pr), "sbloccata entra tra le abilità imparate")
	var hero := Combatant.from_data("amanita", data, Combatant.Side.HEROES, {"level": 10})
	check(not "pioggia_di_spore" in hero.action_ids, "un'abilità non sbloccata non compare in battaglia")
	var forza_before := Progression.stat_value(data, pr, "forza")
	Progression.unlock(data, pr, "ardore")
	check(Progression.unlock(data, pr, "gambo_robusto") == "Gambo robusto sbloccato!", "un passivo si sblocca come le abilità")
	check(Progression.stat_value(data, pr, "forza") == forza_before + 3, "il passivo aggiunge la sua Forza")
	check(Progression.micelio_free(data, pr) == 9 - 1 - 1 - 3, "i punti spesi si scalano (%d)" % Progression.micelio_free(data, pr))
	pr["level"] = 4
	check(Progression.unlock_problem(data, pr, "fioritura_tossica") != "", "non si va in negativo")
	Progression.refund_micelio(data, pr)
	check(Progression.micelio_free(data, pr) == 3 and Progression.learned(data, pr).size() == 2, "ridistribuire ridà tutti i punti")
	check(Progression.stat_value(data, pr, "forza") == forza_before - 6, "e toglie i passivi (forza %d)" % Progression.stat_value(data, pr, "forza"))
	# un vecchio salvataggio senza "micelio": solo i nodi iniziali, punti tutti liberi
	var old := {"level": 5, "xp": 0, "nutrienti": 0, "bonus": {}}
	check(Progression.learned(data, old).size() == 2 and Progression.micelio_free(data, old) == 4, "un vecchio salvataggio funziona")
	var gs = _game_state()
	gs.new_game()
	var messages: Array = gs.reward(Progression.xp_to_next(1), 0)
	check(not messages.is_empty() and String(messages[0]).contains("Livello 2: Amanita, Porcino") and messages.size() == 1, "chi sale insieme sta nella stessa riga (%s)" % [messages])


func test_micelio_trees_are_sound() -> void:
	var actions := GameData.actions()
	var trees := GameData.trees()
	var seen := {}
	for id in GameData.combatants()["heroes"]:
		var data: Dictionary = GameData.combatants()["heroes"][id]
		var rami := Progression.branches(data)
		check(rami.size() == 3, "%s ha tre rami" % id)
		var total := 0
		for r in rami:
			check(Palette_has(String(r["colore"])), "il colore %s del ramo %s esiste" % [r["colore"], r["id"]])
			var last := 0
			for k in r["nodi"].size():
				var node: Dictionary = r["nodi"][k]
				var nid := String(node["id"])
				check(not seen.has(nid), "il nodo %s compare una volta sola" % nid)
				seen[nid] = true
				check(Progression.is_passive(node) or actions.has(nid), "il nodo %s è un'abilità o un passivo" % nid)
				check(int(node["livello"]) >= last, "nel ramo %s i livelli crescono" % r["id"])
				last = int(node["livello"])
				check(bool(node.get("iniziale", false)) == (int(node["costo"]) == 0), "%s: costa zero solo se iniziale" % nid)
				check(not bool(node.get("iniziale", false)) or k == 0, "%s: un nodo iniziale sta alla base" % nid)
				total += int(node["costo"])
		check(Progression.crossings(data).size() == 3 and not Progression.heart(data).is_empty(), "%s: tre intrecci e un cuore" % id)
		for node in Progression.crossings(data) + [Progression.heart(data)]:
			check(not seen.has(node["id"]) and not actions.has(node["id"]), "il nodo %s compare una volta sola" % node["id"])
			seen[node["id"]] = true
			check(node.has("cuore") or node.has("intrecci_servono") or node["tra"].size() == 2, "%s sta tra due fili" % node["id"])
			for t in node["tratti"]:
				check(Traits.TEXTS.has(t), "%s: tratto %s conosciuto" % [node["id"], t])
			total += int(node["costo"])
		check(total > Progression.micelio_points({"level": 30}), "%s non può avere tutto al livello 30 (%d)" % [id, total])
		for nid in trees[id]["consigliato"]:
			check(not Progression.find_node(data, String(nid)).is_empty(), "consigliato di %s: %s esiste" % [id, nid])
		# l'ordine consigliato sblocca davvero, livello dopo livello, senza restare bloccato
		var pr := Progression.new_progress()
		for level in range(2, 31):
			pr["level"] = level
			Progression.auto_unlock(data, pr)
		check(Progression.micelio_free(data, pr) < 5, "%s: al 30 l'ordine consigliato spende i punti (%d liberi)" % [id, Progression.micelio_free(data, pr)])
		check(Progression.learned(data, pr).size() >= 6, "%s: al 30 sa almeno 6 abilità" % id)


func test_guardian_scenes() -> void:
	var enemies: Dictionary = GameData.combatants()["enemies"]
	var heroes: Array = GameData.combatants()["heroes"].values().map(func(h: Dictionary) -> String: return String(h["name"]))
	var names: Array = enemies.values().map(func(e: Dictionary) -> String: return String(e["name"]))
	for d in GameData.dungeons().values():
		if not d is Dictionary:
			continue
		for g in d.get("guardiani", []):
			var lines: Array = g.get("dialogo", [])
			check(lines.size() >= 2, "il guardiano %s ha una scena prima della battaglia" % g["nemico"])
			for line in lines:
				check(String(line[0]) in heroes or String(line[0]) in names, "chi parla (%s) ha un ritratto" % line[0])
	var gs = _game_state()
	gs.new_game()
	var guardian: Dictionary = GameData.dungeons()["ceppo"]["guardiani"][1]
	var first: Array = gs.boss_scene_lines(guardian)
	check(first.size() == guardian["dialogo"].size(), "la prima volta la scena è intera")
	var again: Array = gs.boss_scene_lines(guardian)
	check(again.size() == 1 and String(again[0][0]) == "Tarlo Antico", "ai tentativi dopo resta solo l'ultima battuta del guardiano")
	var snap := SaveGame.snapshot(gs)
	gs.new_game()
	check(SaveGame.restore(gs, snap) and gs.boss_scenes.has("tarlo_antico"), "le scene viste si salvano")
	snap.erase("boss_scenes")
	check(SaveGame.restore(gs, snap), "un salvataggio vecchio senza scene viste si carica")
	gs.new_game()


func test_floor_features() -> void:
	var config := {"scrigni": 2, "stanza_segreta": 1.0, "fonte": 1.0}
	var secrets := 0
	for seed_value in 40:
		var gen := DungeonGenerator.new()
		gen.max_rooms = 8
		var level := gen.generate(seed_value)
		var stairs_before := level.walk_distances(level.start).has(level.stairs)
		var f := FloorFeatures.new(level, seed_value, config, {level.stairs: true})
		check(level.walk_distances(level.start).has(level.stairs) == stairs_before, "le cose speciali non chiudono la scala (seme %d)" % seed_value)
		check(f.spring.x >= 0 and level.is_walkable(f.spring), "la fonte sta sul pavimento")
		var hidden := 0
		for c in f.chests:
			if f.chests[c]["nascosto"]:
				hidden += 1
				check(level.walk_distances(level.start).has(c), "gli scrigni nascosti si raggiungono")
		check(hidden == 2, "due scrigni nascosti (%d)" % hidden)
		if f.secret_rooms.is_empty():
			continue
		secrets += 1
		var inside := f.secret_rooms[0].get_center()
		check(not level.walk_distances(level.start).has(inside), "la stanza segreta è chiusa dalle radici")
		check(f.burn_near(f.roots[0] + Vector2i(9, 9)) == 0, "da lontano la brace non scioglie le radici")
		var door := f.roots[0]
		check(f.burn_near(door) == 1 and level.is_walkable(door), "la brace vicina scioglie le radici")
		check(level.walk_distances(level.start).has(inside), "poi la stanza segreta si raggiunge")
		check(f.step_on(inside).get("segreto", false), "dentro c'è lo scrigno segreto")
		check(f.step_on(inside).is_empty(), "uno scrigno si apre una volta sola")
	check(secrets >= 25, "la stanza segreta si riesce a scavare quasi sempre (%d su 40)" % secrets)
	var gen := DungeonGenerator.new()
	var level := gen.generate(3)
	var f := FloorFeatures.new(level, 3, {"scrigni": 1}, {})
	var chest: Vector2i = f.chests.keys()[0]
	check(not f.chest_visible(chest, chest + Vector2i(5, 0)), "uno scrigno nascosto non si vede da lontano")
	check(f.chest_visible(chest, chest + Vector2i(1, 1)), "da vicino luccica")
	f.reveal_hidden()
	check(f.chest_visible(chest, chest + Vector2i(9, 0)), "Odore di tartufo lo rivela")
	var dungeon: Dictionary = GameData.dungeons()["radici"]
	var loot := FloorFeatures.chest_loot(dungeon, true, 5)
	check(loot == FloorFeatures.chest_loot(dungeon, true, 5), "il contenuto di uno scrigno è riproducibile")
	check(int(loot["ghiande"]) >= 2 * int(dungeon["scrigno"]["ghiande_min"]), "lo scrigno segreto vale di più")
	for id in loot["oggetti"]:
		check(GameData.items().has(id), "l'oggetto %s dello scrigno esiste" % id)
	check(FloorFeatures.new(level, 1, {}, {}).chests.is_empty(), "senza speciali niente scrigni")



func test_amber_vault() -> void:
	var vaults := 0
	for seed_value in 40:
		var gen := DungeonGenerator.new()
		gen.max_rooms = 8
		var level := gen.generate(seed_value)
		var f := FloorFeatures.new(level, seed_value, {"stanza_dorata": 1.0}, {level.stairs: true})
		check(level.walk_distances(level.start).has(level.stairs), "la stanza d'ambra non chiude la scala (seme %d)" % seed_value)
		if f.resin_door == Vector2i(-1, -1):
			continue
		vaults += 1
		var inside := f.vault.get_center()
		check(not level.is_walkable(f.resin_door), "la porta di resina chiude la stanza")
		check(not level.walk_distances(level.start).has(inside), "senza chiave la stanza d'ambra non si raggiunge")
		check(level.walk_distances(level.start).has(f.key_cell), "la chiave si raggiunge (seme %d)" % seed_value)
		check(not f.open_vault(f.resin_door), "senza chiave la porta non si apre")
		check(f.step_on(f.key_cell)["tipo"] == "chiave", "la chiave si prende")
		check(f.open_vault(f.resin_door) and level.walk_distances(level.start).has(inside), "con la chiave la porta si apre")
		var chest := f.step_on(inside)
		check(chest.get("ambra", false), "dentro c'è lo scrigno d'ambra")
	check(vaults >= 25, "la stanza d'ambra si riesce a scavare quasi sempre (%d su 40)" % vaults)
	var gen := DungeonGenerator.new()
	var a := FloorFeatures.new(gen.generate(7), 7, {"scrigni": 2, "fonte": 1.0}, {})
	var b := FloorFeatures.new(gen.generate(7), 7, {"scrigni": 2, "fonte": 1.0, "stanza_dorata": 0.0}, {})
	check(a.chests == b.chests and a.spring == b.spring, "la stanza d'ambra non cambia il resto del piano")
	var loot := FloorFeatures.chest_loot(GameData.dungeons()["lettiera"], true, 3, true)
	check(int(loot.get("ambra", 0)) >= 2, "lo scrigno d'ambra dà ambra")


func test_floor_events() -> void:
	var dungeon: Dictionary = GameData.dungeons()["torbiera"]
	var config := {"atmosfera": 1.0, "trappole": [3, 3], "mercante": 1.0}
	var merchants := 0
	var moods := {}
	for seed_value in 30:
		var gen := DungeonGenerator.new()
		var level := gen.generate(seed_value)
		var e := FloorEvents.new(level, seed_value, config, dungeon, false, false, {level.stairs: true})
		var again := FloorEvents.new(level, seed_value, config, dungeon, false, false, {level.stairs: true})
		check(e.traps.keys() == again.traps.keys() and e.merchant == again.merchant and e.mood == again.mood, "gli eventi sono riproducibili")
		check(e.mood != "", "con atmosfera 1 c'è sempre un'atmosfera")
		moods[e.mood] = true
		var start_room := level.room_at(level.start)
		for c in e.traps:
			check(level.get_tile(c) == DungeonFloor.FLOOR and not start_room.has_point(c), "le trappole stanno sul pavimento, lontano dall'ingresso")
			check(c != level.stairs, "mai una trappola sulla scala")
			if e.has_merchant():
				check(absi(c.x - e.merchant.x) + absi(c.y - e.merchant.y) > 1, "niente trappole accanto alla mercante")
		if e.has_merchant():
			merchants += 1
			check(not level.room_at(e.merchant).has_point(level.stairs), "la mercante non sta nella stanza della scala")
			check(not e.stock.is_empty(), "la mercante ha qualcosa da vendere")
			for id in e.stock:
				check(GameData.items().has(id) and int(e.stock[id]["prezzo"]) % 5 == 0, "merce vera, prezzi tondi")
		var guarded := FloorEvents.new(level, seed_value, config, dungeon, true, false, {})
		check(not guarded.has_merchant(), "niente mercante dove c'è un guardiano")
		for c in guarded.traps:
			check(guarded.traps[c]["tipo"] != "buca", "niente buche dove c'è un guardiano")
	check(merchants >= 25, "la mercante trova quasi sempre posto (%d su 30)" % merchants)
	check(moods.size() >= 3, "le atmosfere cambiano (%d)" % moods.size())
	var level := DungeonGenerator.new().generate(4)
	check(FloorEvents.new(level, 4, {}, dungeon, false, false).traps.is_empty(), "senza eventi niente trappole")
	var e := FloorEvents.new(level, 4, {"trappole": [2, 2]}, dungeon, false, false)
	var cell: Vector2i = e.traps.keys()[0]
	e.traps[cell]["nota"] = true
	check(not e.trap_visible(cell), "le trappole all'inizio non si vedono")
	check(e.notice_near(cell + Vector2i(5, 5)).is_empty(), "da lontano non si notano")
	var near := cell + Vector2i.RIGHT if level.is_walkable(cell + Vector2i.RIGHT) else cell + Vector2i.LEFT
	check(cell in e.notice_near(near), "passandoci accanto si notano")
	var info := e.step_on(cell)
	check(info.get("tipo", "") == e.traps[cell]["tipo"], "calpestata scatta")
	check(e.step_on(cell).is_empty(), "una trappola scatta una volta sola")
	check(e.reveal_traps() <= 1, "Odore di tartufo mostra le altre")
	check(FloorEvents.trap_damage(10, 40, 0.1) == 4, "il danno è una parte della vita")
	check(FloorEvents.trap_damage(2, 40, 0.5) == 1, "una trappola non mette mai a terra")
	check(FloorEvents.trap_damage(1, 40, 0.5) == 0, "a un PV non fa niente")
	var shop := FloorEvents.new(level, 9, {"mercante": 1.0}, dungeon, false, false)
	if shop.has_merchant():
		var id: String = shop.stock.keys()[0]
		var n := int(shop.stock[id]["quanti"])
		for i in n:
			check(shop.buy(id), "si compra finché ce n'è")
		check(not shop.buy(id) and not shop.stock.has(id), "poi è finito")
	check(FloorEvents.voice([["porcino", "a"], ["amanita", "b"]], ["amanita"]) == ["amanita", "b"], "parla il primo che c'è")



## I piani con qualcosa di loro: dati coerenti, e ogni luogo trova posto senza chiudere strade.
func test_own_floors() -> void:
	var events: Dictionary = GameData.events()
	var names := {}
	for id in GameData.dungeon_ids():
		var dungeon: Dictionary = GameData.dungeons()[id]
		if Endless.is_endless(dungeon):
			continue
		for number in range(2, int(dungeon["piani"]) + 1):
			var own := Progression.own_floor(dungeon, number)
			var made := not Progression.guardian(dungeon, number).is_empty() or int(dungeon["piano_speciale"]["piano"]) == number
			check(own.is_empty() == made, "%s P%d: ogni piano dopo il primo ha una cosa sua, una sola" % [id, number])
			if own.is_empty():
				continue
			check(not names.has(own["nome"]) and String(own.get("annuncio", "")) != "", "%s P%d: nome suo e annuncio" % [id, number])
			names[own["nome"]] = true
			for kind in own.get("nemici", []):
				check(dungeon["nemici"].has(kind), "%s P%d: %s è del dungeon" % [id, number, kind])
			check(not own.has("atmosfera") or events["atmosfere"].has(own["atmosfera"]), "%s P%d: atmosfera vera" % [id, number])
			var kind := String(own.get("luogo", ""))
			check(kind == "" or kind in FloorPlace.KINDS and not events["luoghi"][kind].is_empty(), "%s P%d: luogo vero, con le battute" % [id, number])
			var found := 0
			for s in 12:
				var f := FloorSetup.new(DungeonGenerator.new(), dungeon, number, s, 1)
				var again := FloorSetup.new(DungeonGenerator.new(), dungeon, number, s, 1)
				check(f.place.things.keys() == again.place.things.keys() and f.level.tiles == again.level.tiles, "%s P%d: stesso seme, stesso piano" % [id, number])
				if f.place.kind != "":
					found += 1
				check(not own.has("atmosfera") or f.events.mood == own["atmosfera"], "%s P%d: ha la sua atmosfera" % [id, number])
				var walk := f.level.walk_distances(f.level.start)
				check(walk.has(f.level.stairs), "%s P%d seme %d: la scala si raggiunge" % [id, number, s])
				for item in f.loot.items:
					check(walk.has(item), "%s P%d seme %d: gli oggetti si raggiungono" % [id, number, s])
				for c in f.place.things:
					check(not f.loot.items.has(c) and not f.events.traps.has(c) and c != f.events.merchant, "%s P%d seme %d: niente sopra il luogo" % [id, number, s])
			check(kind == "" or found >= 11, "%s P%d: il luogo c'è (%d su 12)" % [id, number, found])


func test_floor_places() -> void:
	var dungeon: Dictionary = GameData.dungeons()["faggio"]
	var places := {}
	for kind in FloorPlace.KINDS:
		for s in 6:
			var level := DungeonGenerator.new().generate(s)
			var features := FloorFeatures.new(level, 0, {})
			var rooms: Array[Rect2i] = level.rooms.duplicate()
			var p := FloorPlace.new(level, s, kind, dungeon, features, {level.stairs: true})
			var walk := level.walk_distances(level.start)
			for r in rooms:
				check(walk.has(r.get_center()) or not level.is_walkable(r.get_center()), "%s: tutte le stanze si raggiungono" % kind)
			for c in p.things:
				check(p.is_blocking(c) == (kind in FloorPlace.BLOCKING), "%s: sbarra o si calpesta" % kind)
			places[kind] = [p, level, features]
	var heap: FloorPlace = places["mucchi"][0]
	var first: Vector2i = heap.things.keys()[0]
	check(heap.step_on(first).has("trovato") and heap.step_on(first).is_empty(), "un mucchio si fruga una volta")
	var pantry: FloorPlace = places["dispensa"][0]
	check(not pantry.step_on(pantry.things.keys()[0])["furto"], "dalla dispensa una cosa si può prendere")
	check(pantry.step_on(pantry.things.keys()[1])["furto"], "la seconda è un furto")
	check(pantry.step_on(pantry.things.keys()[2]).is_empty(), "poi le formiche portano via il resto")
	var lights: FloorPlace = places["lucine"][0]
	var all := false
	for c in lights.things.keys():
		all = lights.step_on(c)["tutte"]
	check(all, "trovate tutte le lucine")
	var boat: FloorPlace = places["barchetta"][0]
	var at: Vector2i = boat.things.keys()[0]
	check(boat.bump(at)["fase"] == "spiega" and boat.bump(at, false)["fase"] == "manca", "prima si spiega, e se non si può si dice")
	check(boat.bump(at)["fase"] == "fatto" and boat.bump(at).is_empty(), "poi succede, una volta")
	var bound: FloorPlace = places["dormiente"][0]
	at = bound.things.keys()[0]
	bound.bump(at)
	bound.bump(at)
	check((places["dormiente"][1] as DungeonFloor).is_walkable(at), "chi è libero se ne va")
	var light: FloorPlace = places["fuoco_fatuo"][0]
	var end: Dictionary = {}
	for c in light.path:
		if end.is_empty():
			end = light.step_on(c)
	check(not end.is_empty() and (places["fuoco_fatuo"][2] as FloorFeatures).chests.has(end["scrigno"]) and light.wisp() == FloorPlace.NOWHERE, "il fuoco fatuo porta allo scrigno")
	var holes: FloorPlace = places["gallerie"][0]
	var pair := holes.things.keys()
	var sealed: DungeonFloor = places["gallerie"][1]
	check(sealed.walk_distances(pair[1]).size() == 9, "la stanzetta delle talpe non ha porte")
	check(pair.size() == 2 and holes.step_on(pair[0])["verso"] == pair[1] and holes.step_on(pair[1])["verso"] == pair[0], "le buche vanno e vengono")
	var pond: FloorPlace = places["ghiaccio"][0]
	for c in pond.ice:
		for d in DungeonFloor.DIRECTIONS:
			var here: Vector2i = c
			for i in 60:
				if not pond.slides(here, d):
					break
				here += d
			check(not pond.ice.has(here) or not (places["ghiaccio"][1] as DungeonFloor).is_walkable(here + d), "sul ghiaccio ci si ferma")
	check(FloorPlace.new(DungeonGenerator.new().generate(1), 1, "").kind == "", "senza luogo non c'è niente")
	var cut := DungeonFloor.new(5, 5)
	cut.carve_rect(Rect2i(1, 1, 3, 3))
	check(not cut.cuts_way(Vector2i(2, 2)) and not cut.cuts_way(Vector2i(1, 1)), "in mezzo alla stanza si gira intorno")
	cut.set_tile(Vector2i(0, 2), DungeonFloor.FLOOR)
	check(cut.cuts_way(Vector2i(1, 2)), "davanti a un corridoio si chiude la strada")


func test_tutorial() -> void:
	var data := GameData.tutorial()
	for step in data["passi"]:
		check(String(step["quando"]) in ["arrivo", "nemico", "turno", "menu", "mira", "vittoria", "cammino", "squadra", "nutri", "micelio", "nodo"], "il passo %s parte da qualcosa che succede" % step["id"])
		check(not (step["voci"] as Array).is_empty() and step.has("tasti"), "il passo %s ha battute e tasti" % step["id"])
		for pair in step["tasti"]:
			var key := String(pair[0])
			if key.begins_with("@"):
				check(KeyBindings.action_ids().has(key.substr(1)), "il tasto %s esiste" % key)
	var seen := {}
	var t := Tutorial.new(data, seen)
	check(t.fire("arrivo")["id"] == "arrivo", "si comincia camminando")
	check(t.fire("arrivo").is_empty(), "ogni passo una volta sola")
	check(t.fire("menu").is_empty(), "le mosse si spiegano solo dopo il primo nemico")
	check(t.fire("nemico")["id"] == "nemico", "al primo nemico: attaccare")
	check(t.fire("turno", {"compagni": true}).is_empty(), "subito dopo, il tempo di provare")
	check(t.fire("turno", {"compagni": true})["id"] == "mosse", "poi le mosse")
	check(t.fire("menu", {"pericolo": true})["id"] == "gittata", "aprendo le mosse: la gittata")
	check(t.fire("mira")["id"] == "area", "mirando: le caselle colpite")
	check(t.fire("menu", {"pericolo": false}).is_empty(), "il rosa si spiega quando ci si è dentro")
	var later := ""
	for i in 8:
		var step := t.fire("turno", {"compagni": true})
		if not step.is_empty():
			later += String(step["id"])
	check(later == "compagni", "poi i compagni, una volta (%s)" % later)
	check(t.fire("menu", {"pericolo": true})["id"] == "pericolo", "dentro il rosa")
	for i in 3:
		t.fire("turno", {"vita_bassa": true})
	check(seen.has("vita"), "con poca vita: la rugiada")
	check(t.fire("vittoria")["id"] == "vittoria" and not t.waiting("turno"), "alla fine dello scontro gli scontri sono spiegati")
	# la crescita: una lezione per piano, quando c'è qualcosa da spendere
	check(t.fire("cammino").is_empty(), "nessuno è cresciuto: niente da dire")
	var grown := {"nutrienti": true, "punto_micelio": true, "legame": true}
	check(t.fire("cammino", grown)["id"] == "crescita", "la prima crescita: il corpo")
	check(t.fire("cammino", grown).is_empty(), "una lezione per piano")
	check(t.fire("squadra", grown)["id"] == "corpo", "nella squadra si spiega il corpo")
	check(t.fire("nutri").is_empty(), "finché restano Nutrienti non si aggiunge altro")
	check(t.fire("nutri", {"altri_affamati": true})["id"] == "nutrito", "poi tocca a un altro")
	check(t.fire("nutri", {"anello_nuovo": true})["id"] == "anello", "il primo anello si nota")
	t.new_floor()
	check(t.fire("cammino", grown)["id"] == "micelio", "al piano dopo, il Micelio")
	check(t.fire("micelio", grown)["id"] == "fili" and t.fire("nodo")["id"] == "primo_nodo", "nel pannello: i fili e il primo nodo")
	check(t.fire("micelio", grown).is_empty(), "i legami aspettano la loro lezione")
	t.new_floor()
	check(t.fire("cammino", grown)["id"] == "legame" and t.fire("micelio", grown)["id"] == "compagno", "poi i legami")
	check(t.finished(), "e il tutorial è finito")
	# chi ci arriva da solo non si sente spiegare quello che ha già fatto
	var alone := {}
	var quick := Tutorial.new(data, alone)
	check(quick.fire("cammino", {"nutrienti": true, "ha_nutrito": true}).is_empty() and alone.has("crescita"), "chi si è già nutrito non riceve la lezione, che resta negli appunti")
	check(quick.fire("cammino", {"punto_micelio": true})["id"] == "micelio", "e passa a quella dopo")
	check(Tutorial.active({}, {}, false) and not Tutorial.active({}, {"lettiera": true}, false) and not Tutorial.active({}, {}, true), "solo partite cominciate col tutorial, mai nel Pozzo")
	var gs = _game_state()
	gs.new_game()
	check(gs.growth_flags().is_empty(), "all'inizio non c'è niente da spendere")
	gs.reward(Progression.xp_to_next(1), 0, Bonds.STEPS[0])
	var flags: Dictionary = gs.growth_flags()
	check(flags.has("nutrienti") and flags.has("punto_micelio") and flags.has("legame") and not flags.has("ha_nutrito"), "dopo il primo livello sì (%s)" % [flags])
	Progression.spend_point(gs.hero_progress("amanita"), "forza")
	check(gs.growth_flags().has("ha_nutrito"), "e si vede chi si è già nutrito")
	gs.new_game()
	check(Tutorial.notes(data, seen).size() == (data["passi"] as Array).size(), "tutti gli appunti nel diario")
	check(Tutorial.notes(data, {}).is_empty(), "nessun appunto all'inizio")



func test_village_upgrades() -> void:
	var letters := {}
	for u in Upgrades.all():
		check(not letters.has(u["lettera"]), "ogni miglioria ha la sua lettera")
		letters[u["lettera"]] = true
		var before := String(u.get("richiede", ""))
		check(before == "" or not Upgrades.info(before).is_empty(), "%s richiede una miglioria che esiste" % u["id"])
		for id in u.get("oggetti", {}):
			check(GameData.items().has(id), "il dono %s esiste" % id)
	var found := {}
	for row in GameData.village()["layout"]:
		for ch in String(row):
			if letters.has(ch):
				found[ch] = true
	check(found.size() == letters.size(), "ogni miglioria ha il suo posto nel villaggio")
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	check(Upgrades.blocker(gs.upgrades, "dispensa", 0, 0) == "ghiande", "senza ghiande non si costruisce")
	check(Upgrades.blocker(gs.upgrades, "ceppo", 999, 99) == "richiede", "il ceppo viene dopo la dispensa")
	gs.ghiande = 1000
	check(not gs.build_upgrade("dispensa"), "senza ambra nemmeno")
	gs.ambra = 4
	check(gs.build_upgrade("dispensa") and gs.ambra == 0 and gs.ghiande == 920, "con ghiande e ambra si costruisce e si paga")
	check(not gs.build_upgrade("dispensa"), "una volta sola")
	gs.start_expedition(1, "lettiera")
	check(int(gs.inventory.get("rugiada", 0)) >= 1 and int(gs.inventory.get("linfa_dolce", 0)) >= 1, "la dispensa riempie lo zaino alla partenza")
	check(Upgrades.price(gs.upgrades, 20) == 20, "senza bancone i prezzi sono quelli")
	gs.upgrades["bancone"] = true
	check(Upgrades.price(gs.upgrades, 20) == 17, "con il bancone si risparmia")
	check(Upgrades.dark_radius(gs.upgrades) == 2, "al buio due passi")
	gs.upgrades["lanterne"] = true
	check(Upgrades.dark_radius(gs.upgrades) == 3, "con le lanterne tre")
	# esperienza di chi resta al villaggio
	gs.recruited.append("chiodino")
	var xp_before := int(gs.hero_progress("chiodino")["xp"])
	gs.reward(10, 0)
	var half := int(gs.hero_progress("chiodino")["xp"]) - xp_before
	gs.upgrades["ceppo"] = true
	gs.reward(10, 0)
	var full := int(gs.hero_progress("chiodino")["xp"]) - xp_before - half
	check(half < full, "con il ceppo d'allenamento chi resta impara di più (%d, %d)" % [half, full])
	# la ritirata con la cantina
	gs.inventory["rugiada"] = 4
	gs.end_expedition("sconfitta")
	check(int(gs.inventory["rugiada"]) == 2, "senza cantina metà zaino si perde")
	gs.upgrades["cantina"] = true
	gs.start_expedition(2, "lettiera")
	var bag := int(gs.inventory["rugiada"])
	gs.end_expedition("sconfitta")
	check(int(gs.inventory["rugiada"]) == bag, "con la cantina lo zaino torna intero")
	var guardian := {"nemico": "madre_muffa"}
	check(gs.guardian_amber(guardian) == 2 and gs.guardian_amber(guardian) == 0, "l'ambra del guardiano solo la prima volta")
	var snap := SaveGame.snapshot(gs)
	check(snap.has("upgrades") and snap.has("guardians_beaten"), "migliorie e guardiani battuti si salvano")
	gs.new_game()
	check(gs.upgrades.is_empty() and gs.ambra == 0, "una partita nuova comincia senza migliorie")


func test_key_bindings() -> void:
	var kb := KeyBindings.new()
	check(int(kb.keys["zaino"]) == KEY_I, "lo zaino di base è I")
	var msg := kb.assign("zaino", KEY_TAB)
	check(int(kb.keys["zaino"]) == KEY_TAB and int(kb.keys["squadra"]) == KEY_I, "un tasto già usato si scambia (%s)" % msg)
	kb.assign("mappa", KEY_G)
	kb.assign("micelio", KEY_G)
	check(int(kb.keys["mappa"]) == KEY_G and int(kb.keys["micelio"]) == KEY_G, "mappa e Micelio possono condividere il tasto")
	check(kb.assign("corri", KEY_ESCAPE).contains("serve già") and int(kb.keys["corri"]) == KEY_SHIFT, "Esc non si assegna")
	var copy := KeyBindings.new()
	copy.from_dict(kb.to_dict())
	check(copy.keys == kb.keys, "i tasti si salvano e si rileggono")
	copy.from_dict({"zaino": KEY_ENTER, "sconosciuta": KEY_P})
	check(int(copy.keys["zaino"]) == KEY_I and not copy.keys.has("sconosciuta"), "tasti salvati non validi tornano di base")
	# controller: i pulsanti restano anche dopo una riassegnazione dei tasti
	kb.apply()
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	pad_a.pressed = true
	check(InputMap.event_is_action(pad_a, "ui_accept"), "A del controller conferma")
	var pad_x := InputEventJoypadButton.new()
	pad_x.button_index = JOY_BUTTON_X
	pad_x.pressed = true
	check(InputMap.event_is_action(pad_x, "zaino") and InputMap.event_is_action(pad_x, "scegli_squadra"), "X apre lo zaino e sceglie la squadra all'Anello")
	var key_q := InputEventKey.new()
	key_q.physical_keycode = KEY_Q
	key_q.pressed = true
	check(InputMap.event_is_action(key_q, "eroe_prec"), "Q resta il tasto dell'eroe precedente")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	check(InputMap.event_is_action(stick, "sinistra"), "la levetta sinistra cammina")
	check(PadBindings.button_name("squadra") == "Y" and PadBindings.hint_name("Invio") == "A", "nomi dei pulsanti per i suggerimenti")
	kb.reset()
	kb.apply()


func test_save_slots() -> void:
	check(SaveGame.slot_path(1) == SaveGame.PATH, "lo slot 1 è il salvataggio di prima")
	check(SaveGame.slot_path(2) != SaveGame.slot_path(3), "ogni slot ha il suo file")
	var gs = _game_state()
	gs.new_game()
	gs.hero_progress("amanita")["level"] = 7
	gs.completed["lettiera"] = true
	var path := "user://prova_slot.save"
	SaveGame.write(SaveGame.snapshot(gs), path)
	var info := SaveGame.slot_summary(0, path)
	check(int(info["livello"]) == 7 and int(info["completati"]) == 1, "il riassunto dello slot (%s)" % [info])
	SaveGame.erase(path)
	check(SaveGame.slot_summary(0, path).is_empty(), "uno slot vuoto non ha riassunto")
	gs.new_game()


func test_conditions_and_build_scenes() -> void:
	var gs = _game_state()
	gs.new_game()
	gs.story_pending.clear()
	check(gs.condition_met("unito:porcino") and not gs.condition_met("unito:esca"), "unito: chi è nel gruppo")
	check(not gs.condition_met("sempre&unito:esca") and gs.condition_met("sempre&unito:amanita"), "le condizioni con & devono valere tutte")
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var pr: Dictionary = gs.hero_progress("amanita")
	pr["level"] = 9
	check(Progression.main_branch(data, pr) == "", "senza punti spesi nessun ramo principale")
	Progression.unlock(data, pr, "ardore")
	Progression.unlock(data, pr, "gambo_robusto")
	check(Progression.main_branch(data, pr) == "cappello_rosso", "4 punti nel Cappello rosso lo rendono il ramo principale")
	Progression.unlock(data, pr, "pioggia_di_spore")
	Progression.unlock(data, pr, "pelle_di_volva")
	check(Progression.main_branch(data, pr) == "", "a pari punti nessun ramo principale")
	Progression.unlock(data, pr, "infestazione")
	Progression.refund_micelio(data, pr)
	Progression.unlock(data, pr, "infestazione")
	Progression.unlock(data, pr, "fioritura_tossica")
	check(gs.condition_met("ramo:amanita:spore_velenose"), "ramo: la build di Amanita sul veleno")
	gs.check_story()
	check("build_amanita_spore_velenose" in gs.story_pending, "la scena sulla build arriva al villaggio")
	check(not "build_amanita_cappello_rosso" in gs.story_pending, "solo quella del ramo scelto")
	gs.new_game()


## Come si mettono in scena i momenti: stacchi, sguardi, chi se ne va, il finale per ultimo.
func test_scene_staging() -> void:
	for m in GameData.story()["momenti"]:
		var scene: Dictionary = m.get("scena", {})
		var last: int = m["battute"].size() - 1
		if scene.has("stacco"):
			var hour := float(scene["stacco"]["ora"])
			check(String(scene["stacco"]["testo"]) != "" and hour >= 0.0 and hour < 1.0, "%s: lo stacco ha testo e ora" % m["id"])
		if scene.has("guarda"):
			var look: Dictionary = scene["guarda"]
			check(look["luogo"] == "germoglio" and int(look["da"]) <= int(look["a"]) and int(look["a"]) <= last, "%s: lo sguardo sta dentro la scena" % m["id"])
		# chi esce non ha più niente da dire
		for id in scene.get("escono", {}):
			var data: Dictionary = GameData.villagers().get(id, GameData.combatants()["heroes"].get(id, GameData.combatants()["enemies"].get(id, {})))
			for i in range(int(scene["escono"][id]), last + 1):
				check(m["battute"][i][0] != data.get("name", ""), "%s: %s parla mentre se ne va" % [m["id"], id])
	var gs := root.get_node("GameState")
	var snap := SaveGame.snapshot(gs)
	gs.story_pending.assign(["primavera", "un_filo_fino_a_te"])
	check(gs.next_story()["id"] == "un_filo_fino_a_te" and gs.next_story()["id"] == "primavera", "il finale si racconta per ultimo")
	# il fratellino: dopo la Conca non si cerca più, e coi Lacci finiti torna con gli altri
	var state := {"fratellino": {"stato": Missions.ACTIVE, "conta": 0}}
	Missions.expire(state, {"torbiera": true})
	check(state.has("fratellino"), "prima della Conca la missione resta")
	Missions.expire(state, {"conca": true})
	check(state.is_empty(), "dopo la Conca la missione scade")
	check(not Missions.is_available(Missions.by_id("fratellino"), {}, {"ruscello": true, "conca": true}), "e non si trova più")
	gs.villagers.clear()
	gs.story_seen.erase("dopo_lacci")
	gs.completed["lacci"] = true
	gs.check_story()
	check("chiodinetto" in gs.present_villagers(), "coi Lacci finiti Chiodinetto è al villaggio")
	SaveGame.restore(gs, snap)


func test_new_villagers_and_missions() -> void:
	var villagers := GameData.villagers()
	for id in ["trombetta", "gelone"]:
		check(villagers.has(id) and ResourceLoader.exists(villagers[id]["sprite"]), "%s abita al villaggio con il suo sprite" % id)
	var rows: Array = GameData.village()["layout"]
	for id in villagers:
		var letter := String(villagers[id]["lettera"])
		check(rows.any(func(r: String) -> bool: return r.contains(letter)), "%s ha il suo posto nella mappa" % id)
	var ids := []
	for m in GameData.missions()["missioni"]:
		ids.append(m["id"])
	for id in ["conchiglia_cantante", "traghettatore", "sanguisughe", "canto_delle_rane"]:
		check(id in ids, "la missione %s esiste" % id)
	var gs = _game_state()
	gs.new_game()
	gs.villagers.clear()
	check(not "gelone" in gs.present_villagers(), "Gelone arriva solo dopo il salvataggio")
	check("trombetta" in gs.present_villagers(), "la Trombetta c'è dall'inizio")
	gs.new_game()


func Palette_has(color_name: String) -> bool:
	var palette := load("res://scripts/autoload/palette.gd")
	return palette.get_script_constant_map().has(color_name)


func test_equip_limit() -> void:
	var data: Dictionary = GameData.combatants()["heroes"]["porcino"]
	var progress := Progression.new_progress()
	progress["level"] = 7
	for id in ["terra_smossa", "odore_di_tartufo", "micelio_curativo", "rete_micelica"]:
		Progression.unlock(data, progress, id)
	var equipped := Progression.equipped(data, progress)
	check(equipped.size() == Progression.MAX_EQUIPPED, "al massimo %d abilità equipaggiate" % Progression.MAX_EQUIPPED)
	var extra: String = "rete_micelica"
	check(not extra in equipped, "la sesta abilità resta fuori")
	Progression.toggle_equip(data, progress, extra)
	check(not extra in Progression.equipped(data, progress), "con gli slot pieni non si equipaggia")
	Progression.toggle_equip(data, progress, "radici")
	Progression.toggle_equip(data, progress, extra)
	var now := Progression.equipped(data, progress)
	check(extra in now and not "radici" in now, "togliendone una si fa posto (%s)" % [now])
	var hero := Combatant.from_data("porcino", data, Combatant.Side.HEROES, progress)
	check(hero.action_ids == now, "in battaglia ci sono le abilità scelte")
	Progression.refund_micelio(data, progress)
	check(Progression.toggle_equip(data, progress, "rete_micelica") == "Non ancora imparata.", "non si equipaggia ciò che non si conosce")


func test_spora_strengthens_effects() -> void:
	var weak := Combatant.new()
	weak.spora = 0
	var strong := Combatant.new()
	strong.spora = 8
	var t1 := Combatant.new()
	t1.max_hp = 100
	t1.hp = 10
	var t2 := Combatant.new()
	t2.max_hp = 100
	t2.hp = 10
	BattleState._apply_effects(t1, {"cura": 10, "veleno": {"turni": 3, "danno": 2}}, weak)
	BattleState._apply_effects(t2, {"cura": 10, "veleno": {"turni": 3, "danno": 2}}, strong)
	check(t1.hp == 20 and t2.hp == 24, "la Spora aumenta le cure (+metà) (%d, %d)" % [t1.hp, t2.hp])
	check(int(t2.statuses["veleno"]["danno"]) == 4, "la Spora aumenta il veleno (+un quarto)")
	var rugiada: Dictionary = GameData.items()["rugiada"]
	var t3 := Combatant.new()
	t3.max_hp = 100
	t3.hp = 10
	BattleState.apply_item_outside(rugiada, t3)
	check(t3.hp == 10 + int(rugiada["effetti"]["cura"]), "gli oggetti non dipendono dalla Spora")


func test_enemy_level_scaling() -> void:
	var data: Dictionary = GameData.combatants()["enemies"]["lumachino"]
	var lv1 := Combatant.from_data("lumachino", data, Combatant.Side.ENEMIES, {"level": 1})
	var lv4 := Combatant.from_data("lumachino", data, Combatant.Side.ENEMIES, {"level": 4})
	check(lv4.max_hp == lv1.max_hp + 9, "un nemico di livello 4 ha più PV (%d)" % lv4.max_hp)
	check(lv4.forza > lv1.forza and lv4.xp > lv1.xp and lv4.ghiande >= lv1.ghiande, "e più forza, esperienza e ghiande")
	check(lv4.level == 4, "il livello si vede")
	var dungeon: Dictionary = GameData.dungeons()["lettiera"]
	check(Progression.enemy_level(dungeon, 1) == 1 and Progression.enemy_level(dungeon, 5) == 3, "Lettiera: dal livello 1 al 3")
	check(not "muffina" in Progression.enemy_kinds(dungeon, 1) and "muffina" in Progression.enemy_kinds(dungeon, 4), "la Muffina compare solo dal piano 4")
	var party: Array[Combatant] = []
	party.assign(_game_state().build_party())
	var state := BattleState.with_party(party, ["coleottero"], 1, 3)
	check(state.combatants[2].level == 3, "la battaglia usa il livello del piano")


func test_bait_draws_enemy_attacks() -> void:
	var state := _pair(11)
	var amanita := state.combatants[0]
	var porcino := state.combatants[1]
	amanita.hp = 3
	state.perform(porcino, "odore_di_tartufo", porcino)
	check(porcino.statuses.has("esca"), "Odore di tartufo dà lo stato Esca")
	var all_on_porcino := true
	for i in 20:
		var move := state.choose_enemy_move(state.combatants[2])
		if move["target"] != porcino and state.actions[move["action"]]["bersaglio"] == "nemico":
			all_on_porcino = false
	check(all_on_porcino, "con l'esca i nemici colpiscono Porcino anche se Amanita è più debole")


func test_hurt_enemy_heals_itself() -> void:
	var heroes: Array[Combatant] = []
	heroes.assign(_game_state().build_party())
	var state := BattleState.with_party(heroes, ["lombrico"], 12)
	var worm := state.combatants[2]
	worm.hp = 3
	var healed := false
	for i in 10:
		if state.choose_enemy_move(worm)["action"] == "rintanarsi":
			healed = true
	check(healed, "il Lombrico ferito si rintana")
	var before := worm.hp
	state.perform(worm, "rintanarsi", worm)
	check(worm.hp > before and worm.guarding, "Rintanarsi cura e para il prossimo colpo")


func test_poison_bonus_damage() -> void:
	var a := _pair(13)
	var b := _pair(13)
	var foe_a := a.combatants[2]
	var foe_b := b.combatants[2]
	foe_a.max_hp = 999
	foe_a.hp = 999
	foe_b.max_hp = 999
	foe_b.hp = 999
	foe_b.statuses["veleno"] = {"turni": 3, "danno": 1}
	a.perform(a.combatants[0], "fioritura_tossica", foe_a)
	b.perform(b.combatants[0], "fioritura_tossica", foe_b)
	check(999 - foe_b.hp > (999 - foe_a.hp) * 3 / 2, "Fioritura tossica fa molto più danno su chi è avvelenato")


func test_data_is_consistent() -> void:
	var actions := GameData.actions()
	var data := GameData.combatants()
	for id in data["heroes"]:
		check(data["heroes"][id].has("micelio"), "%s ha un Micelio delle abilità" % id)
	for id in data["enemies"]:
		for a in data["enemies"][id]["actions"]:
			check(actions.has(a), "mossa %s di %s esiste in actions.json" % [a, id])
		check(ResourceLoader.exists(data["enemies"][id]["sprite"]), "lo sprite di %s esiste" % id)
	for d in GameData.dungeons().values():
		if d is Dictionary:
			for e in d["nemici"]:
				check(data["enemies"].has(e), "il nemico %s del dungeon esiste" % e)
			for g in d.get("guardiani", []):
				check(data["enemies"].has(g["nemico"]), "il guardiano %s esiste" % g["nemico"])
				for item_id in g.get("bottino", {}):
					check(GameData.items().has(item_id), "il bottino %s esiste" % item_id)
	for id in data["enemies"]:
		for a in data["enemies"][id].get("fase2", {}).get("mosse", []):
			check(actions.has(a), "mossa di seconda fase %s esiste" % a)


func test_guardian_second_phase() -> void:
	var party: Array[Combatant] = []
	party.assign(_game_state().build_party())
	var state := BattleState.with_party(party, ["madre_muffa"], 21, 3)
	var boss := state.combatants[2]
	check(boss.rank == "boss", "la Madre Muffa è un boss")
	check(not "pioggia_grigia" in boss.action_ids, "all'inizio non sa la Pioggia grigia")
	var events := state._raw_damage(boss, boss.max_hp / 4)
	check(not boss.phase2_done, "sopra metà vita niente seconda fase")
	events = state._raw_damage(boss, boss.max_hp / 3)
	var phases := events.filter(func(e: Dictionary) -> bool: return e["type"] == "phase")
	check(phases.size() == 1 and boss.phase2_done, "sotto metà vita scatta la seconda fase")
	check("pioggia_grigia" in boss.action_ids and boss.statuses.has("difesa"), "in seconda fase ha mosse nuove e più difesa")
	events = state._raw_damage(boss, 1)
	check(events.filter(func(e: Dictionary) -> bool: return e["type"] == "phase").is_empty(), "la seconda fase scatta una volta sola")


func test_guardian_on_stairs_stays_put() -> void:
	var level := DungeonGenerator.new().generate(31)
	var foes := FloorEnemies.new(level, 31, ["lumachino"] as Array[String], 3)
	var dungeon: Dictionary = GameData.dungeons()["lettiera"]
	var boss := foes.place_guardian(Progression.guardian(dungeon, 5))
	check(boss.cell == level.stairs, "il boss sta sulla scala")
	var mini := FloorEnemies.new(level, 31, ["lumachino"] as Array[String], 0).place_guardian(Progression.guardian(dungeon, 3))
	check(level.room_at(mini.cell) != level.room_at(level.start), "il mini-boss non sta nella stanza di partenza")
	for i in 10:
		foes.take_turn(level.start)
	check(boss.cell == level.stairs, "il boss non si muove")
	check(not boss in foes.near(level.stairs, 30), "il boss non si unisce alle battaglie degli altri")
	check(Progression.guardian(dungeon, 2).is_empty(), "al piano 2 non ci sono guardiani")


func test_guardian_fights_with_escort() -> void:
	var party: Array[Combatant] = []
	party.assign(_game_state().build_party())
	var info: Dictionary = Progression.guardian(GameData.dungeons()["lettiera"], 5)
	var kinds: Array = [info["nemico"]]
	kinds.append_array(info["scorta"])
	var state := BattleState.with_party(party, kinds, 5, 3, int(info["livelli_extra"]))
	check(state.combatants.size() == 2 + 1 + info["scorta"].size(), "il boss combatte con la sua scorta")
	check(state.combatants[2].level == 4 and state.combatants[3].level == 3, "il boss ha un livello in più della scorta")


func test_follower_trail() -> void:
	var level := DungeonGenerator.new().generate(41)
	var trail := FollowerTrail.new()
	trail.place(level, level.start, 2)
	check(trail.cells.size() == 2 and not level.start in trail.cells, "due compagni accanto al capo")
	check(trail.cells[0] != trail.cells[1], "i compagni stanno su caselle diverse")
	trail.cells = [Vector2i(4, 5), Vector2i(3, 5)] as Array[Vector2i]
	trail.advance(Vector2i(5, 5), Vector2i(6, 5))
	check(Array(trail.cells) == [Vector2i(5, 5), Vector2i(4, 5)], "la fila avanza di una casella")
	# il capo torna indietro addosso al primo compagno: si scambiano, il secondo resta fermo
	trail.advance(Vector2i(6, 5), Vector2i(5, 5))
	check(trail.cells[0] == Vector2i(6, 5) and trail.cells[1] == Vector2i(4, 5), "scambio con il primo compagno (%s)" % [trail.cells])
	var hall := DungeonFloor.new(16, 5)
	hall.carve_rect(Rect2i(1, 2, 14, 1))
	var free := func(_c: Vector2i) -> bool: return false
	check(FollowerTrail.catch_up(hall, Vector2i(2, 2), Vector2i(9, 2), free) == Vector2i(4, 2), "chi è rimasto indietro recupera due caselle per passo")
	check(FollowerTrail.catch_up(hall, Vector2i(8, 2), Vector2i(9, 2), free) == Vector2i(9, 2), "arrivato al suo posto non lo supera")
	check(FollowerTrail.catch_up(hall, Vector2i(2, 2), Vector2i(9, 2), func(c: Vector2i) -> bool: return c == Vector2i(4, 2)) == Vector2i(3, 2), "non passa addosso a nessuno")


func test_story_unlocks_heroes_and_dungeons() -> void:
	var gs = _game_state()
	gs.new_game()
	check(Array(gs.available_dungeons()) == ["lettiera"], "all'inizio solo la Lettiera")
	var first: Dictionary = gs.next_story()
	check(first.get("id", "") == "inizio", "la storia comincia con Nonna Morchella")
	check(gs.next_story().is_empty(), "poi non c'è altro da raccontare")
	gs.dungeon_id = "lettiera"
	gs.end_expedition("completata")
	check("chiodino" in gs.recruited and "chiodino" in gs.party_ids(), "dopo la Lettiera arriva Chiodino ed entra in squadra")
	check(int(gs.hero_progress("chiodino")["level"]) == 4, "Chiodino arriva al livello 4")
	check("prato" in gs.available_dungeons() and not "ceppo" in gs.available_dungeons(), "si apre il Prato delle ortiche, non ancora il Ceppo")
	check(gs.next_story().get("id", "") == "dopo_lettiera", "c'è un nuovo momento da raccontare")
	gs.end_expedition("completata")
	check(gs.story_pending.is_empty(), "un momento si racconta una volta sola")
	gs.dungeon_id = "prato"
	gs.end_expedition("completata")
	check(gs.next_story().get("id", "") == "dopo_prato", "dopo il Prato si parla dei rivali")
	check("ceppo" in gs.available_dungeons() and not "torbiera" in gs.available_dungeons(), "si apre il Ceppo cavo, non ancora la Torbiera")
	gs.dungeon_id = "ceppo"
	gs.end_expedition("completata")
	check("esca" in gs.recruited and not "esca" in gs.party_ids(), "il Fungo dell'esca arriva, ma la squadra è piena")
	check(Array(gs.story_pending) == ["dopo_ceppo", "piena"], "dopo il Ceppo arriva Lattario a chiedere aiuto (%s)" % [gs.story_pending])
	check("ruscello" in gs.available_dungeons() and not "torbiera" in gs.available_dungeons(), "si apre il Ruscello")
	check(gs.current_hint() == GameData.story()["consigli"]["ruscello"], "il consiglio parla del Ruscello")
	gs.dungeon_id = "ruscello"
	gs.end_expedition("completata")
	check("ovolo" in gs.recruited, "dopo il Ruscello Ovolo si unisce")
	check(int(gs.hero_progress("ovolo")["level"]) >= 14, "Ovolo arriva almeno al livello 14")
	check("orto" in gs.available_dungeons() and not "torbiera" in gs.available_dungeons(), "si apre l'Orto, non ancora la Torbiera")
	gs.dungeon_id = "orto"
	gs.end_expedition("completata")
	check("torbiera" in gs.available_dungeons(), "dopo l'Orto si apre la Torbiera")


func test_party_choice() -> void:
	var gs = _game_state()
	gs.new_game()
	gs.recruit("chiodino")
	gs.recruit("esca")
	check(gs.party_ids().size() == 3, "la squadra arriva a tre")
	gs.toggle_party("amanita")
	check("amanita" in gs.party_ids(), "Amanita non si toglie")
	gs.toggle_party("porcino")
	gs.toggle_party("esca")
	check(gs.party_ids() == ["amanita", "chiodino", "esca"], "Porcino resta al villaggio, entra l'Esca (%s)" % [gs.party_ids()])
	var before: int = gs.hero_progress("porcino")["xp"]
	gs.reward(10, 0)
	check(int(gs.hero_progress("porcino")["xp"]) == before + 5, "chi resta al villaggio prende metà esperienza")
	var party: Array = gs.build_party()
	check(party.size() == 3, "in battaglia vanno in tre")


func test_multi_hit_drain_and_fire() -> void:
	var data := GameData.combatants()
	var hero := Combatant.from_data("chiodino", data["heroes"]["chiodino"], Combatant.Side.HEROES, {"level": 7})
	var foe := Combatant.from_data("formica", data["enemies"]["formica"], Combatant.Side.ENEMIES, {"level": 1})
	foe.max_hp = 999
	foe.hp = 999
	var state := BattleState.new([hero] as Array[Combatant], [foe] as Array[Combatant], 3)
	var events := state.perform(hero, "assalto_del_grappolo", foe)
	check(events.filter(func(e: Dictionary) -> bool: return e["type"] == "damage").size() == 4, "Assalto del grappolo colpisce quattro volte")
	var leech := Combatant.from_data("sanguisuga", data["enemies"]["sanguisuga"], Combatant.Side.ENEMIES, {"level": 1})
	leech.hp = 5
	var s2 := BattleState.new([hero] as Array[Combatant], [leech] as Array[Combatant], 4)
	s2.perform(leech, "succhiare", hero)
	check(leech.hp > 5, "Succhiare restituisce vita alla sanguisuga")
	var esca := Combatant.from_data("esca", data["heroes"]["esca"], Combatant.Side.HEROES, {"level": 7})
	var mold := Combatant.from_data("muffina", data["enemies"]["muffina"], Combatant.Side.ENEMIES, {"level": 1})
	var frog := Combatant.from_data("rana", data["enemies"]["rana"], Combatant.Side.ENEMIES, {"level": 1})
	for c in [mold, frog]:
		c.max_hp = 999
		c.hp = 999
		c.cappello = 0
	var s3 := BattleState.new([esca] as Array[Combatant], [mold, frog] as Array[Combatant], 5)
	s3.perform(esca, "vampata", null)
	check(999 - mold.hp > (999 - frog.hp) * 2, "il fuoco fa molto più male alla muffa che alla rana (%d contro %d)" % [999 - mold.hp, 999 - frog.hp])


func test_burn_speed_and_haste() -> void:
	var state := _pair(51)
	var amanita := state.combatants[0]
	var snail := state.combatants[2]
	BattleState._apply_effects(snail, {"brucia": {"turni": 2, "danno": 3}})
	var hp := snail.hp
	state.start_turn(snail)
	check(snail.hp == hp - 3, "la bruciatura fa danno a inizio turno")
	BattleState._apply_effects(snail, {"cura_veleno": true})
	check(not snail.statuses.has("brucia"), "Ricucire toglie anche le bruciature")
	var slow := amanita.delay_for(100)
	BattleState._apply_effects(amanita, {"ifa_su": {"valore": 5, "turni": 2}})
	check(amanita.delay_for(100) < slow, "Ifa+ accorcia l'attesa tra i turni")
	amanita.wait = 50.0
	BattleState._apply_effects(amanita, {"anticipo": 30})
	check(is_equal_approx(amanita.wait, 20.0), "Anticipo avvicina il turno")


func test_missions_board_and_limit() -> void:
	var state := {}
	var board := Missions.board(state, {})
	var ids: Array = board.map(func(m: Dictionary) -> String: return String(m["id"]))
	check("prime_spore" in ids and "cugino_smarrito" in ids, "all'inizio il Nodo offre le prime missioni")
	check(not "formiche_in_fila" in ids, "una missione che richiede la Lettiera non c'è ancora")
	check("formiche_in_fila" in Missions.board(state, {"lettiera": true}).map(func(m: Dictionary) -> String: return String(m["id"])), "dopo la Lettiera compare")
	Missions.accept(state, "prime_spore")
	Missions.accept(state, "cugino_smarrito")
	Missions.accept(state, "ali_di_polvere")
	check(Missions.count_active(state) == 3, "tre missioni attive")
	Missions.accept(state, "ampolla_di_torba")
	check(not state.has("ampolla_di_torba"), "non si superano le missioni attive massime")
	check(Missions.board(state, {})[0]["id"] in ["prime_spore", "cugino_smarrito", "ali_di_polvere"], "le missioni prese restano in bacheca")


func test_missions_progress_and_delivery() -> void:
	var state := {}
	Missions.accept(state, "prime_spore")
	Missions.on_defeat(state, "muffina")
	Missions.on_defeat(state, "ragno")
	check(Missions.progress_text(Missions.by_id("prime_spore"), state) == "1/3", "conta solo il nemico giusto")
	check(Missions.deliver(state, "prime_spore").is_empty(), "non si consegna prima di finire")
	Missions.on_defeat(state, "muffina")
	var done := Missions.on_defeat(state, "muffina")
	check(Array(done) == ["prime_spore"] and Missions.status(state, "prime_spore") == Missions.DONE, "alla terza muffina la missione è fatta")
	check(not Missions.deliver(state, "prime_spore").is_empty() and Missions.delivered(state, "prime_spore"), "si consegna")
	check(Missions.count_active(state) == 0, "una missione consegnata libera il posto")
	Missions.accept(state, "cugino_smarrito")
	check(Missions.floor_targets(state, "lettiera", 2).is_empty(), "il nipote non è al piano 2")
	check(Missions.floor_targets(state, "lettiera", 3).size() == 1, "il nipote è al piano 3")
	Missions.on_found(state, "cugino_smarrito")
	check(Missions.floor_targets(state, "lettiera", 3).is_empty(), "trovato, sparisce dal piano")
	Missions.accept(state, "fino_in_fondo")
	check(Missions.on_floor(state, "grotta", 4).is_empty(), "raggiungi: piano 4 non basta")
	check(Array(Missions.on_floor(state, "grotta", 5)) == ["fino_in_fondo"], "raggiungi: al piano 5 è fatta")


func test_mission_unlocks_dungeon_and_story() -> void:
	var gs = _game_state()
	gs.new_game()
	gs.next_story()
	for d in ["lettiera", "prato", "ceppo"]:
		gs.dungeon_id = d
		gs.end_expedition("completata")
	while not gs.next_story().is_empty():
		pass
	check(not "grotta" in gs.available_dungeons(), "la Grotta è chiusa senza la lanterna")
	Missions.accept(gs.missions, "lanterna_perduta")
	gs.mission_found("lanterna_perduta")
	var before: int = gs.ghiande
	var message: String = gs.deliver_mission("lanterna_perduta")
	check(message != "" and gs.ghiande > before, "la consegna dà il premio")
	check("grotta" in gs.available_dungeons(), "la lanterna apre la Grotta")
	check(gs.next_story().get("id", "") == "lanterna", "e Nonna Morchella ne parla")
	check(gs.deliver_mission("lanterna_perduta") == "", "una missione si consegna una volta")


func test_villagers_and_their_lines() -> void:
	var gs = _game_state()
	gs.new_game()
	var present: Array = gs.present_villagers()
	check("vescia" in present and not "prataiolo" in present, "Prataiolo all'inizio non abita al villaggio")
	var first: String = gs.villager_line("vescia")
	Missions.accept(gs.missions, "cugino_smarrito")
	gs.mission_found("cugino_smarrito")
	gs.deliver_mission("cugino_smarrito")
	check("prataiolo" in gs.present_villagers(), "soccorso, Prataiolo si trasferisce")
	check(gs.villager_line("vescia") != first, "Zia Vescia ringrazia")
	check(gs.villager_line("vescia").contains("Prataiolo"), "dopo la novità si parla della novità")
	var said := {}
	for i in 6:
		said[gs.villager_line("mazza")] = true
	check(said.size() >= 3, "Mazza di tamburo non dice sempre la stessa cosa")
	check(gs.condition_met("missione:cugino_smarrito") and not gs.condition_met("missione:prime_spore"), "condizioni sulle missioni")


## Le battute che invecchiano si spengono, ma nessuno resta mai senza niente da dire.
func test_old_lines_go_quiet() -> void:
	var gs = _game_state()
	gs.new_game()
	check(gs.villager_line("gallinaccio").begins_with("Io ascolto"), "Gallinaccio per prima cosa si presenta")
	check(gs.villager_line("trombetta").begins_with("Sono la Trombetta"), "e anche la Trombetta")
	var has := func(id: String, words: String) -> bool:
		return gs.villager_lines(id).any(func(line: String) -> bool: return line.contains(words))
	gs.completed["lettiera"] = true
	check(has.call("mazza", "Una volta avevo una lanterna"), "Mazza di tamburo cerca la lanterna")
	gs.missions["lanterna_perduta"] = {"stato": Missions.DELIVERED}
	check(not has.call("mazza", "Una volta avevo una lanterna"), "ritrovata, non la cerca più")
	gs.completed["faggio"] = true
	check(has.call("grillotalpa", "Sotto la neve"), "d'inverno si parla della neve")
	for id in GameData.dungeons():
		gs.completed[id] = true
	check(not has.call("grillotalpa", "Sotto la neve"), "in primavera non più")
	for id in GameData.villagers():
		check(not gs.villager_lines(id).is_empty(), "%s ha sempre qualcosa da dire" % id)
	for id in GameData.story()["consigli"]:
		check(not root.get_node("Options").fill_keys(String(GameData.story()["consigli"][id])).contains("{"), "consiglio %s: tasti sconosciuti" % id)
	gs.new_game()


func test_dark_floor_shows_only_nearby() -> void:
	var level := DungeonGenerator.new().generate(42)
	var room := level.rooms[0]
	var lit := level.visible_cells(room.get_center()).size()
	level.dark = true
	var dark := level.visible_cells(room.get_center()).size()
	check(dark == 25 and lit > dark, "al buio si vede solo intorno (%d contro %d)" % [dark, lit])


func test_new_data_is_consistent() -> void:
	var dungeons := GameData.dungeons()
	for m in Missions.all():
		if m.has("dungeon"):
			check(dungeons.has(m["dungeon"]) and int(m["piano"]) <= int(dungeons[m["dungeon"]]["piani"]), "missione %s: dungeon o piano sbagliato" % m["id"])
		if m["tipo"] == "recupera":
			check(GameData.items().has(String(m.get("oggetto", ""))), "missione %s: manca l'oggetto" % m["id"])
		if m.has("sblocca") and m["sblocca"].has("abitante"):
			check(GameData.villagers().has(m["sblocca"]["abitante"]), "missione %s: abitante sconosciuto" % m["id"])
		if m.has("sblocca") and m["sblocca"].has("dungeon"):
			check(dungeons.has(m["sblocca"]["dungeon"]), "missione %s: dungeon sconosciuto" % m["id"])
	for id in GameData.villagers():
		check(ResourceLoader.exists(GameData.villagers()[id]["sprite"]), "abitante %s: sprite mancante" % id)


func test_relationship_moments_wait_for_level() -> void:
	var gs = _game_state()
	gs.new_game()
	for d in ["lettiera", "prato"]:
		gs.dungeon_id = d
		gs.end_expedition("completata")
	check(not "legame_porcino" in gs.story_pending, "il momento di Porcino aspetta il livello 9")
	gs.hero_progress("amanita")["level"] = 9
	gs.end_expedition("fuga")
	check("legame_porcino" in gs.story_pending, "al livello 9, tornati al villaggio, Porcino parla con Amanita")
	check(gs.condition_met("livello:9") and not gs.condition_met("livello:10"), "condizione sul livello di Amanita")


func test_field_skills() -> void:
	var gs = _game_state()
	gs.new_game()
	var party: Array[Combatant] = []
	party.assign(gs.build_party())
	gs.hero_progress("porcino")["level"] = 3
	var porcino_data: Dictionary = GameData.combatants()["heroes"]["porcino"]
	check(FieldSkills.options(party, gs.learned_by_hero()).size() == 0, "senza sbloccare nulla, all'inizio niente abilità sulla mappa")
	Progression.unlock(porcino_data, gs.hero_progress("porcino"), "micelio_curativo")
	Progression.unlock(porcino_data, gs.hero_progress("porcino"), "odore_di_tartufo")
	var options := FieldSkills.options(party, gs.learned_by_hero())
	var effects: Array = options.map(func(o: Dictionary) -> String: return String(o["effect"]))
	check("cura" in effects and "rivela_oggetti" in effects, "Porcino, sbloccati Micelio curativo e Odore di tartufo, cura e fiuta sulla mappa (%s)" % [effects])
	check(not "intimidire" in effects, "Ardore di Amanita non è sbloccato")
	var heal: Dictionary = options[effects.find("cura")]
	party[0].hp = 5
	var porcino: Combatant = heal["hero"]
	var linfa_before := porcino.linfa
	FieldSkills.use(heal, party)
	check(party[0].hp > 5 and porcino.linfa == linfa_before - int(heal["linfa"]), "la cura sulla mappa costa linfa e cura la squadra")
	porcino.linfa = 0
	check(not FieldSkills.can_use(heal), "senza linfa non si usa")


func test_scared_enemies_keep_away() -> void:
	var level := DungeonGenerator.new().generate(7)
	var room := level.rooms[0]
	var foes := FloorEnemies.new(level, 3, ["muffina"] as Array[String], 0)
	var player := room.get_center()
	var e := FloorEnemies.MapEnemy.new("muffina", player + Vector2i(2, 0))
	if level.get_tile(e.cell) != DungeonFloor.FLOOR:
		e.cell = player + Vector2i(-2, 0)
	foes.enemies.append(e)
	foes.scared = 3
	var touching := foes.take_turn(player)
	check(touching == null and absi(e.cell.x - player.x) + absi(e.cell.y - player.y) >= 2, "un nemico spaventato non si avvicina")
	check(foes.scared == 2, "la paura dura un passo in meno")


func test_enemy_behaviors() -> void:
	var level := DungeonGenerator.new().generate(7)
	var room := level.rooms[0]
	var player := room.position
	# agguato: fermo e nascosto finché la squadra è lontana, poi salta fuori
	var foes := FloorEnemies.new(level, 3, ["ragnetto"] as Array[String], 0)
	var spider := FloorEnemies.MapEnemy.new("ragnetto", player + Vector2i(4, 0))
	foes.enemies.append(spider)
	foes.set_behavior(spider, "agguato", RandomNumberGenerator.new())
	if level.get_tile(spider.cell) == DungeonFloor.FLOOR and level.get_tile(player + Vector2i(2, 0)) == DungeonFloor.FLOOR:
		var start := spider.cell
		foes.take_turn(player)
		check(spider.hidden and spider.cell == start, "l'agguato aspetta nascosto")
		foes.take_turn(player + Vector2i(2, 0))
		check(not spider.hidden and spider.alert > 0, "da vicino l'agguato si scopre")
		check(foes.events.size() == 1 and foes.events[0]["tipo"] == "agguato", "l'agguato si annuncia")
	# pattuglia: va avanti e indietro tra due punti della stanza
	var walker := FloorEnemies.MapEnemy.new("formica", room.get_center())
	var guard := FloorEnemies.new(level, 3, ["formica"] as Array[String], 0)
	guard.enemies.append(walker)
	guard.set_behavior(walker, "pattuglia", RandomNumberGenerator.new())
	if walker.behavior == "pattuglia":
		var far_away := Vector2i(-100, -100)
		var reached := false
		for i in 30:
			guard.take_turn(far_away)
			if walker.cell == walker.patrol[1]:
				reached = true
		check(reached, "la pattuglia arriva all'altro capo del giro")
	# nemico raro: scappa, non attacca, e dopo un po' si dilegua
	var rare_foes := FloorEnemies.new(level, 3, ["lumachino"] as Array[String], 0)
	var rare: FloorEnemies.MapEnemy = null
	for seed_value in 50:
		rare = rare_foes.add_rare("scarabeo_dorato", 0.5, seed_value)
		if rare != null:
			break
	check(rare != null and rare.rare and rare.behavior == "timido", "il nemico raro compare (a volte)")
	check(rare_foes.add_rare("scarabeo_dorato", 0.0, 1) == null, "con probabilità 0 non compare")
	var center := level.room_at(rare.cell).get_center()
	rare.cell = center
	var near_cell := center + Vector2i(1, 0)
	if level.get_tile(near_cell) == DungeonFloor.FLOOR:
		var touching := rare_foes.take_turn(near_cell)
		check(touching == null, "il nemico raro non attacca")
		var gone := false
		for i in FloorEnemies.RARE_ESCAPE + 2:
			rare_foes.take_turn(near_cell)
			if not rare in rare_foes.enemies:
				gone = true
				break
		check(gone, "dopo un po' il nemico raro si dilegua")
	# squadra molto più forte: i nemici scappano
	var weak := FloorEnemies.new(level, 3, ["muffina"] as Array[String], 0)
	var mold := FloorEnemies.MapEnemy.new("muffina", room.get_center() + Vector2i(1, 0))
	weak.enemies.append(mold)
	weak.outclassed = true
	check(weak.take_turn(room.get_center()) == null, "i nemici troppo deboli non attaccano")
	var data: Dictionary = GameData.combatants()["enemies"]
	check(data["scarabeo_dorato"].has("bottino") and String(data["ragnetto"].get("mappa", "")) == "agguato", "comportamenti e bottino nei dati")
	for id in GameData.dungeon_ids():
		var raro: Dictionary = GameData.dungeons()[id].get("raro", {})
		check(raro.is_empty() or data.has(raro["nemico"]), "%s: il nemico raro esiste" % id)


func test_special_floors() -> void:
	for id in GameData.dungeon_ids():
		var dungeon: Dictionary = GameData.dungeons()[id]
		if Endless.is_endless(dungeon):
			continue
		var info: Dictionary = dungeon.get("piano_speciale", {})
		check(not info.is_empty(), "%s ha un piano speciale" % id)
		if info.is_empty():
			continue
		var n := int(info["piano"])
		check(n >= 1 and n <= int(dungeon["piani"]) and Progression.guardian(dungeon, n).is_empty(), "%s: il piano speciale esiste e non ha guardiani" % id)
		var sf := SpecialFloor.new(info["mappa"])
		var level := sf.level
		var dist := level.walk_distances(level.start)
		check(dist.has(level.stairs), "%s: dall'ingresso si arriva alla scala" % id)
		check(level.get_tile(level.start) == DungeonFloor.FLOOR and not level.rooms.is_empty(), "%s: ingresso e stanze" % id)
		for c in sf.enemy_cells + sf.item_cells:
			check(dist.has(c), "%s: %s raggiungibile" % [id, c])
		var features := FloorFeatures.new(level, 0, {}, {})
		sf.fill_features(features)
		for c in features.chests:
			# gli scrigni dietro le radici si raggiungono dopo averle bruciate
			check(dist.has(c) or features.chests[c]["segreto"], "%s: scrigno %s raggiungibile" % [id, c])
		for r in features.roots.duplicate():
			features.burn_near(r)
		var open_dist := level.walk_distances(level.start)
		var floor_cells := 0
		for y in level.height:
			for x in level.width:
				if level.is_walkable(Vector2i(x, y)):
					floor_cells += 1
		check(open_dist.size() == floor_cells, "%s: bruciate le radici, tutto il piano è raggiungibile" % id)
	var radici := SpecialFloor.new(GameData.dungeons()["radici"]["piano_speciale"]["mappa"])
	var f := FloorFeatures.new(radici.level, 0, {}, {})
	radici.fill_features(f)
	var secret := 0
	for c in f.chests:
		if f.chests[c]["segreto"]:
			secret += 1
	check(secret == 2 and f.secret_rooms.size() == 2, "Radici: due scrigni dietro le radici (%d, stanze %d)" % [secret, f.secret_rooms.size()])


func test_journal() -> void:
	var gs = _game_state()
	gs.new_game()
	check(Journal.bestiary(gs.bestiary).is_empty(), "il bestiario parte vuoto")
	gs.note_seen(["muffina", "muffina", "ragnetto"])
	gs.note_defeated(["muffina", "muffina"])
	var list := Journal.bestiary(gs.bestiary)
	check(list.size() == 2 and list[0]["id"] == "ragnetto", "nemici incontrati nell'ordine dei dati")
	check(int(gs.bestiary["muffina"]["sconfitti"]) == 2 and int(gs.bestiary["muffina"]["visti"]) == 2, "conta dei nemici")
	var facts := "\n".join(Journal.enemy_facts("muffina", gs.bestiary["muffina"]))
	check(facts.contains("Debole a: fuoco") and facts.contains("Sconfitti: 2") and facts.contains("Lettiera"), "scheda della muffina (%s)" % facts)
	check("\n".join(Journal.enemy_facts("scarabeo_dorato", {})).contains("Bottino"), "la scheda del nemico raro mostra il bottino")
	check("\n".join(Journal.enemy_facts("ragnetto", {})).contains("nascosto"), "la scheda dice come si muove")
	var story := Journal.story(gs.story_seen)
	check(story.size() == gs.story_seen.size() and not story.is_empty() and story[0]["titolo"] != "", "la storia vista ha i titoli")
	for m in GameData.story()["momenti"]:
		check(String(m.get("titolo", "")) != "", "%s ha un titolo" % m["id"])
	for id in GameData.combatants()["enemies"]:
		check(String(GameData.combatants()["enemies"][id].get("bestiario", "")) != "", "%s ha la voce del bestiario" % id)
	Missions.accept(gs.missions, "prime_spore")
	var ms := Journal.missions(gs.missions)
	check(ms.size() == 1 and ms[0]["stato"] == Missions.ACTIVE, "le missioni prese finiscono nel diario")
	var snap := SaveGame.snapshot(gs)
	check(snap.has("bestiary") and snap["bestiary"].has("muffina"), "il bestiario si salva")
	gs.new_game()


func test_every_dungeon_is_reachable() -> void:
	var dungeons := GameData.dungeons()
	var ids := GameData.dungeon_ids()
	# caricato qui, non col suo nome: usa gli autoload, che allo script dei test ancora mancano
	var floor_view: Dictionary = (load("res://scripts/dungeon/floor_view.gd") as GDScript).get_script_constant_map()
	var terrains: Array = floor_view["TERRAINS"]
	var atlas: Texture2D = load("res://art/dungeon/tiles.png")
	check(atlas.get_height() == terrains.size() * int(floor_view["PATCH"]) * int(floor_view["TILE"]), "un blocco di tile per ogni terreno")
	for id in ids:
		var d: Dictionary = dungeons[id]
		var needs := String(d.get("richiede", ""))
		check(needs == "" or ids.find(needs) < ids.find(id), "%s richiede un dungeon che viene prima" % id)
		if Endless.is_endless(d):
			for theme in d["temi"]:
				check(dungeons.has(theme) and not Endless.is_endless(dungeons[theme]), "%s: il tema %s è un dungeon" % [id, theme])
			continue
		var terrain := String(d["aspetto"]["terreno"])
		check(terrain in terrains, "%s: il terreno esiste nell'atlante" % id)
		var backdrop: GDScript = load("res://scripts/battle/battle_backdrop.gd")
		check(backdrop.get_script_constant_map()["AIRS"].has(terrain), "%s: la battaglia classica sa cosa c'è nell'aria" % id)
		var scene_path := "res://art/battle/%s.png" % terrain
		check(ResourceLoader.exists(scene_path) and Vector2((load(scene_path) as Texture2D).get_size()) == Vector2(640, 117), "%s: lo sfondo della battaglia classica" % id)
		for g in d.get("guardiani", []):
			check(GameData.combatants()["enemies"].has(g["nemico"]), "%s: guardiano %s sconosciuto" % [id, g["nemico"]])
	for m in GameData.story()["momenti"]:
		for who in m["battute"]:
			check(_line_ok(who), "momento %s: battuta malformata" % m["id"])
	for id in GameData.dungeon_ids():
		for g in GameData.dungeons()[id].get("guardiani", []):
			for who in g.get("dialogo", []) + g.get("dialogo_dopo", []):
				check(_line_ok(who), "%s: battuta malformata" % g["nemico"])
	for path in ["res://art/characters/funghetto_volti.png", "res://art/characters/morchella_volti.png", "res://art/items/gear.png"]:
		check(ResourceLoader.exists(path), "c'è %s" % path)


## Una battuta ben scritta: [chi, testo], con l'espressione, con la condizione; o una scelta che c'è.
func _line_ok(line: Array) -> bool:
	if Choices.asked(line) != "":
		return line.size() == 2 and GameData.choices().has(Choices.asked(line))
	if line.size() < 2 or line.size() > 4 or not line[1] is String:
		return false
	return line.size() == 2 or String(line[2]) in ["felice", "arrabbiato", "preoccupato", "sorpreso"] or (line.size() == 4 and String(line[2]) == "normale")


## Le scelte della storia: ognuna si incontra in una scena sola, ha risposte che stanno in una riga e
## che cambiano qualcosa dopo; gli effetti arrivano una volta sola e la risposta si salva.
func test_choices() -> void:
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	var scenes := []
	for m in GameData.story()["momenti"]:
		scenes.append(m["battute"])
	for id in GameData.dungeon_ids():
		for g in GameData.dungeons()[id].get("guardiani", []):
			scenes.append(g.get("dialogo_dopo", []))
	var asked := {}
	var everything := ""
	for lines in scenes:
		for line in lines:
			if Choices.asked(line) != "":
				asked[Choices.asked(line)] = int(asked.get(Choices.asked(line), 0)) + 1
	for path in ["storia", "dungeons", "chiacchiere"]:
		everything += FileAccess.get_file_as_string("res://data/%s.json" % path)
	var used := RegEx.create_from_string("scelta:([a-z_]+):([a-z_]+)").search_all(everything + FileAccess.get_file_as_string("res://data/abitanti.json"))
	for found in used:
		check(not Choices.option(found.get_string(1), found.get_string(2)).is_empty(), "%s: risposta che non esiste" % found.get_string())
	var lang: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lang/en.json"))
	for id in GameData.choices():
		check(int(asked.get(id, 0)) == 1, "la scelta %s si incontra una volta sola" % id)
		check(Choices.options(id).size() in [2, 3], "%s: due o tre risposte" % id)
		for o in Choices.options(id):
			check(everything.count("scelta:%s:%s\"" % [id, o["id"]]) >= 2, "%s:%s cambia qualcosa anche dopo" % [id, o["id"]])
			for big in [false, true]:
				UiFont.large = big
				for text in [String(o["testo"]), String(lang[o["testo"]])]:
					check(UiFont.width(text, 17) <= 466.0, "la risposta sta in una riga: %s" % text)
				UiFont.large = false
	check(not gs.condition_met("scelta:cugino:gara") and gs.condition_met("non:scelta:cugino:gara"), "senza risposta nessuna condizione vale")
	var before: int = gs.ghiande
	check(gs.choose("cugino", "gara").contains("30") and gs.ghiande == before + 30, "la scommessa di Russola arriva")
	gs.choose("cugino", "aspetto")
	check(gs.choices["cugino"] == "gara" and gs.ghiande == before + 30, "non si cambia risposta")
	check(gs.condition_met("scelta:cugino:gara") and not gs.condition_met("scelta:cugino:aspetto"), "vale solo la risposta data")
	gs.choose("promessa", "correre")
	check(Bonds.grade(gs.bonds, "amanita", "porcino") == 1, "il legame cresce")
	check(gs.choose("posto_letto", "amanita") == "" and Bonds.count(gs.bonds, "amanita", "grigino") == 12, "con chi non è ancora arrivato il filo cresce zitto")
	# la scena riletta nel diario
	var lines: Array = GameData.story()["momenti"].filter(func(m: Dictionary) -> bool: return m["id"] == "dopo_prato")[0]["battute"]
	var told: Array = gs.told_lines(lines)
	check(told.all(func(l: Array) -> bool: return l[1] is String), "nel diario non si sceglie di nuovo")
	check(told.any(func(l: Array) -> bool: return l[1] == Choices.option("cugino", "gara")["testo"]), "si rilegge la risposta data")
	check(Choices.may_play(lines[7], lines, gs.condition_met), "chi parla dopo una scelta della scena può servire")
	var snap := SaveGame.snapshot(gs)
	gs.new_game()
	check(gs.choices.is_empty() and gs.keepsake() == -1, "partita nuova, nessuna risposta")
	check(gs.told_lines(lines).any(func(l: Array) -> bool: return l[1] == Choices.options("cugino")[0]["testo"]), "un salvataggio di prima rilegge la prima risposta")
	SaveGame.restore(gs, snap)
	check(gs.choices.get("cugino") == "gara", "le risposte si salvano")
	gs.choose("germoglio", "lanterna")
	check(gs.keepsake() == 1, "la lanterna accanto al germoglio")
	gs.new_game()


func test_endless() -> void:
	var dungeons := GameData.dungeons()
	var base: Dictionary = dungeons["pozzo"]
	check(Endless.is_endless(base) and String(base["richiede"]) == "radici", "il pozzo si apre dopo le Radici")
	check(Endless.theme_id(base, 1) == "lettiera" and Endless.theme_id(base, 6) == "prato" and Endless.theme_id(base, 1 + 5 * base["temi"].size()) == "lettiera", "ogni 5 piani cambia tema, poi si ricomincia")
	check(Endless.enemy_level(base, 1) == 1 and Endless.enemy_level(base, 30) > Endless.enemy_level(base, 10), "i nemici crescono con i piani")
	var f3 := Endless.floor_dungeon(base, dungeons, 3, 7)
	check(Progression.guardian(f3, 3).is_empty() and f3.has("aspetto") and not f3.has("piano_speciale"), "piano 3: aspetto del tema, niente guardiano")
	check(Progression.enemy_level(f3, 3) == Endless.enemy_level(base, 3), "piano del pozzo: livello dei nemici giusto")
	check(Progression.enemy_kinds(f3, 3).size() == dungeons["lettiera"]["nemici"].size(), "tutti i nemici del tema dal primo piano")
	var f5 := Endless.floor_dungeon(base, dungeons, 5, 7)
	var g := Progression.guardian(f5, 5)
	check(not g.is_empty() and g["scorta"].size() <= 1 and not g.has("dialogo"), "piano 5: guardiano con poca scorta e senza scena")
	check(Endless.floor_dungeon(base, dungeons, 5, 7) == f5, "stesso seme, stesso piano")
	var first := Endless.gear_reward(base, dungeons, {}, 5, 1)
	check(first != "" and Endless.gear_tier(first, dungeons, base["temi"]) <= 1, "il primo guardiano lascia un pezzo dei primi")
	var gs = _game_state()
	gs.new_game()
	gs.completed["radici"] = true
	gs.recruit("chiodino")
	gs.hero_progress("amanita")["level"] = 20
	gs.add_item("rugiada", 5)
	check("pozzo" in gs.available_dungeons(), "il pozzo compare dopo il finale")
	gs.endless_hero = "chiodino"
	gs.start_expedition(11, "pozzo")
	check(gs.in_endless() and gs.party_ids() == ["chiodino"] and int(gs.hero_progress("chiodino")["level"]) == 1, "nel pozzo si scende da soli dal livello 1")
	check(Equipment.worn(gs.hero_progress("chiodino")).is_empty() and int(gs.inventory.get("rugiada", 0)) == 2, "senza equipaggiamento e con lo zaino del pozzo")
	check(not gs.is_last_floor() and not gs.save_game(), "nel pozzo non c'è ultimo piano e non si salva")
	gs.floor_number = 5
	var piece: String = gs.endless_gear()
	check(piece != "" and Equipment.worn(gs.hero_progress("chiodino")).values().has(piece), "il pezzo del guardiano si indossa subito")
	gs.reward(500, 30)
	gs.floor_number = 9
	gs.end_expedition("sconfitta")
	check(not gs.in_endless() and int(gs.hero_progress("amanita")["level"]) == 20 and int(gs.inventory.get("rugiada", 0)) > 2, "usciti dal pozzo tornano progressi e zaino veri")
	check(gs.endless_best == 9 and int(gs.hero_progress("chiodino")["level"]) > 1 and Equipment.worn(gs.hero_progress("chiodino")).is_empty(), "record segnato, la crescita del pozzo non resta")
	check("endless_best" in SaveGame.OPTIONAL_FIELDS, "il record si salva")


func test_easy_mode() -> void:
	BattleState.easy = false
	var normal := BattleState.with_party([] as Array[Combatant], ["lombrico"], 1, 10)
	BattleState.easy = true
	var easy := BattleState.with_party([] as Array[Combatant], ["lombrico"], 1, 10)
	BattleState.easy = false
	BattleState.easy = true
	var easy_late := BattleState.with_party([] as Array[Combatant], ["lombrico"], 1, 40)
	BattleState.easy = false
	var late := BattleState.with_party([] as Array[Combatant], ["lombrico"], 1, 40)
	check(float(easy_late.combatants[0].max_hp) / late.combatants[0].max_hp < float(easy.combatants[0].max_hp) / normal.combatants[0].max_hp, "più avanti la modalità facile aiuta di più")
	check(easy.combatants[0].max_hp < normal.combatants[0].max_hp and easy.combatants[0].forza < normal.combatants[0].forza, "in modalità facile i nemici sono più deboli")


func test_save_roundtrip() -> void:
	var gs = _game_state()
	gs.new_game()
	gs.ghiande = 321
	gs.add_item("linfa_dolce", 4)
	gs.dungeon_id = "lettiera"
	gs.end_expedition("completata")
	Missions.accept(gs.missions, "prime_spore")
	gs.hero_progress("amanita")["level"] = 7
	var before := SaveGame.snapshot(gs)
	var path := "user://test_salvataggio.save"
	check(SaveGame.write(before, path), "il salvataggio si scrive")
	gs.new_game()
	check(gs.ghiande != 321, "nuova partita: si riparte da zero")
	check(SaveGame.restore(gs, SaveGame.read(path)), "il salvataggio si rilegge")
	var after := SaveGame.snapshot(gs)
	for field in SaveGame.FIELDS:
		check(after[field] == before[field], "salvataggio: %s non torna uguale" % field)
	check(typeof(gs.hero_progress("amanita")["level"]) == TYPE_INT and gs.hero_progress("amanita")["level"] == 7, "i numeri restano interi")
	check(not SaveGame.restore(gs, {"versione": 1}), "un salvataggio incompleto non si carica")
	SaveGame.erase(path)
	check(SaveGame.read(path).is_empty(), "il salvataggio si cancella")
	gs.new_game()


## Il villaggio: i due strati hanno la stessa misura, ogni luogo e ogni abitante si raggiunge
## dalla partenza, e chi abita lì ha la sua lettera nella mappa.
func test_village_layout() -> void:
	var data := GameData.village()
	var rows: Array = data["layout"]
	var ground: Array = data["terreno"]
	check(rows.size() == ground.size(), "villaggio: strati con righe diverse")
	var level := DungeonFloor.new(String(rows[0]).length(), rows.size())
	var start := Vector2i(-1, -1)
	var solid := "#BENHMfwg"
	for y in rows.size():
		check(String(rows[y]).length() == String(ground[y]).length(), "villaggio: riga %d di misura diversa" % y)
		for x in String(rows[y]).length():
			var ch := String(rows[y])[x]
			if ch == "S":
				start = Vector2i(x, y)
			var is_villager := false
			for id in GameData.villagers():
				if GameData.villagers()[id]["lettera"] == ch:
					is_villager = true
			if not solid.contains(ch) and not is_villager:
				level.set_tile(Vector2i(x, y), DungeonFloor.FLOOR)
	check(start.x >= 0, "villaggio: manca la partenza")
	var reach := level.walk_distances(start)
	# ogni cosa (edifici compresi) ha almeno una casella raggiungibile accanto
	var touched := {}
	for y in rows.size():
		for x in String(rows[y]).length():
			var ch := String(rows[y])[x]
			if ch in ["#", "."]:
				continue
			var c := Vector2i(x, y)
			var near := reach.has(c)
			for d in DungeonFloor.DIRECTIONS:
				near = near or reach.has(c + d)
			touched[ch] = touched.get(ch, false) or near
	for ch in touched:
		check(touched[ch], "villaggio: '%s' non si raggiunge" % ch)
	for id in GameData.villagers():
		var letter: String = GameData.villagers()[id]["lettera"]
		check(rows.any(func(r: String) -> bool: return r.contains(letter)), "villaggio: manca %s" % id)


func test_slowing_in_a_row_fades() -> void:
	var foe := Combatant.from_data("lumachino", GameData.combatants()["enemies"]["lumachino"], Combatant.Side.ENEMIES)
	var hero := Combatant.from_data("chiodino", GameData.combatants()["heroes"]["chiodino"], Combatant.Side.HEROES)
	var turn := foe.delay_for(100.0)
	var lost: Array[float] = []
	for i in 6:
		var before := foe.wait
		BattleState._apply_effects(foe, {"ritardo": 500}, hero)
		lost.append(foe.wait - before)
	check(is_equal_approx(lost[0], turn * BattleState.MAX_SHIFT), "un rallentamento toglie al massimo una parte del turno")
	check(is_equal_approx(lost[1], lost[0] * 0.5), "il secondo di fila vale la metà")
	check(foe.wait < turn * BattleState.MAX_SHIFT * 2.0 + turn, "nessuno resta fermo per sempre")
	hero.wait = 50.0
	BattleState._apply_effects(hero, {"anticipo": 30}, hero)
	check(is_equal_approx(hero.wait, 50.0), "chi dà la spinta non spinge sé stesso")


func test_steps_cost_more_and_more() -> void:
	check(Progression.step_cost(0) == 1 and Progression.step_cost(11) == 1, "i primi dodici gradini costano 1")
	check(Progression.step_cost(12) == 2 and Progression.step_cost(24) == 3 and Progression.step_cost(40) == 3, "poi 2, poi 3")
	check(Progression.steps_cost(14) == 16, "quattordici gradini costano 16")
	var pr := Progression.new_progress()
	pr["nutrienti"] = 13
	for i in 12:
		Progression.spend_point(pr, "forza")
	check(int(pr["nutrienti"]) == 1 and not Progression.spend_point(pr, "forza"), "un Nutriente solo non basta per il tredicesimo")
	check(Progression.spend_point(pr, "ifa"), "ma basta per un'altra statistica")
	Progression.refund(pr)
	check(int(pr["nutrienti"]) == 13, "ridistribuire ridà tutto, anche i gradini cari")


func test_body_rings() -> void:
	var seen := []
	for part in Progression.BODY:
		seen.append_array(part["stats"])
		check(part["anelli"].size() == Progression.RINGS.size(), "%s ha un tratto per anello" % part["id"])
		for ring in part["anelli"]:
			for t in ring["tratti"]:
				check(Traits.TEXTS.has(t), "%s: tratto %s conosciuto" % [ring["nome"], t])
	check(seen == Progression.STATS, "ogni statistica sta in una parte del corpo")
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var gambo := Progression.body_part("gambo")
	var pr := {"level": 9, "nutrienti": 0, "bonus": {"vigore": 3, "forza": 2}}
	check(Progression.rings(pr, gambo) == 0, "cinque Nutrienti: ancora nessun anello")
	pr["bonus"]["forza"] = 3
	check(Progression.rings(pr, gambo) == 1 and Progression.traits(data, pr).has("rigenera"), "sei: il primo anello dà il suo tratto")
	pr["bonus"] = {"vigore": 14, "forza": 14}
	check(Progression.fed(pr, gambo) == 32 and Progression.rings(pr, gambo) == 2, "contano i Nutrienti spesi, non i gradini")


## Le partite salvate con le regole di prima (ogni punto costava 1) si convertono da sole.
func test_old_progress_migrates() -> void:
	var pr := {"level": 21, "xp": 0, "nutrienti": 0, "bonus": {"forza": 30, "vigore": 30}, "micelio": ["ardore"]}
	check(Progression.migrate(pr), "un progresso vecchio si converte")
	var b: Dictionary = pr["bonus"]
	var spent := Progression.steps_cost(int(b["forza"])) + Progression.steps_cost(int(b["vigore"]))
	check(spent + int(pr["nutrienti"]) == 60, "i Nutrienti sono gli stessi (%d + %d)" % [spent, int(pr["nutrienti"])])
	check(absi(int(b["forza"]) - int(b["vigore"])) <= 1 and int(pr["nutrienti"]) < 3, "nelle stesse proporzioni, senza avanzi (%s)" % [b])
	check(pr["micelio"] == ["ardore"], "i nodi del Micelio restano")
	check(not Progression.migrate(pr), "una volta sola")
	var untouched := {"level": 4, "nutrienti": 9, "bonus": {}}
	Progression.migrate(untouched)
	check(int(untouched["nutrienti"]) == 9, "chi non aveva speso ha ancora tutto")


func test_micelio_weaves() -> void:
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var pr := Progression.new_progress()
	pr["level"] = 30
	check(Progression.unlock_problem(data, pr, "filo_avvelenato") != "", "all'intreccio si arriva solo da uno dei due fili")
	Progression.unlock(data, pr, "ardore")
	check(Progression.unlock_problem(data, pr, "filo_avvelenato") == "", "basta il Cappello rosso")
	check(Progression.unlock_problem(data, pr, "fioritura_tossica") != "", "il terzo nodo del veleno è ancora lontano")
	Progression.unlock(data, pr, "filo_avvelenato")
	check(Progression.unlock_problem(data, pr, "fioritura_tossica") == "", "dall'intreccio si passa sull'altro filo")
	check(not Progression.is_unlocked(data, pr, "infestazione"), "saltando il nodo in mezzo")
	check(Progression.unlock_problem(data, pr, "cerchio_delle_streghe").contains("2"), "il cuore chiede due intrecci")
	Progression.unlock(data, pr, "gambo_robusto")
	Progression.unlock(data, pr, "sangue_caldo")
	check(Progression.unlock_problem(data, pr, "cerchio_delle_streghe") == "", "con due intrecci il cuore si apre")
	var hero := Combatant.from_data("amanita", data, Combatant.Side.HEROES, pr)
	check(hero.trait_value("attacco_veleno") == 2 and hero.trait_value("linfa_su_ko") == 4, "i tratti dei nodi arrivano in battaglia")


func test_traits_in_battle() -> void:
	var state := _pair(5)
	var hero: Combatant = state.combatants[0]
	var mate: Combatant = state.combatants[1]
	var foe: Combatant = state.combatants[2]
	var other: Combatant = state.combatants[3]
	hero.traits = {"attacco_veleno": 2, "contagio": 1, "linfa_su_ko": 4, "resiste": 1, "risparmio": 1, "durata": 1, "riparo_inizio": 1, "ko_cura": 5}
	foe.max_hp = 200
	foe.hp = 200
	state.begin_clash()
	state.perform(hero, "attacca", foe)
	check(foe.statuses.has("veleno") and int(foe.statuses["veleno"]["turni"]) == 3, "Attacca avvelena, un turno in più con durata")
	check(BattleState.linfa_cost(hero, GameData.actions()["colpo_pesante"]) == 2, "risparmio toglie 1 linfa")
	foe.hp = 1
	hero.linfa = 0
	mate.hp -= 6
	var mate_hp := mate.hp
	state.perform(hero, "attacca", foe)
	check(not foe.is_alive() and other.statuses.has("veleno"), "il veleno di chi cade passa a un altro")
	check(hero.linfa == 4 and mate.hp == mate_hp + 5, "un nemico battuto ridà linfa e cura la squadra")
	check(hero.covered, "il riparo di inizio scontro aspetta il primo colpo, anche se ha già agito")
	hero.covered = false
	hero.hp = 3
	state._raw_damage(hero, 50)
	check(hero.hp == 1 and hero.is_alive(), "la prima volta resta in piedi")
	state._raw_damage(hero, 50)
	check(not hero.is_alive(), "la seconda no")


func test_bonds() -> void:
	var gs = _game_state()
	gs.new_game()
	var heroes: Array = GameData.combatants()["heroes"].keys()
	for i in heroes.size():
		for j in range(i + 1, heroes.size()):
			var info := Bonds.info(heroes[i], heroes[j])
			check(not info.is_empty(), "%s e %s hanno il loro legame" % [heroes[i], heroes[j]])
			for t in info.get("tratti", {}):
				check(Traits.TEXTS.has(t), "%s: tratto %s conosciuto" % [info["nome"], t])
	var before: Array = gs.build_party()
	var messages: Array = gs.reward(0, 0, Bonds.STEPS[0])
	check(messages.size() == 1 and String(messages[0]).contains("Porcino"), "il primo filo si annuncia (%s)" % [messages])
	var after: Array = gs.build_party()
	check(after[0].cappello == before[0].cappello + 1 and after[1].cappello == before[1].cappello + 1, "vale per tutti e due")
	gs.reward(0, 0, Bonds.STEPS[2])
	check(gs.build_party()[0].traits.has("rigenera"), "al terzo grado arriva il tratto")
	gs.party.assign(["amanita"])
	check(not gs.build_party()[0].traits.has("rigenera"), "chi resta al villaggio non dà il suo filo")
	check(SaveGame.OPTIONAL_FIELDS.has("bonds"), "i legami si salvano")
	var old := {}
	Bonds.seed_from_history(old, ["amanita", "porcino", "chiodino"], ["amanita", "porcino"], 200)
	check(Bonds.grade(old, "amanita", "porcino") == 2 and Bonds.grade(old, "porcino", "chiodino") == 1, "una partita di prima non riparte da zero (%s)" % [old])
	gs.new_game()


func test_new_skill_can_replace_old() -> void:
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var pr := Progression.new_progress()
	pr["level"] = 10
	for id in ["pioggia_di_spore", "ardore", "infestazione"]:
		Progression.unlock(data, pr, id)
	var full := Progression.equipped(data, pr)
	check(full.size() == Progression.MAX_EQUIPPED, "con 5 abilità imparate 4 vanno in battaglia")
	var spare := ""
	for id in Progression.learned(data, pr):
		if not id in full:
			spare = id
	check(spare != "", "una resta a riposo")
	check(Progression.replace_equip(data, pr, full[0], spare), "lo scambio riesce")
	var now := Progression.equipped(data, pr)
	check(now[0] == spare and not full[0] in now and now.size() == Progression.MAX_EQUIPPED, "la nuova prende il posto della vecchia")


func test_enemies_spread_their_attacks() -> void:
	var state := _pair(7)
	var foe: Combatant = state.alive(Combatant.Side.ENEMIES)[0]
	var hit := {}
	for i in 60:
		hit[state.pick_target(foe, state.alive(Combatant.Side.HEROES))] = true
	check(hit.size() == 2, "i nemici non colpiscono sempre lo stesso eroe")
	var heroes := state.alive(Combatant.Side.HEROES)
	state.threat[heroes[0]] = 500
	var count := 0
	for i in 200:
		if state.pick_target(foe, heroes) == heroes[0]:
			count += 1
	check(count > 110, "chi fa più danni attira più colpi")


func test_language() -> void:
	Lang.use("en")
	check(Lang.t("Goccia di rugiada") == "Dewdrop", "le frasi si traducono")
	check(Lang.t("Hai trovato %d ghiande.") % 3 == "You found 3 acorns.", "le frasi con segnaposto si traducono prima di riempirle")
	check(String(GameData.items()["rugiada"]["name"]) == "Dewdrop", "i dati si leggono tradotti")
	check(String(GameData.combatants()["heroes"]["amanita"]["sprite"]).begins_with("res://"), "id e percorsi non si traducono")
	Lang.use("it")
	check(String(GameData.items()["rugiada"]["name"]) == "Goccia di rugiada", "si torna all'italiano")
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lang/en.json"))
	var missing := 0
	for key in en:
		if not String(key).begins_with("_") and String(en[key]) == "":
			missing += 1
	check(missing == 0, "tutto il testo ha la traduzione inglese (tools/i18n.py en)")


func test_equipment() -> void:
	var data: Dictionary = GameData.combatants()["heroes"]["amanita"]
	var owned := {"cappuccio_di_ghianda": 1, "ife_intrecciate": 1}
	var pa := Progression.new_progress()
	var pb := Progression.new_progress()
	var all := {"amanita": pa, "porcino": pb}
	var base := Progression.stat_value(data, pa, "cappello")
	check(Equipment.wear(owned, all, pa, "copricapo", "cappuccio_di_ghianda"), "si indossa un pezzo posseduto")
	check(Progression.stat_value(data, pa, "cappello") == base + 1, "il pezzo aggiunge le sue statistiche")
	check(not Equipment.wear(owned, all, pb, "copricapo", "cappuccio_di_ghianda"), "un pezzo solo non va su due eroi")
	check(not Equipment.wear(owned, all, pb, "amuleto", "ife_intrecciate"), "un pezzo va solo nel suo posto")
	check(Equipment.options(owned, all, pb, "copricapo").size() == 1, "per l'altro eroe il cappuccio non è libero")
	check(Equipment.cycle(owned, all, pa, "copricapo") == "", "Invio passa al pezzo dopo: niente")
	check(Equipment.free_count(owned, all, "cappuccio_di_ghianda") == 1, "tolto, torna libero")
	for id in Equipment.ids():
		var piece := Equipment.piece(id)
		check(String(piece["posto"]) in Equipment.SLOTS, "%s ha un posto valido" % id)
		check(piece.has("prezzo") or piece.has("guardiano"), "%s si trova da qualche parte" % id)
		for t in piece.get("tratti", {}):
			check(Traits.TEXTS.has(t), "%s: tratto %s conosciuto" % [id, t])
		if piece.has("guardiano"):
			check(GameData.combatants()["enemies"].has(piece["guardiano"]), "%s: il guardiano esiste" % id)
		if piece.has("richiede"):
			check(GameData.dungeons().has(piece["richiede"]), "%s: il dungeon esiste" % id)
	check(Equipment.shop_ids({}).size() == 3, "all'inizio la Bottega vende tre pezzi")
	var gs = _game_state()
	gs.new_game()
	check(gs.guardian_gear("mantide") == "seme_d_ortica", "la Mantide lascia il Seme d'ortica")
	check(gs.guardian_gear("mantide") == "", "ma solo la prima volta")
	check(SaveGame.OPTIONAL_FIELDS.has("gear"), "l'equipaggiamento si salva")
	gs.start_expedition(5, "lettiera")
	gs.end_expedition("fuga")
	check(is_equal_approx(gs.day_time, 0.55) and SaveGame.OPTIONAL_FIELDS.has("day_time"), "a ogni spedizione al villaggio passa un po' di giornata")


func test_equipment_traits() -> void:
	var data := GameData.combatants()
	var pr := Progression.new_progress()
	pr["gear"] = {"amuleto": "seme_d_ortica", "radici": "radice_della_quercia", "copricapo": "corona_di_nebbia"}
	var hero := Combatant.from_data("amanita", data["heroes"]["amanita"], Combatant.Side.HEROES, pr)
	check(int(hero.traits["rigenera"]) == 3, "i tratti dei pezzi si sommano")
	var pr2 := Progression.new_progress()
	pr2["gear"] = {"amuleto": "goccia_d_ambra", "radici": "radichette_svelte"}
	var quick := Combatant.from_data("porcino", data["heroes"]["porcino"], Combatant.Side.HEROES, pr2)
	var state := BattleState.with_party([hero, quick] as Array[Combatant], ["coleottero"], 3)
	check(state.spore == 1, "la Goccia d'ambra dà una spora a inizio battaglia")
	check(state.next_actor() == quick, "le Radichette svelte fanno agire per primi")
	var foe: Combatant = state.combatants[2]
	hero.hp -= 10
	var events := state.start_turn(hero)
	check(hero.hp == hero.max_hp - 7 and events.size() >= 1, "rigenera cura a ogni turno")
	for e in events:
		if e["type"] in ["heal", "linfa"]:
			check(SoundBank.event_sound(e, "") == "", "il recupero di ogni turno non suona")
	var foe_hp := foe.hp
	state.perform(foe, "attacca", hero)
	check(foe.hp == foe_hp - 2, "chi colpisce con la forza si punge sulle spine")
	var pr3 := Progression.new_progress()
	pr3["gear"] = {"amuleto": "cuore_di_muschio"}
	var calm := Combatant.from_data("chiodino", data["heroes"]["chiodino"], Combatant.Side.HEROES, pr3)
	calm.statuses["veleno"] = {"turni": 3, "danno": 6}
	var before := calm.hp
	state.start_turn(calm)
	check(calm.hp == before - 3, "il Cuore di muschio dimezza il veleno")


## Il gelo della Conca: camminando si perde linfa invece di recuperare, la Brace lo spegne.
func test_cold_floors() -> void:
	check(bool(GameData.dungeons()["conca"].get("freddo", false)), "la Conca è gelida")
	var level := DungeonGenerator.new().generate(3)
	var hero := Combatant.from_data("amanita", GameData.combatants()["heroes"]["amanita"], Combatant.Side.HEROES)
	var party: Array[Combatant] = [hero]
	var fc := FieldCombat.new(party, level, 1, 1)
	fc.place(hero, level.start)
	fc.cold = true
	hero.hp = 5
	var linfa := hero.linfa
	for i in FieldCombat.COLD_EVERY:
		fc.calm_turn()
	check(hero.hp == 5 and hero.linfa == linfa - 1, "al gelo niente vita e un po' di linfa in meno")
	hero.linfa = 0
	for i in FieldCombat.COLD_EVERY:
		fc.calm_turn()
	check(hero.linfa == 0, "la linfa non scende sotto zero")
	fc.cold = false
	for i in FieldCombat.REGEN_EVERY:
		fc.calm_turn()
	check(hero.hp == 6, "col fuoco acceso si torna a recuperare")
	check(Upgrades.cold_every({"focolare": true}, 12) > Upgrades.cold_every({}, 12), "il Focolare rallenta il gelo")


func test_winter_traps_and_moods() -> void:
	var data := GameData.events()
	# (FloorView usa la Palette: da qui se ne può leggere solo il testo)
	var drawn := FileAccess.get_file_as_string("res://scripts/dungeon/floor_view.gd")
	for id in GameData.dungeon_ids():
		var config: Dictionary = GameData.dungeons()[id].get("eventi", {})
		for kind in config.get("tipi_trappole", []):
			check(data["trappole"].has(kind) and drawn.contains('"%s": [' % kind), "%s: la trappola %s esiste e si disegna" % [id, kind])
		for kind in config.get("tipi_atmosfere", []):
			check(data["atmosfere"].has(kind), "%s: l'atmosfera %s esiste" % [id, kind])
	var gen := DungeonGenerator.new()
	var seen := {}
	for seed_value in 40:
		var level := gen.generate(seed_value)
		var config := {"atmosfera": 1.0, "trappole": [3, 3], "tipi_trappole": ["ghiaccio_sottile", "folata"], "tipi_atmosfere": ["nevicata"]}
		var open := FloorEvents.new(level, seed_value, config, {}, false, false)
		check(open.mood == "nevicata", "solo le atmosfere del dungeon")
		var guarded := FloorEvents.new(level, seed_value, config, {}, true, false)
		for c in guarded.traps:
			check(guarded.traps[c]["tipo"] == "folata", "col guardiano niente ghiaccio che cede")
		for c in open.traps:
			seen[open.traps[c]["tipo"]] = true
		# la folata posa la squadra in un'altra stanza, raggiungibile
		var foes := FloorEnemies.new(level, seed_value, ["lumachino"] as Array[String], 4)
		var target := open.wind_target(level.start, foes, FloorFeatures.new(level, 0, {}, {}))
		check(level.is_walkable(target) and level.room_at(target) != level.room_at(level.start), "seme %d: la folata porta altrove" % seed_value)
		check(open.clear_traps() == 3 or open.traps.is_empty(), "il Tocco grigio disfa le trappole")
		var common := FloorEvents.new(level, seed_value, {"atmosfera": 1.0, "trappole": [3, 3]}, {}, false, false)
		check(bool(data["atmosfere"][common.mood].get("comune", false)), "senza elenco solo atmosfere comuni")
	check(seen.size() == 2, "capitano tutte e due le trappole")


func test_chatter() -> void:
	var ids := {}
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for c in GameData.chatter():
		check(not ids.has(c["id"]), "chiacchierata %s ripetuta" % c["id"])
		ids[c["id"]] = true
		var speakers := {}
		for line in c["battute"]:
			check(heroes.has(line[0]) and String(line[1]).length() <= 110, "%s: battuta troppo lunga o eroe sconosciuto" % c["id"])
			speakers[line[0]] = true
		check(speakers.size() >= 2 and speakers.size() <= 3, "%s: si parla in due o tre" % c["id"])
		for d in c["dove"]:
			check(GameData.dungeons().has(d), "%s: dungeon %s sconosciuto" % [c["id"], d])
	var always := func(_when: String) -> bool: return true
	var pair := Chatter.available("lettiera", ["amanita", "porcino"], {}, always)
	check(pair.size() >= 4, "nella Lettiera la coppia iniziale ha di che parlare")
	check(Chatter.available("lettiera", ["amanita"], {}, always).is_empty(), "da soli non si chiacchiera")
	var first := Chatter.pick(pair, 5)
	check(Chatter.pick(pair, 5)["id"] == first["id"], "stesso seme, stessa chiacchierata")
	check(not Chatter.available("lettiera", ["amanita", "porcino"], {first["id"]: true}, always).has(first), "una volta sola")
	check(Chatter.pick([] as Array[Dictionary], 1).is_empty(), "niente da dire")
	var never := func(_when: String) -> bool: return false
	var gray := func(c: Dictionary) -> bool: return c["id"] == "lettiera_grigio"
	check(Chatter.available("lettiera", ["amanita", "porcino"], {}, never).any(gray), "finché c'è il grigio se ne parla")
	check(not Chatter.available("lettiera", ["amanita", "porcino"], {}, always).any(gray), "battuta la Madre Muffa non più (fino_a)")


## Il villaggio parla dell'ultima spedizione (una volta), di chi è in squadra e della stagione.
func test_village_reacts() -> void:
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	check(VillageNews.greeting(gs.last_trip, "mazza", gs.condition_met).is_empty(), "prima di partire nessuno saluta")
	gs.start_expedition(7, "lettiera")
	gs.end_expedition("completata")
	check(gs.condition_met("ritorno:lettiera&prima_volta") and not gs.condition_met("esito:fuga"), "la prima volta che si finisce la Lettiera")
	var hello := VillageNews.greeting(gs.last_trip, "mazza", gs.condition_met)
	check(String(hello.get("testo", "")).contains("Tutti usciti"), "Mazza di tamburo saluta chi torna dalla Lettiera")
	check(VillageNews.greeting(gs.last_trip, "mazza", gs.condition_met).is_empty(), "e saluta una volta sola")
	check(gs.villager_line("vescia").contains("lettiera"), "la prima volta parlano le battute sui progressi")
	gs.start_expedition(8, "lettiera")
	gs.floor_number = 4
	gs.end_expedition("sconfitta")
	check(not gs.condition_met("prima_volta") and gs.condition_met("piano:4") and not gs.condition_met("piano:5"), "si ricorda fin dove si è arrivati")
	var lines: Array = []
	for e in GameData.reactions()["vescia"]["ritorno"]:
		lines.append(e["testo"])
	check(gs.villager_line("vescia") in lines, "dopo una sconfitta Zia Vescia ne parla")
	check(not gs.villager_line("vescia") in lines, "ma non lo ripete")
	var greeted := 0
	for id in GameData.villagers():
		greeted += 0 if VillageNews.greeting(gs.last_trip, id, gs.condition_met).is_empty() else 1
	check(greeted == VillageNews.GREETINGS_PER_TRIP, "salutano in pochi (%d)" % greeted)
	# il salvataggio se lo ricorda, quelli vecchi non lo hanno
	var data := SaveGame.snapshot(gs)
	gs.last_trip = {}
	check(SaveGame.restore(gs, data) and gs.last_trip["dungeon"] == "lettiera" and gs.last_trip["raccontati"].has("vescia"), "l'ultima spedizione si salva")
	# la squadra: un eroe che entra fa dire qualcosa di nuovo
	gs.party.assign(["amanita"])
	gs.villager_line("coprino")
	gs.villager_line("coprino")
	gs.villager_line("coprino")
	gs.party.assign(["amanita", "porcino"])
	check(gs.villager_line("coprino").contains("pilastro"), "Mastro Coprino nota che c'è Porcino")
	check(gs.condition_met("stagione:autunno") and not gs.condition_met("stagione:inverno"), "la stagione è una condizione")
	gs.party.assign(["amanita"])
	check(VillageNews.comments("vescia", gs.condition_met).any(func(t: String) -> bool: return t.contains("Porcino è rimasto qui")), "e nota chi resta a casa")
	# il freddo si sente prima della neve, e poi non più
	gs.completed["torbiera"] = true
	check(VillageNews.comments("gelone", gs.condition_met).any(func(t: String) -> bool: return t.contains("pizzicava")), "l'inverno si avvicina")
	gs.completed["faggio"] = true
	check(not VillageNews.comments("gelone", gs.condition_met).any(func(t: String) -> bool: return t.contains("pizzicava")), "arrivata la neve non si avvicina più")
	gs.new_game()
	check(gs.last_trip.is_empty(), "una partita nuova comincia senza racconti")


## Ogni condizione di reazioni.json si legge, i saluti stanno in un fumetto e c'è sempre chi reagisce.
func test_reactions_data() -> void:
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	var heroes: Dictionary = GameData.combatants()["heroes"]
	var all := GameData.reactions()
	var kinds := ["ritorno", "esito", "piano", "prima_volta", "squadra", "unito", "stagione", "completato", "visto"]
	for who in all:
		check(who == "morchella" or GameData.villagers().has(who), "reazioni: %s non abita qui" % who)
		for kind in all[who]:
			for e in all[who][kind]:
				for part in String(e["quando"]).split("&"):
					var bare := part.trim_prefix("non:")
					var value := bare.get_slice(":", 1)
					var ok: bool = bare.get_slice(":", 0) in kinds
					match bare.get_slice(":", 0):
						"ritorno", "completato":
							ok = GameData.dungeons().has(value)
						"squadra", "unito":
							ok = heroes.has(value)
						"esito":
							ok = value in ["completata", "fuga", "sconfitta"]
						"stagione":
							ok = value in ["autunno", "inverno", "primavera"]
					check(ok, "reazioni di %s: condizione sconosciuta %s" % [who, part])
				if kind == "saluti":
					check(String(e["testo"]).length() <= 90, "saluto troppo lungo: %s" % e["testo"])
				if e.has("risposta"):
					check(heroes.has(e["risposta"][0]), "risponde un eroe che non c'è")
					check(e["risposta"][0] == "amanita" or String(e["quando"]).contains("squadra:" + String(e["risposta"][0])), "risponde solo chi è in squadra")
	# Mazza di tamburo sta accanto all'arrivo: deve avere un saluto per ogni ritorno possibile
	for dungeon in GameData.dungeon_ids():
		for outcome in ["completata", "fuga", "sconfitta"]:
			for first in [true, false]:
				var trip := VillageNews.new_trip(dungeon, outcome, 2, first and outcome == "completata", 3)
				gs.last_trip = trip
				var line := VillageNews.greeting(trip, "mazza", gs.condition_met)
				check(not line.is_empty(), "Mazza di tamburo tace: %s %s" % [dungeon, outcome])
	gs.new_game()


func test_seasons_and_sprout() -> void:
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	check(gs.season() == "autunno" and gs.sprout_stage() == 0, "si comincia d'autunno, senza germoglio")
	gs.completed["faggio"] = true
	check(gs.season() == "inverno", "dopo il faggio nevica")
	gs.completed["conca"] = true
	check(gs.sprout_stage() == 1, "dopo la Conca spunta il germoglio")
	gs.story_seen["ninnananna"] = true
	check(gs.sprout_stage() == 2, "poi arrivano i lacci")
	gs.completed["lacci"] = true
	check(gs.season() == "primavera" and gs.sprout_stage() == 3, "alla fine è primavera e il germoglio è libero")
	check(gs.condition_met("non:completato:pozzo") and not gs.condition_met("non:completato:lacci"), "condizioni al contrario")
	gs.new_game()
	check(gs.available_upgrades().size() < Upgrades.all().size(), "le migliorie dell'inverno non si vedono subito")
	gs.ghiande = 9999
	gs.ambra = 99
	check(not gs.build_upgrade("focolare"), "e non si possono costruire prima")
	gs.new_game()


## Tutta la campagna, un dungeon dopo l'altro: si aprono in ordine, Grigino si unisce, il finale arriva
## per ultimo e ogni parte ha un consiglio.
func test_second_part_story() -> void:
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	var told: Array[String] = []
	for id in ["lettiera", "prato", "ceppo", "ruscello", "orto", "torbiera", "radici", "faggio", "conca", "lacci"]:
		check(id in gs.available_dungeons(), "%s si apre al momento giusto" % id)
		check(gs.current_hint() == GameData.story()["consigli"].get(id, ""), "Nonna Morchella parla di %s" % id)
		gs.dungeon_id = id
		gs.end_expedition("completata")
		while true:
			var m: Dictionary = gs.next_story()
			if m.is_empty():
				break
			told.append(m["id"])
			if m.get("finale", false):
				check(id == "lacci", "il finale solo dopo i Lacci neri")
	check("grigino" in gs.recruited, "Grigino si unisce")
	check(told.has("primavera") and told.find("dopo_lacci") < told.find("primavera"), "prima la mano, poi la festa")
	check(told.find("dopo_conca") < told.find("ninnananna"), "prima la fogliolina, poi la ninnananna")
	for page in GameData.story()["finale"]:
		check(page["stagione"] in ["primavera", "estate", "autunno", "inverno"] and int(page["eta"]) <= 3, "quadri del finale")
	gs.missions["seme_antico"] = {"stato": Missions.ACTIVE}
	Missions.prune(gs.missions)
	check(not gs.missions.has("seme_antico"), "le missioni che non esistono più spariscono")
	gs.new_game()
	for i in 3:
		check(not gs.return_message.contains("facile"), "il consiglio non arriva prima della terza ritirata")
		gs.start_expedition(1, "lettiera")
		gs.end_expedition("sconfitta")
	check(gs.return_message.contains("facile"), "dopo tre ritirate di fila si ricorda la modalità facile")
	gs.return_message = ""
	gs.new_game()
	gs.completed["torbiera"] = true
	check("torbiera" in gs.available_dungeons(), "un salvataggio di prima dell'Orto tiene aperta la Torbiera già finita")
	gs.new_game()


func test_guardians_say_goodbye() -> void:
	var gs = _game_state()
	gs.autosave = false
	gs.new_game()
	for id in GameData.dungeon_ids():
		for g in GameData.dungeons()[id].get("guardiani", []):
			check(not (g.get("dialogo_dopo", []) as Array).is_empty(), "%s ha qualcosa da dire quando perde" % g["nemico"])
	var guardian: Dictionary = GameData.dungeons()["lettiera"]["guardiani"][0]
	check(not gs.boss_farewell(guardian).is_empty() and gs.boss_farewell(guardian).is_empty(), "solo la prima volta")
	check(SaveGame.snapshot(gs).has("boss_farewells") and SaveGame.snapshot(gs).has("chats_heard"), "si salvano")
	gs.new_game()


## Ogni suono chiesto dal codice c'è, ogni file esiste, e le licenze sono solo quelle permesse.
func test_sound_bank() -> void:
	var bank := SoundBank.data()
	for kind in ["musica", "ambienti"]:
		for id in bank[kind]:
			check(ResourceLoader.exists(String(bank[kind][id]["file"])), "file di %s" % id)
			var stream: AudioStream = load(String(bank[kind][id]["file"]))
			check(stream != null and stream.get_length() > 20.0, "%s dura abbastanza per un ciclo" % id)
	for id in bank["suoni"]:
		for path in bank["suoni"][id]["file"]:
			check(ResourceLoader.exists(String(path)), "file del suono %s" % id)
	for id in bank["luoghi"]:
		var place := SoundBank.place(id)
		check(bank["musica"].has(place["musica"]), "musica di %s" % id)
		check(place["ambiente"] == "" or bank["ambienti"].has(place["ambiente"]), "ambiente di %s" % id)
	for id in GameData.dungeon_ids():
		check(SoundBank.place(id)["musica"] != "", "il dungeon %s ha la sua musica" % id)
	check(SoundBank.place("posto_che_non_esiste")["musica"] == "", "un posto senza musica resta in silenzio")
	check(bank["musica"].has("guardiano"), "i guardiani hanno la loro musica")
	for source in SoundBank.credits():
		check(source["licenza"] in ["CC0", "CC BY 3.0", "CC BY 4.0", "SIL OFL 1.1"], "licenza di %s" % source["titolo"])
		check(String(source["autore"]) != "" and String(source["pagina"]) != "", "autore e pagina di %s" % source["titolo"])
	# i suoni chiesti nel codice con Sound.play("...")
	var asked := RegEx.create_from_string("play\\(\"([a-z_]+)\"(?: if [^\\n]* else \"([a-z_]+)\")?\\)")
	for path in _scripts_in("res://scripts"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if not line.contains("Sound.play(") and not path.ends_with("sound.gd"):
				continue
			for m in asked.search_all(line):
				for group in [1, 2]:
					check(m.get_string(group) == "" or bank["suoni"].has(m.get_string(group)), "manca il suono %s (%s)" % [m.get_string(group), path])
	# e quelli degli eventi di battaglia
	var events: Array[Dictionary] = [{"type": "heal"}, {"type": "linfa"}, {"type": "guard"}, {"type": "defeated"}, {"type": "phase"},
			{"type": "status", "status": "difesa"}, {"type": "status", "status": "ifa_su"}, {"type": "damage", "source": "veleno"},
			{"type": "damage", "source": "brucia"}]
	for e in events:
		check(bank["suoni"].has(SoundBank.event_sound(e, "")), "suono dell'evento %s" % str(e))
	for anim in SoundBank.HIT_KINDS + ["cura"]:
		check(bank["suoni"].has(SoundBank.event_sound({"type": "damage"}, anim)), "suono del colpo %s" % anim)
	check(SoundBank.event_sound({"type": "expired"}, "") == "", "gli altri eventi non suonano")


func _scripts_in(folder: String) -> Array[String]:
	var result: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			result.append(folder + "/" + file)
	for sub in DirAccess.get_directories_at(folder):
		result.append_array(_scripts_in(folder + "/" + sub))
	return result


## Il font del gioco ha tutte le lettere che servono, e ogni frase sta nel foglio dei dialoghi
## (quattro righe), in italiano e in inglese, anche con il testo grande.
func test_text_fits_the_paper() -> void:
	var lang: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lang/en.json"))
	var phrases: Array[String] = []
	for key in lang:
		# i consigli hanno {azione} al posto dei tasti: si controlla la frase come si vede
		phrases.append(root.get_node("Options").fill_keys(String(key)))
		phrases.append(root.get_node("Options").fill_keys(String(lang[key])))
	var missing := {}
	for path in [UiFont.TEXT_PATH, UiFont.SMALL_PATH]:
		var font: Font = load(path)
		for phrase in phrases:
			for i in phrase.length():
				var code := phrase.unicode_at(i)
				if code > 32 and not font.has_char(code) and not phrase[i] in "↑↓←→":
					missing[phrase[i]] = true
	check(missing.is_empty(), "nel font Sottobosco mancano: %s" % " ".join(missing.keys()))
	var before := UiFont.large
	var too_long: Array[String] = []
	for big in [false, true]:
		UiFont.large = big
		for phrase in phrases:
			if phrase.length() > 120 and UiFont.wrap_lines(phrase, 484.0, 17).size() > 4:
				too_long.append(phrase)
	UiFont.large = before
	check(too_long.is_empty(), "frasi troppo lunghe per il foglio dei dialoghi: %s" % str(too_long))
