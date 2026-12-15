extends SceneTree
## Test senza dipendenze esterne. Da riga di comando:
##   godot --headless --path . --script res://tests/run_tests.gd
## Esce con codice 0 se tutto passa, 1 altrimenti.

var failures := 0


func _initialize() -> void:
	test_generator_is_deterministic()
	test_every_floor_is_connected()
	test_stairs_are_far_from_start()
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
