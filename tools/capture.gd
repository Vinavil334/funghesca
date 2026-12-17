extends SceneTree
## Registra un'anteprima della spedizione senza aprire l'editor: il funghetto cammina
## da solo fino alla scala e ogni fotogramma viene salvato come PNG.
## Serve un display (anche virtuale):
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/capture.gd -- /cartella/output 1234
## Opzioni dopo il seme: "villaggio" (giro del villaggio), "piano=N" (parti dal piano N),
## "livello=N" (eroi già al livello N, con i punti spesi), "completati=lettiera,ceppo" (dungeon già
## finiti: arrivano i compagni e la storia va avanti), "dungeon=ID" (spedizione in quel dungeon),
## "missioni=a,b" (missioni accettate), "consegnate=a,b" (missioni già consegnate),
## "esplora" (prima di camminare usa tutte le abilità di esplorazione, tasto F),
## "titolo" (schermata del titolo e nuova partita), "schermata" (scontri nella schermata di battaglia classica invece che sulla mappa).
## Poi: python3 tools/frames_to_gif.py /cartella/output anteprima.gif

var out_dir := "/tmp/funghesca_frames"
var seed_value := 1234
var frame_index := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		seed_value = int(args[1])
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Niente tipi DungeonRun qui: gli autoload (GameState, Palette) esistono solo dopo l'avvio,
	# quindi la scena va caricata a runtime e usata senza tipizzarla.
	_run()


func _run() -> void:
	if OS.get_cmdline_user_args().has("titolo"):
		await _run_title()
		return
	if OS.get_cmdline_user_args().has("villaggio"):
		await _run_village()
		return
	var game_state := root.get_node("GameState")
	game_state.set("autosave", false)
	game_state.call("new_game")
	_apply_options(game_state)
	# di base si combatte sulla mappa, come nel gioco; "schermata" apre la battaglia classica
	root.get_node("Options").set("battle_mode", 1 if "schermata" in OS.get_cmdline_user_args() else 0)
	game_state.start_expedition(seed_value, _option("dungeon", "lettiera"))
	game_state.set("floor_number", maxi(1, int(_option("piano", "1"))))
	var run: Node2D = load("res://scenes/dungeon_run.tscn").instantiate()
	run.set("autoplay_battles", true)
	root.add_child(run)
	for i in 8:
		await _capture()
	if "esplora" in OS.get_cmdline_user_args():
		# abilità di esplorazione: si aprono con F e si usano tutte, una dopo l'altra
		var panel: Control = run.get("field_panel")
		panel.call("open")
		for i in 20:
			await _capture()
		for k in panel.get("_options").size():
			panel.set("_index", k)
			panel.call("use", k)
			panel.queue_redraw()
			for i in 24:
				await _capture()
		panel.set("visible", false)
		run.get_node("Hud/Minimap").set("big", true)
		for i in 30:
			await _capture()
		run.get_node("Hud/Minimap").set("big", false)
	var path := _path_to_stairs(run.get("level"))
	var start_floor: int = game_state.floor_number
	var step := 0
	var guard := 0
	while step < path.size() and guard < 400:
		guard += 1
		run.call("try_step", path[step])
		while run.get("moving"):
			await _capture()
		if run.get("battle") != null:
			# la battaglia si gioca da sola: registriamo finché non si chiude
			while run.get("battle") != null:
				await _capture()
			path = _path_from(run.get("level"), run.get("cell"))
			step = 0
			continue
		step += 1
		if game_state.floor_number != start_floor:
			break
	for i in 4:
		await _capture()
	# zaino aperto, poi mappa grande
	run.get_node("Hud/InventoryPanel").call("open")
	for i in 30:
		await _capture()
	run.get_node("Hud/InventoryPanel").set("visible", false)
	run.get_node("Hud/Minimap").set("big", true)
	for i in 12:
		await _capture()
	print("fotogrammi: ", frame_index)
	quit()


## Giro del villaggio: Bottega, Anello delle fate, ingresso del dungeon.
func _run_village() -> void:
	var game_state := root.get_node("GameState")
	game_state.set("autosave", false)
	game_state.call("new_game")
	_apply_options(game_state)
	game_state.get("progress")["amanita"]["nutrienti"] = 3
	var village: Node2D = load("res://scenes/village.tscn").instantiate()
	root.add_child(village)
	for i in 20:
		await _capture()
	# la storia in attesa: si legge una battuta ogni mezzo secondo circa
	var dialogue: Control = village.get("dialogue")
	# la scena: chi arriva cammina, poi si parla (Invio ogni mezzo secondo circa)
	while dialogue.visible or village.get("moving"):
		for i in 26:
			await _capture()
		if dialogue.visible:
			dialogue.call("next")
		await process_frame
	for i in 30:
		await _capture()
	var panel: Control = village.get_node("Hud/VillagePanel")
	for target in ["micelio", "bottega", "anello", "partenza"]:
		var path := _village_path(village, target)
		for dir in path:
			village.call("_step", dir)
			while village.get("moving"):
				await _capture()
		for i in 12:
			await _capture()
		village.call("interact")  # Invio: si apre il luogo
		for i in 40:
			await _capture()
		if target == "anello":
			# colonna delle abilità: si scorre fino a una non ancora imparata
			panel.set("_column", 1)
			for row in 6:
				panel.set("_skill_index", row)
				panel.queue_redraw()
				for i in 10:
					await _capture()
		panel.set("visible", false)
	print("fotogrammi: ", frame_index)
	quit()


## Schermata del titolo, poi "Nuova partita" fino al villaggio (senza toccare il salvataggio vero).
func _run_title() -> void:
	root.get_node("GameState").set("autosave", false)
	var title: Control = load("res://scenes/title.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	for i in 90:
		await _capture()
	title.set("_index", 1 if title.get("_has_save") else 0)
	for i in 20:
		await _capture()
	title.set("_has_save", false)
	title.call("choose", "Nuova partita")
	for i in 30:
		await _capture()
	title.call("_new_game", 1)
	for i in 60:
		await _capture()
	print("fotogrammi: ", frame_index)
	quit()


func _option(name: String, default: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(name + "="):
			return arg.substr(name.length() + 1)
	return default


func _apply_options(game_state: Node) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("completati="):
			game_state.get("story_pending").clear()
			for id in arg.substr(11).split(","):
				game_state.set("dungeon_id", id)
				game_state.call("end_expedition", "completata")
			game_state.set("return_message", "")
			# si racconta solo l'ultimo momento
			var pending: Array = game_state.get("story_pending")
			while pending.size() > 1:
				pending.pop_front()
		elif arg.begins_with("missioni="):
			for id in arg.substr(9).split(","):
				Missions.accept(game_state.get("missions"), id)
		elif arg.begins_with("consegnate="):
			for id in arg.substr(11).split(","):
				Missions.accept(game_state.get("missions"), id)
				game_state.call("mission_found", id)
				game_state.call("deliver_mission", id)
			game_state.get("story_pending").clear()
		elif arg.begins_with("livello="):
			var level := int(arg.substr(8))
			var data: Dictionary = GameData.combatants()["heroes"]
			for id in game_state.call("party_ids"):
				var progress: Dictionary = game_state.call("hero_progress", id)
				progress["level"] = level
				progress["nutrienti"] = 0
				progress["bonus"] = {"vigore": level - 1, "forza": level - 1, "spora": level - 1}
				progress["equip"] = []
				progress["micelio"] = []
				Progression.auto_unlock(data[id], progress)
				Progression.auto_equip(data[id], progress, Progression.learned(data[id], progress))
			for id in game_state.get("recruited"):
				var progress: Dictionary = game_state.call("hero_progress", id)
				if int(progress["level"]) < level:
					progress["level"] = level
					progress["equip"] = []
					progress["micelio"] = []
					Progression.auto_unlock(data[id], progress)


func _village_path(village: Node2D, place: String) -> Array[Vector2i]:
	var places: Dictionary = village.get("places")
	var level: DungeonFloor = village.get("level")
	var blocked: Dictionary = village.get("blocked")
	var origin: Vector2i = village.get("cell")
	var came_from := {origin: origin}
	var queue: Array[Vector2i] = [origin]
	var goal := origin
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if places.get(c, "") == place:
			goal = c
			break
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if level.is_walkable(n) and not blocked.has(n) and not came_from.has(n):
				came_from[n] = c
				queue.append(n)
	var dirs: Array[Vector2i] = []
	var c := goal
	while c != origin:
		var prev: Vector2i = came_from[c]
		dirs.push_front(c - prev)
		c = prev
	return dirs


func _capture() -> void:
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%04d.png" % [out_dir, frame_index])
	frame_index += 1


## Percorso più breve fino alla scala, come lista di direzioni.
func _path_to_stairs(level: DungeonFloor) -> Array[Vector2i]:
	return _path_from(level, level.start)


func _path_from(level: DungeonFloor, origin: Vector2i) -> Array[Vector2i]:
	var came_from := {origin: origin}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == level.stairs:
			break
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if level.is_walkable(n) and not came_from.has(n):
				came_from[n] = c
				queue.append(n)
	var dirs: Array[Vector2i] = []
	var c := level.stairs
	while c != origin:
		var prev: Vector2i = came_from[c]
		dirs.push_front(c - prev)
		c = prev
	return dirs
