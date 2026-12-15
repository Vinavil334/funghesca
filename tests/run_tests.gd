extends SceneTree
## Test senza dipendenze esterne. Da riga di comando:
##   godot --headless --path . --script res://tests/run_tests.gd
## Esce con codice 0 se tutto passa, 1 altrimenti.

var failures := 0


func _initialize() -> void:
	test_generator_is_deterministic()
	test_every_floor_is_connected()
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
	var added := level.reveal_from(corridor)
	check(added <= 25, "in corridoio si vede al massimo un quadrato 5x5")
	check(not level.is_explored(corridor + Vector2i(3, 0)), "in corridoio non si vede oltre 2 caselle")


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
	check(beetle.wait >= before + 90.0, "Radici aggiungono 90 tick all'attesa del nemico")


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
	var gained := Progression.add_xp(progress, 40)
	check(gained == 2, "45 punti esperienza danno 2 livelli (%d)" % gained)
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
