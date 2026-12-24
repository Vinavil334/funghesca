extends SceneTree
## Il ritmo delle spedizioni: guarda i piani di ogni dungeon come li prepara il gioco (FloorSetup) e
## dice dove si somigliano, senza giocarli.
##   godot --headless --path . --script res://tools/rhythm.gd -- [30] [dungeon=lacci]
## Il numero è quanti semi per piano. Per ogni piano stampa: passi dall'ingresso alla scala, passi per
## un giro delle stanze (il 70%, le più vicine prima), nemici, che cosa lo distingue sempre (guardiano,
## fatto a mano, luogo, pianta, atmosfera o nemici suoi, nemici nuovi) e quante volte su cento non capita niente (né atmosfera né
## mercante, tana, fonte o stanza chiusa). "UGUALE" = niente di suo: è un piano da variare.


func _initialize() -> void:
	var seeds := 30
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dungeon="):
			only = a.trim_prefix("dungeon=")
		elif a.is_valid_int():
			seeds = int(a)
	var setup_script: GDScript = load("res://scripts/dungeon/floor_setup.gd")
	var generator = load("res://scripts/dungeon/dungeon_generator.gd").new()
	var dungeons: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dungeons.json"))
	var same := 0
	var total := 0
	for id in dungeons:
		if id == "_nota" or dungeons[id].get("infinito", false) or (only != "" and id != only):
			continue
		var dungeon: Dictionary = dungeons[id]
		print("== %s" % dungeon["name"])
		var known: Array = []
		for number in range(1, int(dungeon["piani"]) + 1):
			var straight := 0
			var tour := 0
			var foes := 0
			var plain := 0
			var signs: Array[String] = []
			var kinds: Array = []
			for s in seeds:
				var f = setup_script.new(generator, dungeon, number, hash([id, number, s]), 1)
				straight += int(f.level.walk_distances(f.level.start)[f.level.stairs])
				tour += _tour(f.level)
				foes += f.foes.enemies.size()
				if f.events.mood == "" and not f.events.has_merchant() and not f.foes.lair.has_area() \
						and f.features.spring.x < 0 and f.features.secret_rooms.is_empty() and not f.features.vault.has_area():
					plain += 1
				if s == 0:
					if not f.guardian.is_empty():
						signs.append("guardiano")
					if f.special != null:
						signs.append("fatto a mano")
					if f.place.kind != "":
						signs.append("luogo: " + f.place.kind)
					for what in ["forma", "atmosfera", "nemici"]:
						if f.own.has(what):
							signs.append("suo: " + what)
					kinds = f._kinds
			var fresh := kinds.filter(func(k: String) -> bool: return not k in known)
			known.append_array(fresh)
			if not fresh.is_empty():
				signs.append("nuovi: " + ", ".join(fresh))
			total += 1
			# un nemico nuovo tra gli altri si nota, ma non fa da solo un piano diverso
			var own := signs.any(func(t: String) -> bool: return not t.begins_with("nuovi"))
			if not own and number > 1:
				same += 1
			print("  P%d  scala %3d  giro %3d  nemici %.1f  niente di speciale %3d%%  %s%s" % [number, straight / seeds, tour / seeds,
					float(foes) / seeds, 100 * plain / seeds, " · ".join(signs), "" if own or number == 1 else "  UGUALE"])
	print("piani senza niente di loro (dopo il primo): %d su %d" % [same, total])
	quit()


## Passi per vedere il 70% delle stanze, andando ogni volta alla più vicina, e poi alla scala.
func _tour(level: Object) -> int:
	var here: Vector2i = level.start
	var left: Array = level.rooms.filter(func(r: Rect2i) -> bool: return not r.has_point(here) and level.walk_distances(here).has(r.get_center()))
	var steps := 0
	for i in int(left.size() * 0.7):
		var walk: Dictionary = level.walk_distances(here)
		left.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return int(walk.get(a.get_center(), 9999)) < int(walk.get(b.get_center(), 9999)))
		var next: Vector2i = left.pop_front().get_center()
		steps += int(walk.get(next, 0))
		here = next
	return steps + int(level.walk_distances(here).get(level.stairs, 0))
