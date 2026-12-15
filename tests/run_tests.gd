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
