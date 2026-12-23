extends SceneTree
## Istantanee del gioco, una PNG per richiesta, per controllare a occhio schermate e pannelli senza
## registrare una partita intera (per quello c'è tools/capture.gd). Serve un display, anche virtuale:
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/screens.gd -- /tmp/schermate <cose> [opzioni]
## Cose: "villaggio" (attorno all'Anello), "villaggio=X,Y" (con la squadra su quella casella), i pannelli "bottega",
## "anello", "partenza", "micelio" (le missioni), "cantiere", "albero=N" (il Micelio dell'eroe N),
## "squadra", "diario=N" (pagina N), "finale", "piano=N" (il piano N di dungeon=ID).
## Opzioni: completati=a,b  livello=N  dungeon=ID  seme=N  migliorie (tutte costruite)  ora=0.25  lingua=en
## indice=N (voce scelta nei pannelli)  rivela (il piano tutto esplorato).

var out_dir := "/tmp/schermate"
var args: PackedStringArray


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _run() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.set("autosave", false)
	if _option("lingua", "") != "":
		Lang.use(_option("lingua", "it"))
		GameData.clear_cache()
	gs.call("new_game")
	gs.set("tour_done", true)
	_set_up(gs)
	for i in range(1, args.size()):
		var parts := args[i].split("=")
		var what := parts[0]
		var value := parts[1] if parts.size() > 1 else ""
		match what:
			"villaggio", "bottega", "anello", "partenza", "micelio", "cantiere", "albero", "squadra", "diario", "finale":
				await _village(gs, what, value)
			"piano":
				await _floor(gs, int(value))
	quit()


func _set_up(gs: Node) -> void:
	for id in _option("completati", "").split(",", false):
		gs.get("completed")[id] = true
	gs.call("check_story")
	gs.get("story_pending").clear()
	gs.call("check_story")
	gs.get("story_pending").clear()
	gs.set("ghiande", 500)
	gs.set("ambra", 20)
	gs.set("day_time", float(_option("ora", "0.25")))
	if "migliorie" in args:
		for u in Upgrades.all():
			gs.get("upgrades")[u["id"]] = true
	var level := int(_option("livello", "0"))
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in gs.get("recruited"):
		if level > 0:
			var progress: Dictionary = gs.call("hero_progress", id)
			progress["level"] = level
			progress["nutrienti"] = 3
			Progression.auto_unlock(heroes[id], progress)
			Progression.auto_equip(heroes[id], progress, Progression.learned(heroes[id], progress))


func _village(gs: Node, what: String, value: String) -> void:
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	await _wait(6)
	if what == "villaggio" and value != "":
		var at := value.split(",")
		village.set("cell", Vector2i(int(at[0]), int(at[1])))
		village.get_node("Player").position = village.call("cell_center", village.get("cell"))
		village.call("_place_trail")
		village.get_node("Player/Camera2D").reset_smoothing()
	var panel: Control = village.get_node("Hud/VillagePanel")
	match what:
		"bottega", "anello", "partenza", "micelio", "cantiere":
			panel.call("open", what)
			panel.set("_index", int(_option("indice", "0")))
			if what == "anello":
				panel.set("_index", 0)
				panel.set("_hero_index", int(_option("indice", "0")))
				panel.set("_column", 1)
		"albero":
			panel.call("open", "anello")
			panel.get("_micelio").call("open", int(value))
		"squadra":
			village.get("party_panel").call("open")
		"diario":
			var journal: Control = load("res://scripts/ui/journal_panel.gd").new()
			village.get_node("Hud").add_child(journal)
			journal.call("open", int(value))
			journal.set("_index", int(_option("indice", "0")))
		"finale":
			var ending: Control = load("res://scripts/ui/ending_screen.gd").new()
			village.get_node("Hud").add_child(ending)
			await _wait(50)
			for k in 6:
				ending.set("_page", k)
				ending.set("_page_time", 3.0)
				ending.set("_veil", 0.0)
				await _wait(3)
				_save("finale_%d" % k)
			village.free()
			return
	await _wait(20)
	_save((what + "_" + value.replace(",", "_")).trim_suffix("_"))
	village.free()


func _floor(gs: Node, number: int) -> void:
	gs.call("start_expedition", int(_option("seme", "1234")), _option("dungeon", "lettiera"))
	gs.set("floor_number", number)
	var run: Node2D = load("res://scenes/dungeon_run.tscn").instantiate()
	root.add_child(run)
	if "rivela" in args:
		run.get("level").explored.fill(1)
	await _wait(110)
	_save("%s_%d" % [_option("dungeon", "lettiera"), number])
	run.free()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _option(name: String, default: String) -> String:
	for arg in args:
		if arg.begins_with(name + "="):
			return arg.substr(name.length() + 1)
	return default
