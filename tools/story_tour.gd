extends SceneTree
## La storia dall'inizio alla fine, senza giocare gli scontri: il giro del villaggio, poi per ogni
## dungeon le scene dei guardiani sul loro piano, il ritorno, le scene al villaggio e quelle delle
## missioni, fino al finale. Un'istantanea per battuta e un resoconto (storia.txt) con quello che non
## torna: chi parla senza essere in scena, fuori dallo schermo o dietro il foglio del dialogo, due
## personaggi uno sull'altro, scelte senza risposta. Serve un display, anche virtuale:
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/story_tour.gd -- /tmp/storia [opzioni]
## Opzioni: risposta=N (quale risposta dare alle scelte, da 0)  ramo=N (il ramo del Micelio di ogni eroe)
## squadra=ultimi (partono gli ultimi arrivati, non i primi)  solo=a,b (istantanee solo di questi dungeon;
## "inizio" per il giro del villaggio)  senza_missioni  lingua=en  muto (solo il resoconto)
## da=ID a=ID (solo questa parte della storia; quello che viene prima si dà per visto: così più copie
## in parallelo fanno prima, circa un minuto per quattro parti).

## Il livello con cui si finisce ogni dungeon, più o meno.
const LEVELS := {"lettiera": 6, "prato": 9, "ceppo": 13, "grotta": 15, "ruscello": 17, "orto": 20, "torbiera": 26,
		"radici": 29, "faggio": 33, "conca": 37, "lacci": 43}
## Sopra questa riga dello schermo si vede la scena, sotto c'è il foglio del dialogo.
const PAPER_TOP := 226.0

var out_dir := "/tmp/storia"
var args: PackedStringArray
var gs: Node
var log_lines: Array[String] = []
var problems := 0
var shots := 0
var chapter := "inizio"


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _run() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.set("autosave", false)
	Lang.use(_option("lingua", "it"))
	GameData.clear_cache()
	gs.call("new_game")
	var from := _option("da", "")
	if from == "":
		await _opening()
	gs.set("tour_done", true)
	for id in LEVELS:
		if id == from:
			from = ""
		chapter = id
		if not id in gs.call("available_dungeons"):
			_say("(%s è chiuso: si salta)" % id)
			continue
		if from != "":
			_skip(id)
			continue
		_choose_party()
		await _guardians(id)
		_grow(int(LEVELS[id]))
		gs.call("end_expedition", "completata")
		await _return_to_village()
		if id == _option("a", ""):
			break
	_say("Momenti mai visti: %s" % ", ".join(GameData.story()["momenti"].map(func(m: Dictionary) -> String: return m["id"]).filter(func(id: String) -> bool: return not gs.get("story_seen").has(id))))
	_say("Risposte: %s" % gs.get("choices"))
	_say("%d battute, %d cose che non tornano" % [shots, problems])
	var file := FileAccess.open(out_dir + "/storia.txt", FileAccess.WRITE)
	file.store_string("\n".join(log_lines) + "\n")
	quit()


## Il laghetto, il cancello e il giro con la guida.
func _opening() -> void:
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	await _until_talking(village)
	await _read(village, "accoglienza")
	var gate: Vector2i = village.get("gate_cells").keys()[0]
	village.set("cell", gate)
	village.get_node("Player").position = village.call("cell_center", gate)
	village.call("_place_trail")
	village.get_node("Player/Camera2D").reset_smoothing()
	village.get("scenes").call("tour")
	await _all_scenes(village, "giro")
	village.free()


## Un dungeon già passato: le sue scene e le sue missioni si danno per viste, le scelte per fatte.
func _skip(id: String) -> void:
	gs.call("start_expedition", 1234, id)
	for guardian in GameData.dungeons()[id].get("guardiani", []):
		gs.get("guardians_beaten")[guardian["nemico"]] = true
		gs.get("boss_scenes")[guardian["nemico"]] = true
		_answer(guardian.get("dialogo_dopo", []))
	_grow(int(LEVELS[id]))
	gs.call("end_expedition", "completata")
	gs.set("return_message", "")
	while true:
		for m in GameData.story()["momenti"]:
			if m["id"] in gs.get("story_pending"):
				_answer(m["battute"])
		gs.get("story_pending").clear()
		if _deliver_open().is_empty():
			break


func _answer(lines: Array) -> void:
	for line in lines:
		var id := Choices.asked(line)
		if id != "":
			var options: Array = Choices.options(id)
			gs.call("choose", id, options[mini(int(_option("risposta", "0")), options.size() - 1)]["id"])


func _choose_party() -> void:
	var ids: Array = gs.get("recruited").duplicate()
	ids.erase("amanita")
	if _option("squadra", "") == "ultimi":
		ids.reverse()
	gs.get("party").assign(["amanita"] + ids.slice(0, 2))


## Tutti gli eroi al livello `level`, coi punti Micelio sul ramo chiesto.
func _grow(level: int) -> void:
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in gs.get("recruited"):
		var progress: Dictionary = gs.call("hero_progress", id)
		progress["level"] = maxi(level, int(progress["level"]))
		var order: Array = []
		if _option("ramo", "") != "":
			var branch: Dictionary = Progression.branches(heroes[id])[int(_option("ramo", "0"))]
			order = branch["nodi"].map(func(n: Dictionary) -> String: return n["id"])
		Progression.auto_unlock(heroes[id], progress, order)


## Le scene di ogni guardiano del dungeon, prima e dopo lo scontro (che si dà per vinto).
func _guardians(id: String) -> void:
	gs.call("start_expedition", 1234, id)
	for guardian in GameData.dungeons()[id].get("guardiani", []):
		gs.set("floor_number", int(guardian["piano"]))
		var run: Node2D = load("res://scenes/dungeon_run.tscn").instantiate()
		root.add_child(run)
		await _wait(6)
		var found: Array = run.get("foes").enemies.filter(func(e: RefCounted) -> bool: return e.is_guardian())
		if found.is_empty():
			_problem("%s, piano %d: il guardiano non c'è" % [id, guardian["piano"]])
			run.free()
			continue
		var boss: RefCounted = found[0]
		_put_party_near(run, boss.cell)
		var scenes: Node = run.get("scenes")
		var name := "%s %s" % [id, guardian["nemico"]]
		run.call("_guardian_scene", boss)
		await _read(run, name + " prima")
		while run.get("talking"):
			await process_frame
		if scenes.call("fallen", boss):
			run.get("foes").enemies.erase(boss)
			run.call("_guardian_farewell")
			await _read(run, name + " dopo")
			while run.get("talking"):
				await process_frame
		run.free()
		gs.get("guardians_beaten")[guardian["nemico"]] = true


func _put_party_near(run: Node2D, target: Vector2i) -> void:
	var level: RefCounted = run.get("level")
	var field: RefCounted = run.get("field")
	var spots: Array = field.call("free_near", target, 5).filter(func(c: Vector2i) -> bool: return field.call("distance", c, target) >= 3)
	run.set("cell", spots[0])
	run.get_node("Player").position = run.call("cell_center", spots[0])
	run.get("trail").call("place", level, spots[0], run.get("followers").size())
	for i in run.get("followers").size():
		run.get("followers")[i].position = run.call("cell_center", run.get("trail").cells[i])
	run.get_node("Player/Camera2D").reset_smoothing()
	run.call("look_around")


## Le scene del ritorno, poi le missioni che a questo punto si possono avere: fatte e consegnate.
func _return_to_village() -> void:
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	await _all_scenes(village, "ritorno")
	while true:
		if _deliver_open().is_empty():
			break
		village.call("_refresh_npcs")
		village.get("scenes").call("tell_pending")
		await _all_scenes(village, "missioni")
	village.free()


## Fa e consegna le missioni aperte. Restituisce quali ([] se non ce ne sono più).
func _deliver_open() -> Array:
	if "senza_missioni" in args:
		return []
	var state: Dictionary = gs.get("missions")
	var open := Missions.all().filter(func(m: Dictionary) -> bool: return Missions.is_available(m, state, gs.get("completed")) and _doable(m))
	for m in open:
		state[m["id"]] = {"stato": Missions.DONE, "conta": 0}
		gs.call("deliver_mission", m["id"])
		_say("  [missione consegnata: %s]" % m["titolo"])
	return open


## Vero se la missione si può fare nei dungeon già finiti.
func _doable(m: Dictionary) -> bool:
	if m.has("dungeon"):
		return gs.get("completed").has(m["dungeon"])
	for id in gs.get("completed"):
		if GameData.dungeons()[id].get("nemici", {}).has(m["bersaglio"]):
			return true
	return false


## Legge tutte le scene in attesa, finale compreso.
func _all_scenes(village: Node2D, name: String) -> void:
	while await _until_talking(village):
		var lines: Array = village.get("dialogue").lines
		var title := name
		for m in GameData.story()["momenti"]:
			if m["battute"] == lines:
				title = m["id"]
		await _read(village, title)
		await _wait(3)
		await _ending(village)


## Aspetta che qualcuno parli. Falso se non c'è più niente da raccontare.
func _until_talking(village: Node2D) -> bool:
	var still := 0
	Engine.time_scale = 5.0  # chi cammina arriva prima
	while still < 12:
		await process_frame
		if village.get("dialogue").visible:
			Engine.time_scale = 1.0
			village.get_node("Player/Camera2D").reset_smoothing()
			return true
		var busy: bool = village.get("moving") or not gs.get("story_pending").is_empty() or not village.get("scenes").away.is_empty() or not gs.get("tour_done")
		still = 0 if busy else still + 1
	Engine.time_scale = 1.0
	return false


func _ending(village: Node2D) -> void:
	for node in village.get_node("Hud").get_children():
		if node.get_script() == null or not node.has_method("advance"):
			continue
		_say("== finale")
		for k in GameData.story()["finale"].size() + 1:
			node.set("_page", k)
			node.set("_page_time", 3.0)
			node.set("_veil", 0.0)
			await _wait(3)
			_shoot("finale %d" % k)
			if k < GameData.story()["finale"].size():
				_say("  %s" % node.call("page_text", GameData.story()["finale"][k]))
		while is_instance_valid(node) and not node.is_queued_for_deletion():
			node.call("advance")
			await process_frame


## Legge il dialogo aperto fino in fondo, una battuta alla volta.
func _read(scene: Node2D, name: String) -> void:
	var dialogue: Control = scene.get("dialogue")
	for i in 600:
		if dialogue.visible:
			break
		await process_frame
	_say("== %s" % name)
	while dialogue.visible:
		await _wait(4)
		var before := Vector2.INF
		while before != scene.get("camera").offset:  # la telecamera arriva dove deve
			before = scene.get("camera").offset
			await _wait(2)
		dialogue.set("_typed", 9999.0)
		dialogue.set("_line_time", 0.6)
		await _wait(2)
		var who := String(dialogue.call("speaker"))
		var choice := String(dialogue.call("choosing"))
		if choice != "":
			var options: Array = Choices.options(choice)
			dialogue.set("_pick", mini(int(_option("risposta", "0")), options.size() - 1))
			await _wait(1)
			_say("  %d %s sceglie: %s" % [dialogue.index, who, options[dialogue.get("_pick")]["testo"]])
		else:
			_say("  %d %s <%s> %s" % [dialogue.index, who, dialogue.call("expression"), dialogue.lines[dialogue.index][1]])
		_check_stage(scene, who)
		_shoot("%s %02d" % [name, dialogue.index])
		dialogue.call("next")


## Chi parla si deve vedere: in scena, dentro lo schermo e sopra il foglio; e nessuno sta sopra un altro.
func _check_stage(scene: Node2D, who: String) -> void:
	var at: Vector2 = scene.get("scenes").call("speaker_position", who) if scene.get("scenes").has_method("speaker_position") else scene.get("scenes").call("_speaker_position")
	if scene.get("scenes").has_method("looking_away") and scene.get("scenes").call("looking_away"):
		return  # la telecamera sta guardando un'altra cosa
	if at == Vector2.INF:
		_problem("%s parla ma non è in scena" % who)
		return
	var on_screen := scene.get_viewport().get_canvas_transform() * at
	if on_screen.x < 8 or on_screen.x > 632 or on_screen.y < 4 or on_screen.y > PAPER_TOP:
		_problem("%s parla ma non si vede (%s)" % [who, on_screen.round()])
	var seen: Array[Node2D] = []
	for node in scene.find_children("*", "Node2D", true, false):
		if node.get("sheet") == null or not node.is_visible_in_tree() or node.modulate.a < 0.5:
			continue
		for other in seen:
			if other.global_position.distance_to(node.global_position) < 14.0:
				_problem("%s e %s uno sull'altro" % [node.get("sheet").resource_path.get_file(), other.get("sheet").resource_path.get_file()])
		seen.append(node)


func _problem(text: String) -> void:
	problems += 1
	_say("  !! " + text)


func _say(text: String) -> void:
	log_lines.append(text)


func _shoot(name: String) -> void:
	shots += 1
	var only := _option("solo", "")
	if "muto" in args or (only != "" and not chapter in only.split(",")):
		return
	root.get_viewport().get_texture().get_image().save_png("%s/%03d_%s.png" % [out_dir, shots, name.replace(" ", "_")])


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _option(name: String, default: String) -> String:
	for arg in args:
		if arg.begins_with(name + "="):
			return arg.substr(name.length() + 1)
	return default
