extends SceneTree
## Istantanee del gioco, una PNG per richiesta, per controllare a occhio schermate e pannelli senza
## registrare una partita intera (per quello c'è tools/capture.gd). Serve un display, anche virtuale:
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/screens.gd -- /tmp/schermate <cose> [opzioni]
## Cose: "villaggio" (attorno all'Anello), "villaggio=X,Y" (con la squadra su quella casella),
## "saluto=ID" (l'abitante ID saluta la squadra di passaggio e poi le parla, dopo ritorno=ID:esito),
## "parla" (davanti a Nonna Morchella), "dialogo=N" (la battuta N di TALK; "scrivendo" la lascia a metà),
## in spedizione "fumetti", "avviso", "tasti", "menu", "mercante", "zaino", "pausa", "opzioni"; i pannelli "bottega",
## "anello", "partenza", "micelio" (le missioni), "cantiere", "albero=N" (il Micelio dell'eroe N),
## "scelta=ID" (la scena di quella scelta, sulla domanda e subito dopo aver risposto; indice=N la risposta),
## "squadra", "diario=N" (pagina N), "finale", "piano=N" (il piano N di dungeon=ID;
## con "luogo" davanti alla cosa del suo luogo, prima e dopo averla usata; con "guardiano=N" lo scontro
## col suo guardiano per N giri, un'istantanea a giro), "battaglia=ID,ID" (la schermata di battaglia
## classica in quei dungeon, o "battaglia=tutti"; con "boss" contro l'ultimo guardiano).
## Opzioni: completati=a,b  livello=N  dungeon=ID  seme=N  migliorie (tutte costruite)  ora=0.25  lingua=en  grande (testo grande)  eroi=a,b (la squadra)
## corpo (Nutrienti già spesi)  legami=N (nemici battuti insieme)  nodo=ID (scelto nell'albero; @eroe = un legame)
## guida (coi biglietti di Porcino che spiegano la crescita)  libero (nessun Nutriente né nodo ancora speso)
## ritorno=ID:ESITO (l'ultima spedizione: completata, fuga o sconfitta; ID:prima = completata la prima volta)
## scelte=ID:OPZIONE,... (risposte già date)  indice=N (voce scelta nei pannelli)  rivela (il piano tutto esplorato).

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
	UiFont.large = "grande" in args
	gs.call("new_game")
	gs.set("tour_done", true)
	_set_up(gs)
	for i in range(1, args.size()):
		var parts := args[i].split("=")
		var what := parts[0]
		var value := parts[1] if parts.size() > 1 else ""
		match what:
			"villaggio", "parla", "bottega", "anello", "partenza", "micelio", "cantiere", "albero", "squadra", "diario", "finale":
				await _village(gs, what, value)
			"saluto":
				await _greeting(gs, value)
			"scelta":
				await _choice(gs, value)
			"dialogo":
				await _village_talk(gs, value)
			"fumetti", "avviso", "tasti", "menu", "mercante", "zaino", "pausa", "opzioni":
				await _floor_talk(gs, what, value)
			"piano":
				await _floor(gs, int(value))
			"battaglia":
				await _classic_battle(gs, value)
	quit()


func _set_up(gs: Node) -> void:
	for id in _option("completati", "").split(",", false):
		gs.get("completed")[id] = true
	gs.call("check_story")
	gs.get("story_pending").clear()
	gs.call("check_story")
	gs.get("story_pending").clear()
	for answer in _option("scelte", "").split(",", false):
		gs.get("choices")[answer.split(":")[0]] = answer.split(":")[1]
	gs.set("ghiande", 500)
	if not "guida" in args:  # senza i biglietti di Porcino nei pannelli
		for step in GameData.tutorial()["passi"]:
			gs.get("tutorial_seen")[step["id"]] = true
	if "incontrati" in args:  # il bestiario pieno
		for id in GameData.combatants()["enemies"]:
			gs.get("bestiary")[id] = {"visti": 3, "sconfitti": 2, "vinti": 2}
	for m in _option("missioni", "").split(",", false):
		gs.get("missions")[m] = {"stato": "attiva", "conta": 0}
	gs.set("ambra", 20)
	gs.set("day_time", float(_option("ora", "0.25")))
	if "migliorie" in args:
		for u in Upgrades.all():
			gs.get("upgrades")[u["id"]] = true
	for pair in GameData.bonds():
		if not String(pair).begins_with("_") and _option("legami", "") != "":
			gs.get("bonds")[pair] = int(_option("legami", "0")) / (1 + String(pair).length() % 4)
	if _option("eroi", "") != "":
		var chosen := _option("eroi", "").split(",")
		for id in chosen:
			if not id in gs.get("recruited"):
				gs.get("recruited").append(id)
		gs.get("party").assign(chosen)
	var level := int(_option("livello", "0"))
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in gs.get("recruited"):
		if level > 0:
			var progress: Dictionary = gs.call("hero_progress", id)
			progress["level"] = level
			progress["nutrienti"] = (level - 1) * Progression.NUTRIENTI_PER_LEVEL if "corpo" in args else 3
			# corpo: Nutrienti già spesi, quasi tutti su Cappello e Gambo
			var turn := 0
			while "corpo" in args and int(progress["nutrienti"]) > 6 and turn < 200:
				Progression.spend_point(progress, ["spora", "forza", "vigore", "cappello", "forza", "ifa"][turn % 6])
				turn += 1
			if "libero" in args:
				continue
			Progression.auto_unlock(heroes[id], progress)
			Progression.auto_equip(heroes[id], progress, Progression.learned(heroes[id], progress))


## La scena del villaggio con la scelta `id`: la domanda, poi le battute che seguono la risposta.
func _choice(gs: Node, id: String) -> void:
	for m in GameData.story()["momenti"]:
		if m["battute"].any(func(line: Array) -> bool: return Choices.asked(line) == id):
			gs.get("story_pending").assign([m["id"]])
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	await _wait(6)
	var dialogue: Control = village.get("dialogue")
	while village.get("moving") or not dialogue.visible:
		await process_frame
	while dialogue.call("choosing") == "":
		dialogue.call("next")
	dialogue.set("_pick", int(_option("indice", "0")))
	await _wait(60)
	_save("scelta_%s" % id)
	dialogue.call("next")
	var k := 0
	while dialogue.visible and k < 3:
		await _wait(60)
		dialogue.call("next")
		await _wait(2)
		_save("scelta_%s_dopo%d" % [id, k])
		dialogue.call("next")
		k += 1
	village.free()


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
	if what == "parla":  # davanti a Nonna Morchella, col foglietto del nome
		for c in village.get("npcs"):
			if village.get("npcs")[c] == "morchella":
				village.set("cell", c + Vector2i.DOWN)
		village.get_node("Player").position = village.call("cell_center", village.get("cell"))
		village.get_node("Player").call("face", Vector2i.UP)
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
			if _option("nodo", "") != "":
				panel.get("_micelio").set("_at", _option("nodo", ""))
				panel.get("_micelio").call("queue_redraw")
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
	if "luogo" in args:
		await _at_place(run, "%s_%d" % [_option("dungeon", "lettiera"), number])
	elif _option("guardiano", "") != "":
		await _at_guardian(run, _option("dungeon", "lettiera"), int(_option("guardiano", "6")))
	else:
		await _wait(110)
		_save("%s_%d" % [_option("dungeon", "lettiera"), number])
	run.free()


## La schermata di battaglia classica, col menu del primo eroe aperto, nei dungeon chiesti.
func _classic_battle(gs: Node, value: String) -> void:
	for id in (GameData.dungeon_ids() if value == "tutti" else Array(value.split(","))):
		if Endless.is_endless(GameData.dungeons()[id]):
			continue
		gs.call("start_expedition", int(_option("seme", "1234")), id)
		var dungeon: Dictionary = gs.call("current_dungeon")
		var kinds: Array = dungeon["nemici"].keys().slice(0, 3)
		if "boss" in args:
			var guardian: Dictionary = dungeon["guardiani"].back()
			kinds = [guardian["nemico"]] + guardian.get("scorta", [])
		var state := BattleState.with_party(gs.call("build_party"), kinds, 1, 1)
		var battle: Control = load("res://scenes/battle.tscn").instantiate()
		battle.call("setup", state, String(dungeon["aspetto"]["terreno"]))
		root.add_child(battle)
		var frames := 0
		while battle.get("mode") != "root" and frames < 1200:
			frames += 1
			await process_frame
		await _wait(20)
		_save("battaglia_" + id)
		battle.free()


## Davanti a una cosa del luogo del piano (FloorPlace), senza nemici attorno: un'istantanea prima e
## una dopo averla usata camminandoci addosso (due volte, se si urta).
func _at_place(run: Node2D, name: String) -> void:
	var place: RefCounted = run.get("place")
	var level: RefCounted = run.get("level")
	run.get("foes").enemies.clear()
	run.get("field").call("sync_enemies", [] as Array[FloorEnemies.MapEnemy])
	var dir := Vector2i.RIGHT
	var target: Vector2i = level.start + dir
	if not place.things.is_empty() or not place.ice.is_empty():
		target = (place.things if not place.things.is_empty() else place.ice).keys()[0]
	for d in DungeonFloor.DIRECTIONS:
		if level.call("is_walkable", target - d) and not place.ice.has(target - d) and not place.things.has(target - d):
			dir = d
	run.set("cell", target - dir)
	run.get_node("Player").position = run.call("cell_center", target - dir)
	run.get("trail").call("place", level, target - dir, run.get("followers").size())
	for i in run.get("followers").size():
		run.get("followers")[i].position = run.call("cell_center", run.get("trail").cells[i])
	for h in run.get("field").heroes:
		var at := run.get("followers").find(run.get("field_view").avatars[h]) as int
		run.get("field").call("place", h, target - dir if at < 0 else run.get("trail").cells[at])
	run.get_node("Player/Camera2D").reset_smoothing()
	run.call("look_around")
	await _wait(40)
	_save(name + "_prima")
	for k in 2 if place.call("is_blocking", target) else 1:
		run.call("try_step", dir)
		await _wait(100)
		_save(name + "_dopo%d" % (k + 1))


## La squadra davanti al guardiano del piano, che combatte da sola: un'istantanea dopo ogni giro.
func _at_guardian(run: Node2D, name: String, rounds: int) -> void:
	run.set("autoplay_battles", true)
	var level: RefCounted = run.get("level")
	var field: RefCounted = run.get("field")
	var foes: RefCounted = run.get("foes")
	var boss: RefCounted = foes.enemies.filter(func(e: RefCounted) -> bool: return e.is_guardian())[0]
	foes.enemies.assign([boss])
	field.call("sync_enemies", foes.enemies)
	var spots: Array = field.call("free_near", boss.cell, 5).filter(func(c: Vector2i) -> bool: return field.call("distance", c, boss.cell) >= 2)
	run.set("cell", spots[0])
	run.get_node("Player").position = run.call("cell_center", spots[0])
	run.get("trail").call("place", level, spots[0], run.get("followers").size())
	for i in run.get("followers").size():
		run.get("followers")[i].position = run.call("cell_center", run.get("trail").cells[i])
	for h in field.heroes:
		var at := run.get("followers").find(run.get("field_view").avatars[h]) as int
		field.call("place", h, spots[0] if at < 0 else run.get("trail").cells[at])
	run.get_node("Player/Camera2D").reset_smoothing()
	run.call("look_around")
	for k in rounds:
		var leader: RefCounted = run.call("_field_leader")
		var move: Dictionary = FieldAI.best_move(field, leader) if field.call("hot") else {}
		if move.has("action"):
			await run.call("_field_act", move["action"], move["center"])
		elif move.has("step"):
			await run.call("try_step", move["step"] - run.get("cell"))
		else:
			await run.call("_field_act", "passa", run.get("cell"))
		await _wait(12)
		_save("%s_giro%02d" % [name, k + 1])
		if not run.call("_field_party_standing") or not boss in foes.enemies:
			break


## Le battute di prova dei dialoghi: una per espressione, corte e lunghe.
const TALK := [["Nonna Morchella", "Eccoti, cappellino. Il bosco parla piano, stamattina."],
		["Nonna Morchella", "È quello che facciamo noi da sempre. Tu le dai da bere, lei ti dà un po' di sole. Si chiama Micelio. Armilla l'ha imparato per ultima, e ne aveva più bisogno di tutti.", "preoccupato"],
		["Amanita", "Allora andiamo! Porcino, hai preso le ghiande?", "felice"],
		["Porcino", "Una.", "arrabbiato"]]


## Un abitante che saluta la squadra (col fumetto, e la risposta dell'eroe se c'è) e poi le parla.
func _greeting(gs: Node, who: String) -> void:
	var trip := _option("ritorno", "lettiera:completata").split(":")
	var first := trip[1] == "prima"
	gs.set("last_trip", VillageNews.new_trip(trip[0], "completata" if first else trip[1], 3, first, int(_option("seme", "1234"))))
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	await _wait(6)
	var npcs: Dictionary = village.get("npcs")
	var at: Vector2i = npcs.find_key(who)
	var level: RefCounted = village.get("level")
	for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if level.call("is_walkable", at + d) and not village.get("blocked").has(at + d):
			village.set("cell", at + d)
			village.get_node("Player").position = village.call("cell_center", at + d)
			village.get_node("Player").call("face", -d)
			break
	village.call("_place_trail")
	for i in village.get("followers").size():
		village.get("followers")[i].position = village.call("cell_center", village.get("trail").cells[i])
	village.get_node("Player/Camera2D").reset_smoothing()
	village.call("_greet_passing")
	await _wait(70)
	_save("saluto_%s" % who)
	await create_timer(3.2).timeout
	_save("saluto_%s_risposta" % who)
	village.get("bubbles").call("clear")
	village.call("talk", who)
	await create_timer(4.0).timeout
	_save("saluto_%s_parla" % who)
	village.free()


## Un dialogo al villaggio davanti a Nonna Morchella: "dialogo" (la prima battuta di prova) o
## "dialogo=N" (la battuta N di TALK).
func _village_talk(gs: Node, value: String) -> void:
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	await _wait(6)
	var scenes: Node = village.get("scenes")
	var staged: Array = scenes.call("stand_by_morchella")
	village.get_node("Player").position = village.call("cell_center", staged[0])
	village.get_node("Player").call("face", Vector2i.UP)
	village.get("trail").cells.assign(staged.slice(1))
	var followers: Array = village.get("followers")
	for i in mini(followers.size(), staged.size() - 1):
		followers[i].position = village.call("cell_center", staged[i + 1])
		followers[i].call("face", Vector2i.UP)
	village.get_node("Player/Camera2D").reset_smoothing()
	if value != "nomi":
		var line: Array = TALK[clampi(int(value), 0, TALK.size() - 1)].duplicate()
		line[1] = Lang.t(line[1])
		village.get("dialogue").call("play", [line, line])
		if not "scrivendo" in args:
			village.get("dialogue").set("_typed", 9999.0)
	await _wait(25)
	_save("dialogo_" + value)
	village.free()


## Le scritte in spedizione: "fumetti" (due eroi che parlano), "avviso" (messaggio in basso),
## "tasti" (il bigliettino del primo piano guidato).
func _floor_talk(gs: Node, what: String, value: String) -> void:
	gs.call("start_expedition", int(_option("seme", "1234")), _option("dungeon", "lettiera"))
	gs.set("floor_number", 2)
	var run: Node2D = load("res://scenes/dungeon_run.tscn").instantiate()
	root.add_child(run)
	await _wait(100)
	var talk: Node = run.get("talk")
	var bubbles: Node2D = talk.get("bubbles")
	bubbles.call("clear")
	match what:
		"fumetti":
			bubbles.call("say", "Sono foglie secche. Fanno rumore anche se le guardi.", run.get("player"))
		"avviso":
			run.get_node("Hud/Toast").call("show_message", Lang.t("Hai trovato %d ghiande.") % 12 if value == "" else value)
		"tasti":
			talk.get("note").call("show_keys", [["@su", "muoviti"], ["Invio", "azioni"], ["", "poi Oggetti"]])
		"menu":
			run.get("field_view").call("open_menu")
		"zaino":
			run.get("inventory_panel").call("open")
		"pausa":
			run.get("pause_menu").call("open")
		"opzioni":
			var options: Control = load("res://scripts/ui/options_panel.gd").new()
			run.get_node("Hud").add_child(options)
			options.call("open")
			options.set("_index", int(_option("indice", "0")))
		"mercante":
			var bag: Control = load("res://scripts/ui/merchant_panel.gd").new()
			run.get_node("Hud").add_child(bag)
			var events: RefCounted = run.get("events")
			events.set("stock", {"rugiada": {"prezzo": 18, "quanti": 2}, "muschio_morbido": {"prezzo": 14, "quanti": 1}})
			bag.call("open", events)
	await _wait(70 if what != "avviso" else 20)
	_save(what)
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
