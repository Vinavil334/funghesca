class_name Village
extends Node2D
## Il villaggio: zona sicura disegnata a mano (data/village.json). Si cammina come nel dungeon,
## con il compagno che segue. Una piazza con l'Anello delle fate al centro, due vie con case e
## botteghe e i vicoli che le uniscono. Nonna Morchella racconta la storia e gli abitanti
## (data/abitanti.json) dicono la loro. Si interagisce con Invio (o Spazio, o E) guardando
## qualcuno o un edificio, o stando su una casella speciale (porta, Anello, ingresso).
## Frecce o WASD per muoversi (Maiusc per correre), I per lo zaino, Tab per la squadra.

const TILE := FloorView.TILE
const DUNGEON_SCENE := "res://scenes/dungeon_run.tscn"

@onready var floor_view: FloorView = $FloorView
@onready var village_layer: VillageLayer = $VillageLayer
@onready var player: PlayerAvatar = $Player
@onready var partner: PlayerAvatar = $Partner
@onready var camera: Camera2D = $Player/Camera2D
@onready var title_label: Label = $Hud/Title
@onready var toast: Toast = $Hud/Toast
@onready var inventory_panel: InventoryPanel = $Hud/InventoryPanel
@onready var panel: VillagePanel = $Hud/VillagePanel

var level: DungeonFloor
## Caselle occupate dagli edifici: non si attraversano.
var blocked := {}
## Quante caselle copre il disegno dell'Anello delle fate attorno al centro.
const RING_REACH := 2
## Passo di chi cammina da solo nelle scene (la guida, gli ospiti) e della squadra durante il giro:
## la stessa velocità, così la squadra segue la guida senza restare indietro.
const SCENE_STEP := 0.2
## Un abitante chiamato in una scena (o che torna a casa) si vede camminare al massimo per tante
## caselle: di più sarebbe fuori dallo schermo.
const NEAR_STEPS := 9
## Caselle speciali: casella -> "bottega", "anello", "partenza".
var places := {}
var building_cells := {}
## Caselle degli edifici che si aprono guardandoli: casella -> luogo (come `places`).
var building_places := {}
## Sentieri e piazza: casella -> ":" o "+".
var ground := {}
## Staccionate, orti e acqua: casella -> "f", "g" o "w" (non si attraversano, li disegna VillageLayer).
var decor := {}
## Dove comincia una partita nuova (al laghetto) e il cancello dove comincia il giro del villaggio.
var intro_cell := Vector2i(-1, -1)
var gate_cells := {}
var cell := Vector2i.ZERO
var trail := FollowerTrail.new()
var followers: Array[PlayerAvatar] = []
var moving := false
## Chi sta dove: casella -> "morchella" o id di un abitante.
var npcs := {}
## Gli abitanti lontani dal loro posto per una scena: id -> casella dove tornano.
var _away := {}
var _panel_was_open := false
var dialogue: DialoguePanel
var pause_menu: PauseMenu
## La scena in corso: chi è di passaggio e dopo quale battuta se ne va.
var _scene_walkers := {}
var _scene_leaving := {}
var party_panel: PartyPanel


func _ready() -> void:
	RenderingServer.set_default_clear_color(Palette.MUSCHIO_PROFONDO)
	GameState.ensure_started()
	_build()
	var season := GameState.season()
	floor_view.use_village_look(season == "inverno")
	floor_view.show_floor(level)
	var all: Array[Vector2i] = []
	for y in level.height:
		for x in level.width:
			all.append(Vector2i(x, y))
	floor_view.set_visible_cells(all)
	village_layer.map_size = Vector2(level.width, level.height) * TILE
	village_layer.decor = decor
	village_layer.season = season
	village_layer.sprout_stage = GameState.sprout_stage()
	village_layer.meadow = _open_meadow()
	village_layer.setup(building_cells, places, npcs, ground)
	var staged: Array[Vector2i] = []
	if not GameState.tour_done and intro_cell.x >= 0:
		cell = intro_cell
		player.face(Vector2i.RIGHT)
	elif not GameState.story_pending.is_empty():
		staged = _stand_by_morchella()
	player.position = _center(cell)
	followers = DungeonRun.make_followers(self, partner)
	_place_trail()
	if staged.size() > followers.size():
		trail.cells.assign(staged.slice(1, followers.size() + 1))
	for i in followers.size():
		followers[i].position = _center(trail.cells[i])
		if not staged.is_empty():
			followers[i].face(Vector2i.UP)
	camera.limit_right = level.width * TILE
	camera.limit_bottom = level.height * TILE
	camera.reset_smoothing()
	inventory_panel.in_village = true
	panel.depart_requested.connect(_depart)
	panel.party_changed.connect(_refresh_followers)
	panel.upgrade_built.connect(_on_upgrade_built)
	dialogue = DialoguePanel.new()
	$Hud.add_child(dialogue)
	dialogue.line_started.connect(_on_scene_line)
	party_panel = PartyPanel.new()
	$Hud.add_child(party_panel)
	pause_menu = PauseMenu.new()
	$Hud.add_child(pause_menu)
	for l in [title_label]:
		l.add_theme_color_override("font_color", Palette.AVENA)
		l.add_theme_color_override("font_outline_color", Palette.PRUGNA_NOTTE)
	_update_title()
	if GameState.return_message != "":
		toast.show_message(GameState.return_message)
		GameState.return_message = ""
	GameState.save_game()
	if not GameState.tour_done and intro_cell.x >= 0:
		_intro()
	else:
		_tell_pending_story()


## Chiudendo la finestra dal villaggio la partita si salva.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_game()


## Caselle dove nelle scene non si mette nessuno: sopra l'Anello delle fate (il disegno è largo
## cinque caselle) e sulla casella sopra un abitante, dove c'è il suo cartello.
func _scene_clutter() -> Dictionary:
	var result := {}
	if building_cells.has("anello"):
		var ring: Vector2i = building_cells["anello"]
		for dy in range(-RING_REACH, RING_REACH + 1):
			for dx in range(-RING_REACH, RING_REACH + 1):
				result[ring + Vector2i(dx, dy)] = true
	for c: Vector2i in npcs:
		result[c + Vector2i.UP] = true
	# il cartello "Spedizioni" sta sulla fila sopra la tana
	if building_cells.has("ingresso"):
		var den: Vector2i = building_cells["ingresso"]
		for dx in range(-1, 3):
			result[den + Vector2i(dx, -1)] = true
	return result


## Mette i compagni dietro al capo, lontano dall'Anello e dai cartelli se si può.
func _place_trail(extra: Dictionary = {}) -> void:
	var avoid := blocked.merged(extra)
	trail.place(level, cell, followers.size(), avoid.merged(_scene_clutter()))
	if cell in trail.cells:
		trail.place(level, cell, followers.size(), avoid)


## Con una storia da raccontare si comincia davanti a Nonna Morchella, di schiena verso lo schermo:
## si guarda la scena come da dietro la squadra. Restituisce le caselle della squadra (capo per primo).
func _stand_by_morchella() -> Array[Vector2i]:
	var stage := _stage_cells(_morchella_cell(), 1 + _party_size(), 0, true)
	if stage.is_empty():
		return []
	cell = stage["party"][0]
	player.face(Vector2i.UP)
	return stage["party"]


func _morchella_cell() -> Vector2i:
	for c: Vector2i in npcs:
		if npcs[c] == "morchella":
			return c
	return cell


func _party_size() -> int:
	return maxi(0, GameState.party_ids().size() - 1)


## Le caselle di una scena davanti a `anchor` (chi parla): gli altri accanto a lui sulla sua fila,
## girati verso lo schermo; la squadra due file più giù, fianco a fianco e di schiena.
## Niente caselle sull'Anello, sotto i cartelli o occupate. Vuoto se non c'è posto.
func _stage_cells(anchor: Vector2i, party_count: int, others_count: int, anchor_taken: bool) -> Dictionary:
	var clutter := _scene_clutter()
	var used := {}
	var free := func(c: Vector2i) -> bool:
		return level.is_walkable(c) and not blocked.has(c) and not clutter.has(c) and not npcs.has(c) and not used.has(c)
	var offsets := [0, -1, 1, -2, 2, -3, 3, -4, 4]
	var party: Array[Vector2i] = []
	for dx in offsets:
		var c := anchor + Vector2i(dx, 2)
		if party.size() < party_count and free.call(c):
			party.append(c)
			used[c] = true
	if party.size() < party_count:
		return {}
	var others: Array[Vector2i] = []
	for dx in offsets:
		if dx == 0 and anchor_taken:
			continue
		var c := anchor + Vector2i(dx, 0)
		if others.size() < others_count and (free.call(c) or (dx == 0 and not used.has(c))):
			others.append(c)
			used[c] = true
	if others.size() < others_count:
		return {}
	# la squadra si dispone da sinistra a destra con il capo al centro
	return {"party": party, "others": others}


## La squadra cammina fino a `target` (i compagni in fila), poi ognuno va al suo posto della scena
## e tutti si girano di schiena.
func _party_to(stage: Array[Vector2i]) -> void:
	await _party_walk(_path_to(cell, stage[0]))
	var visible: Array[PlayerAvatar] = []
	for f in followers:
		if f.visible:
			visible.append(f)
	for i in visible.size():
		if i + 1 < stage.size():
			_walk(visible[i], _path_to(Vector2i((visible[i].position / TILE).floor()), stage[i + 1]))
	while visible.any(func(f: PlayerAvatar) -> bool: return f.has_meta("walking")):
		await get_tree().process_frame
	if stage.size() > followers.size():
		trail.cells.assign(stage.slice(1, followers.size() + 1))
	player.face(Vector2i.UP)
	for f in followers:
		f.face(Vector2i.UP)


## La squadra percorre `path` come se la guidasse il giocatore, con i compagni in fila.
func _party_walk(path: Array[Vector2i]) -> void:
	for c in path:
		var d := c - cell
		player.face(Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y)))
		var previous := cell
		cell = c
		var before := trail.cells.duplicate()
		trail.advance(previous, cell)
		player.set_walking(true)
		var tween := create_tween().set_parallel()
		tween.tween_property(player, "position", _center(cell), SCENE_STEP)
		DungeonRun.walk_followers(followers, before, trail.cells, cell, tween, _center)
		await tween.finished
	player.set_walking(false)
	for f in followers:
		f.set_walking(false)


# ------------------------------------------------------------------ inizio e giro del villaggio

## Partita nuova: si comincia al laghetto, fuori dal villaggio, con una battuta per partire.
func _intro() -> void:
	await get_tree().create_timer(0.6).timeout
	dialogue.play(GameData.village()["giro"].get("accoglienza", []))


## Al cancello, la prima volta: la guida (un abitante) viene incontro e mostra gli edifici importanti,
## poi lascia la squadra da Nonna Morchella, che racconta l'inizio della storia.
func _tour() -> void:
	GameState.tour_done = true
	moving = true
	var tour: Dictionary = GameData.village()["giro"]
	var guide_id := String(tour["guida"])
	var post := Vector2i(-1, -1)
	for c: Vector2i in npcs:
		if npcs[c] == guide_id:
			post = c
	if post.x < 0:
		moving = false
		_tell_pending_story()
		return
	# la guida lascia il suo posto e cammina
	npcs.erase(post)
	blocked.erase(post)
	village_layer.npcs = npcs
	var guide := _spawn_walker(String(GameData.villagers()[guide_id]["sprite"]))
	guide.position = _center(post)
	_scene_walkers = {guide_id: guide}
	# incontro al cancello: la guida due caselle sopra, la squadra sotto di schiena
	var meet := _stage_cells(cell + Vector2i(0, -2), 1 + _party_size(), 1, false)
	if not meet.is_empty():
		await _walk(guide, _path_to(post, meet["others"][0]))
		await _party_to(meet["party"])
	guide.face(Vector2i.DOWN)
	await _say_scene(tour.get("cancello", []))
	for stop in tour["tappe"]:
		var anchor := _stop_anchor(String(stop["posto"]))
		var taken := String(stop["posto"]) == "anello"
		var stage := _stage_cells(anchor, 1 + _party_size(), 1, taken)
		if stage.is_empty():
			continue
		var guide_cell := Vector2i((guide.position / TILE).floor())
		_walk(guide, _path_to(guide_cell, stage["others"][0]))
		# la squadra parte un paio di passi dopo, dietro alla guida e alla stessa velocità
		await get_tree().create_timer(SCENE_STEP * 2.0).timeout
		await _party_to(stage["party"])
		while guide.has_meta("walking"):
			await get_tree().process_frame
		guide.face(Vector2i.DOWN)
		await _say_scene(stop["battute"])
	# la guida torna al suo posto
	_scene_walkers = {}
	await _walk(guide, _path_to(Vector2i((guide.position / TILE).floor()), post))
	guide.queue_free()
	npcs[post] = guide_id
	blocked[post] = true
	village_layer.npcs = npcs
	moving = false
	GameState.save_game()
	_tell_pending_story()


## Dove si ferma la guida per mostrare un posto: davanti alla porta o accanto a Nonna Morchella.
func _stop_anchor(place: String) -> Vector2i:
	if place == "anello":
		return _morchella_cell()
	var best := Vector2i(-1, -1)
	for c: Vector2i in places:
		if places[c] == place and (best.x < 0 or c.x < best.x):
			best = c
	if place == "partenza":
		# l'ingresso sta in fondo alla mappa: la guida si mette sopra, la squadra sulla soglia
		return best + Vector2i(0, -3)
	return best


func _say_scene(lines: Array) -> void:
	if lines.is_empty():
		return
	moving = false
	dialogue.play(lines)
	await dialogue.finished
	moving = true


## Costruisce la griglia dal disegno in data/village.json.
func _build() -> void:
	var data := GameData.village()
	var rows: Array = data["layout"]
	level = DungeonFloor.new(String(rows[0]).length(), rows.size())
	var ground_rows: Array = data.get("terreno", [])
	for y in ground_rows.size():
		for x in String(ground_rows[y]).length():
			var g := String(ground_rows[y])[x]
			if g != ".":
				ground[Vector2i(x, y)] = g
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			var c := Vector2i(x, y)
			var ch := row[x]
			if ch != "#":
				level.set_tile(c, DungeonFloor.FLOOR)
			match ch:
				"B":
					blocked[c] = true
					building_places[c] = "bottega"
					if not building_cells.has("bottega"):
						building_cells["bottega"] = c
				"E":
					blocked[c] = true
					building_places[c] = "partenza"
					if not building_cells.has("ingresso"):
						building_cells["ingresso"] = c
				"b":
					places[c] = "bottega"
				"A":
					places[c] = "anello"
					building_cells["anello"] = c
				"e":
					places[c] = "partenza"
				"S":
					cell = c
				"I":
					intro_cell = c
				"x":
					gate_cells[c] = true
				"f", "w", "g":
					blocked[c] = true
					decor[c] = ch
				"M":
					blocked[c] = true
					npcs[c] = "morchella"
				"N":
					blocked[c] = true
					building_places[c] = "micelio"
					if not building_cells.has("nodo"):
						building_cells["nodo"] = c
				"n":
					places[c] = "micelio"
				"H":
					blocked[c] = true
					# angolo in alto a sinistra di una casetta 2x2
					if (x == 0 or row[x - 1] != "H") and (y == 0 or String(rows[y - 1])[x] != "H"):
						if not building_cells.has("case"):
							building_cells["case"] = []
						building_cells["case"].append(c)
				"o":
					# il germoglio della Quercia, quando c'è
					if GameState.sprout_stage() > 0:
						blocked[c] = true
						building_cells["germoglio"] = c
				_ when Upgrades.letters().has(ch):
					pass  # le migliorie: le mette _place_upgrades
				_:
					for id in GameState.present_villagers():
						if GameData.villagers()[id]["lettera"] == ch:
							blocked[c] = true
							npcs[c] = id
	level.explored.fill(1)
	_place_upgrades()


## Le caselle di prato libero (né sentieri né orti né edifici), per i fiori di primavera.
func _open_meadow() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in level.height:
		for x in level.width:
			var c := Vector2i(x, y)
			if level.is_walkable(c) and not blocked.has(c) and not ground.has(c):
				result.append(c)
	return result


## Le migliorie di Mastro Coprino nella mappa: quelle costruite si vedono e non si attraversano,
## le altre sono prato libero. building_cells["migliorie"] = id -> caselle.
func _place_upgrades() -> void:
	var rows: Array = GameData.village()["layout"]
	var letters := Upgrades.letters()
	var spots := {}
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			if not letters.has(row[x]):
				continue
			var id: String = letters[row[x]]
			var c := Vector2i(x, y)
			if GameState.upgrades.has(id):
				blocked[c] = true
				if not spots.has(id):
					spots[id] = []
				spots[id].append(c)
			else:
				blocked.erase(c)
	building_cells["migliorie"] = spots


## Dopo una costruzione: la mappa si aggiorna subito, con un po' di polvere, e Coprino ne parla.
func _on_upgrade_built(id: String) -> void:
	_place_upgrades()
	village_layer.setup(building_cells, places, npcs, ground)
	village_layer.puff(id)
	var info := Upgrades.info(id)
	dialogue.play([[GameData.villagers()["coprino"]["name"], String(info.get("battuta", "")), "felice"]])
	if GameState.autosave:
		GameState.save_game()


## Secondi reali per un giorno intero al villaggio.
const DAY_SECONDS := 480.0


func _process(delta: float) -> void:
	# l'ora del giorno scorre (non durante i pannelli e la pausa) e chi parla ha il suo segno
	if not (pause_menu.visible or panel.visible):
		GameState.day_time = fmod(GameState.day_time + delta / DAY_SECONDS, 1.0)
	village_layer.day_time = GameState.day_time
	var speaker := dialogue.speaker()
	village_layer.speaker_at = speaker_position(speaker) if speaker != "" else Vector2.INF
	village_layer.in_scene = dialogue.visible
	var lights: Array[Vector2] = [player.position]
	for f in followers:
		if f.visible:
			lights.append(f.position)
	village_layer.party_at = lights
	village_layer.speaker_expr = dialogue.expression()
	village_layer.speaker_line_time = dialogue.line_time()
	if _panel_was_open and not panel.visible:
		# appena chiuso un pannello: arrivi al villaggio e storia da raccontare (consegne al Nodo)
		_panel_was_open = false
		_refresh_npcs()
		GameState.save_game()
		_tell_pending_story()
	_panel_was_open = panel.visible
	if moving or Transition.busy or panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible or party_panel.visible:
		village_layer.prompt = ""
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		_step(dir)
	_update_title()
	village_layer.prompt = prompt_text()
	village_layer.prompt_at = player.position + Vector2(0, -14)


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible or party_panel.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("diario"):
		pause_menu.open_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("zaino"):
		inventory_panel.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("squadra"):
		party_panel.open()
		get_viewport().set_input_as_handled()
	elif not moving and (event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E)):
		if interact():
			get_viewport().set_input_as_handled()


## Con chi o con cosa si interagisce adesso: [tipo, id] con tipo "npc" o "luogo", oppure [].
## Prima chi o cosa si sta guardando, poi la casella su cui si sta.
func interaction_target() -> Array:
	var ahead := cell + player.facing
	if npcs.has(ahead):
		return ["npc", npcs[ahead]]
	if building_places.has(ahead):
		return ["luogo", building_places[ahead]]
	if places.has(ahead):
		return ["luogo", places[ahead]]
	if places.has(cell):
		return ["luogo", places[cell]]
	return []


## Interagisce con quello che c'è davanti (o sotto). Falso se non c'è niente.
func interact() -> bool:
	var target := interaction_target()
	if target.is_empty():
		return false
	if target[0] == "npc":
		talk(target[1])
	else:
		panel.open(target[1])
	return true


## Il suggerimento sopra la testa: cosa farebbe Invio adesso.
func prompt_text() -> String:
	var target := interaction_target()
	if target.is_empty():
		return ""
	if target[0] == "npc":
		return "parla"
	return {"bottega": "entra in Bottega", "anello": "Anello delle fate", "partenza": "parti", "micelio": "leggi le missioni"}.get(target[1], "guarda")


func _step(dir: Vector2i) -> void:
	player.face(dir)
	var target := cell + dir
	if not level.is_walkable(target) or blocked.has(target):
		return
	moving = true
	var previous := cell
	cell = target
	var before := trail.cells.duplicate()
	trail.advance(previous, cell)
	player.set_walking(true)
	var tween := create_tween().set_parallel()
	tween.tween_property(player, "position", _center(cell), DungeonRun.step_time())
	DungeonRun.walk_followers(followers, before, trail.cells, cell, tween, _center)
	await tween.finished
	player.set_walking(false)
	for f in followers:
		f.set_walking(false)
	moving = false
	if gate_cells.has(cell) and not GameState.tour_done:
		_tour()


## Parlare con qualcuno. Nonna Morchella racconta ciò che è successo, altrimenti dà un consiglio;
## gli abitanti dicono la loro battuta del momento.
func talk(who: String = "morchella") -> void:
	if who == "coprino":
		# Mastro Coprino: due parole, poi i suoi progetti
		dialogue.play([[GameData.villagers()[who]["name"], GameState.villager_line(who)]])
		await dialogue.finished
		panel.open("cantiere")
	elif who != "morchella":
		dialogue.play([[GameData.villagers()[who]["name"], GameState.villager_line(who)]])
	elif not GameState.story_pending.is_empty():
		_tell_pending_story()
	else:
		dialogue.play([["Nonna Morchella", GameState.current_hint()]])


## Racconta i momenti della storia in attesa, uno dopo l'altro. Chi si unisce compare subito in fila.
## Con "scena" (data/storia.json) i personaggi arrivano camminando prima di parlare e gli ospiti
## se ne vanno alla fine (o dopo la battuta indicata in "escono").
func _tell_pending_story() -> void:
	# prima del giro del villaggio la storia aspetta: la racconta Nonna Morchella alla fine del giro
	if not GameState.tour_done and intro_cell.x >= 0:
		return
	var moment := GameState.next_story()
	if moment.is_empty():
		return
	var scene: Dictionary = moment.get("scena", {})
	moving = true
	# la squadra va davanti a Nonna Morchella, di schiena (se non c'è già)
	while not _away.is_empty():
		await get_tree().process_frame  # chi torna a casa dalla scena di prima
	var arriving: Array = scene.get("arrivano", [])
	var cast := _scene_cast(moment)
	var party_count := 1 + _party_size() - arriving.size()
	var stage := _stage_cells(_morchella_cell(), party_count, cast.size(), true)
	while stage.is_empty() and cast.size() > arriving.size() + scene.get("ospiti", []).size():
		cast.pop_back()  # non c'è posto per tutti: gli ultimi parlano da dove sono
		stage = _stage_cells(_morchella_cell(), party_count, cast.size(), true)
	var walkers := {}  # nome -> PlayerAvatar
	var hidden: Array[PlayerAvatar] = []
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in cast:
		if id in arriving:
			for f in followers:
				if f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
					f.visible = false
					hidden.append(f)
		walkers[id] = _spawn_walker(String(heroes[id]["sprite"]) if heroes.has(id) else _guest_sheet(id))
	if not stage.is_empty() and cell != stage["party"][0]:
		await _party_to(stage["party"])
	elif not stage.is_empty():
		player.face(Vector2i.UP)
		for f in followers:
			f.face(Vector2i.UP)
	if not walkers.is_empty():
		var spots: Array = stage["others"] if not stage.is_empty() else _free_spots_near(cell, walkers.size())
		var k := 0
		for id in walkers:
			var from := _entrance()
			if npcs.values().has(id):
				# un abitante lascia il suo posto; chi è appena venuto a stare qui arriva dalla strada
				var post := _take_from_post(id, walkers[id])
				if not id in scene.get("ospiti", []):
					from = post
			var path := _path_to(from, spots[k])
			if from != _entrance():
				path = path.slice(maxi(0, path.size() - NEAR_STEPS))
				walkers[id].position = _center(from if path.is_empty() else path[0])
			_walk(walkers[id], path, 0.08 * k)
			k += 1
		while _anyone_walking(walkers):
			await get_tree().process_frame
		for id in walkers:
			# girati verso lo schermo, come Nonna Morchella
			walkers[id].face(Vector2i.DOWN if not stage.is_empty() else _toward(walkers[id], player.position))
		if stage.is_empty():
			player.face(_toward(player, walkers.values()[0].position))
	moving = false
	_scene_walkers = walkers
	_scene_leaving = scene.get("escono", {})
	dialogue.play(moment["battute"])
	await dialogue.finished
	_scene_leaving = {}
	_scene_walkers = {}
	for id in walkers:
		if not is_instance_valid(walkers[id]):
			continue  # se n'è già andato
		if id in scene.get("arrivano", []):
			walkers[id].queue_free()
		elif not walkers[id].has_meta("leaving"):
			_leave(walkers[id])
	for f in hidden:
		if is_instance_valid(f):
			f.visible = true
	GameState.save_game()
	_refresh_followers()
	if moment.has("unisce"):
		toast.show_message(Lang.t("%s si unisce alla squadra (livello %d)!") % [heroes[moment["unisce"]]["name"], int(GameState.hero_progress(moment["unisce"])["level"])])
	village_layer.sprout_stage = GameState.sprout_stage()
	if moment.get("finale", false):
		await _show_ending()
	_tell_pending_story()


## Il finale: la Quercia che ricresce, un secolo in una schermata. Poi si torna al villaggio.
func _show_ending() -> void:
	moving = true
	var ending := EndingScreen.new()
	$Hud.add_child(ending)
	await ending.finished
	ending.queue_free()
	moving = false


## Chi sale sul palco in un momento della storia, oltre alla squadra e a Nonna Morchella: chi arriva,
## gli ospiti, poi gli abitanti e gli eroi rimasti in panchina che hanno almeno una battuta.
func _scene_cast(moment: Dictionary) -> Array[String]:
	var scene: Dictionary = moment.get("scena", {})
	var cast: Array[String] = []
	cast.assign(scene.get("arrivano", []) + scene.get("ospiti", []))
	var speakers := {}
	for line in moment["battute"]:
		speakers[String(line[0])] = true
	for id in npcs.values():
		if id != "morchella" and not id in cast and speakers.has(String(GameData.villagers()[id]["name"])):
			cast.append(id)
	for id in GameState.recruited:
		if not id in GameState.party_ids() and not id in cast and speakers.has(String(GameData.combatants()["heroes"][id]["name"])):
			cast.append(id)
	return cast


## L'abitante `id` lascia il suo posto e diventa `walker`; la sua casella resta sua finché torna
## (_leave lo riporta lì). Dice dov'era.
func _take_from_post(id: String, walker: PlayerAvatar) -> Vector2i:
	var post: Vector2i = npcs.find_key(id)
	npcs.erase(post)
	_away[id] = post
	walker.set_meta("home", id)
	return post


func _anyone_walking(walkers: Dictionary) -> bool:
	for id in walkers:
		if is_instance_valid(walkers[id]) and walkers[id].has_meta("walking"):
			return true
	return false


## Durante una scena, a ogni battuta: chi deve andarsene (campo "escono") se ne va.
func _on_scene_line(i: int) -> void:
	for id in _scene_leaving:
		if int(_scene_leaving[id]) == i and _scene_walkers.has(id) and is_instance_valid(_scene_walkers[id]) and not _scene_walkers[id].has_meta("leaving"):
			_leave(_scene_walkers[id])


## Un personaggio di passaggio, sulla tana delle spedizioni.
func _spawn_walker(sheet_path: String) -> PlayerAvatar:
	var w := PlayerAvatar.new()
	w.sheet = load(sheet_path)
	add_child(w)
	move_child(w, player.get_index())
	w.position = _center(_entrance())
	return w


## Il foglio di un ospite: i guardiani diventati amici ne hanno uno per camminare (<nome>_amico.png).
static func _guest_sheet(id: String) -> String:
	var friend := "res://art/characters/%s_amico.png" % id
	return friend if ResourceLoader.exists(friend) else "res://art/characters/%s.png" % id


## La casella davanti alla tana delle spedizioni: di lì arriva e se ne va chi è di passaggio.
func _entrance() -> Vector2i:
	for c: Vector2i in places:
		if places[c] == "partenza":
			return c
	return cell


## Cammina lungo `path` una casella alla volta; finché cammina ha il metadato "walking".
func _walk(w: PlayerAvatar, path: Array[Vector2i], delay := 0.0) -> void:
	w.set_meta("walking", true)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for c in path:
		if not is_instance_valid(w):
			return
		w.face(_toward(w, _center(c)))
		w.set_walking(true)
		var tween := create_tween()
		tween.tween_property(w, "position", _center(c), SCENE_STEP)
		await tween.finished
		w.set_walking(false)
	if is_instance_valid(w):
		w.remove_meta("walking")


## Se ne va verso la tana e sparisce; un abitante invece torna al suo posto.
func _leave(w: PlayerAvatar) -> void:
	w.set_meta("leaving", true)
	var start := Vector2i((w.position / TILE).floor())
	if w.has_meta("home"):
		var id := String(w.get_meta("home"))
		var post: Vector2i = _away[id]
		blocked.erase(post)
		var path := _path_to(start, post)
		blocked[post] = true
		# più in là non si vede: ci arriva da solo
		await _walk(w, path.slice(0, NEAR_STEPS))
		npcs[post] = id
		_away.erase(id)
		w.queue_free()
		return
	await _walk(w, _path_to(start, _entrance()))
	if is_instance_valid(w):
		var tween := create_tween()
		tween.tween_property(w, "modulate:a", 0.0, 0.3)
		await tween.finished
		w.queue_free()


func _toward(w: Node2D, target: Vector2) -> Vector2i:
	var d := target - w.position
	if absf(d.x) > absf(d.y):
		return Vector2i.RIGHT if d.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if d.y > 0 else Vector2i.UP


## Caselle libere vicine a `center` (non della squadra, non occupate), dalle più vicine.
func _free_spots_near(center: Vector2i, count: int) -> Array[Vector2i]:
	var taken := _scene_clutter()
	taken[center] = true
	for c in trail.cells:
		taken[c] = true
	# tutte le caselle raggiungibili lì vicino...
	var candidates: Array[Vector2i] = []
	var seen := {center: true}
	var queue: Array[Vector2i] = [center]
	var head := 0
	while head < queue.size() and candidates.size() < 40:
		var c := queue[head]
		head += 1
		if not taken.has(c) and not places.has(c):
			candidates.append(c)
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if not seen.has(n) and level.is_walkable(n) and not blocked.has(n):
				seen[n] = true
				queue.append(n)
	# ...meglio sulla stessa fila di chi parla (in vista, non sotto la finestra del dialogo)
	var score := func(c: Vector2i) -> int:
		var dy := c.y - center.y
		return absi(c.x - center.x) + (absi(dy) * 3 if dy <= 0 else dy * 6)
	candidates.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return score.call(p) < score.call(q) if score.call(p) != score.call(q) else p.x < q.x)
	var result: Array[Vector2i] = []
	for c in candidates:
		# mai subito sopra o sotto qualcuno: il cappello di chi sta sotto coprirebbe la faccia
		if result.size() < count and not _stacked(c, result, center):
			result.append(c)
	while result.size() < count:
		result.append(candidates[result.size()] if result.size() < candidates.size() else center)
	return result


## Vero se nella casella sopra o sotto `c` c'è già qualcuno (capo, compagni, abitanti, altri posti).
func _stacked(c: Vector2i, spots: Array[Vector2i], leader: Vector2i) -> bool:
	for n in [c + Vector2i.UP, c + Vector2i.DOWN]:
		if n == leader or n in spots or n in trail.cells or npcs.has(n):
			return true
	return false


## Percorso a piedi per le scene: gira intorno all'Anello delle fate (non lo si calpesta), a meno
## che non ci sia altra strada.
func _path_to(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var ring := {}
	if building_cells.has("anello"):
		var center: Vector2i = building_cells["anello"]
		for dy in range(-RING_REACH, RING_REACH + 1):
			for dx in range(-RING_REACH, RING_REACH + 1):
				ring[center + Vector2i(dx, dy)] = true
	if not ring.has(from) and not ring.has(to):
		var around := _find_path(from, to, ring)
		if not around.is_empty() or from == to:
			return around
	return _find_path(from, to, {})


## Strada più corta tra due caselle (senza la prima), girando attorno a case e abitanti e alle
## caselle di `avoid`. Vuota se non c'è.
func _find_path(from: Vector2i, to: Vector2i, avoid: Dictionary) -> Array[Vector2i]:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == to:
			break
		for d in DungeonFloor.DIRECTIONS:
			var n := c + d
			if not came.has(n) and level.is_walkable(n) and not avoid.has(n) and (not blocked.has(n) or n == to):
				came[n] = c
				queue.append(n)
	var path: Array[Vector2i] = []
	if not came.has(to):
		return path
	var c := to
	while c != from:
		path.push_front(c)
		c = came[c]
	return path


## Rimette gli abitanti (qualcuno può essere appena arrivato grazie a una missione).
func _refresh_npcs() -> void:
	var rows: Array = GameData.village()["layout"]
	for id in GameState.present_villagers():
		if npcs.values().has(id) or _away.has(id):
			continue
		for y in rows.size():
			var x := String(rows[y]).find(GameData.villagers()[id]["lettera"])
			if x >= 0:
				var c := Vector2i(x, y)
				if c in trail.cells:
					_place_trail({c: true})
					for i in followers.size():
						followers[i].position = _center(trail.cells[i])
				blocked[c] = true
				npcs[c] = id
	village_layer.npcs = npcs


## Rifà la fila dei compagni (dopo un cambio di squadra o un nuovo arrivo).
func _refresh_followers() -> void:
	for f in followers:
		if f != partner:
			f.queue_free()
	followers = DungeonRun.make_followers(self, partner)
	_place_trail()
	for i in followers.size():
		followers[i].position = _center(trail.cells[i])


## Sopra la testa di chi parla in una scena (Vector2.INF se non è sulla mappa).
func speaker_position(speaker: String) -> Vector2:
	var shown := Lang.t(speaker)
	var heroes: Dictionary = GameData.combatants()["heroes"]
	# sopra il cappello, non sulla faccia
	var head := Vector2(0, -18)
	for id in _scene_walkers:
		var who: Dictionary = heroes.get(id, GameData.villagers().get(id, GameData.combatants()["enemies"].get(id, {})))
		if is_instance_valid(_scene_walkers[id]) and String(who.get("name", "")) == shown:
			return _scene_walkers[id].position + head
	for id in heroes:
		if String(heroes[id]["name"]) != shown:
			continue
		if player.sheet != null and player.sheet.resource_path == heroes[id]["sprite"]:
			return player.position + head
		for f in followers:
			if f.visible and f.sheet != null and f.sheet.resource_path == heroes[id]["sprite"]:
				return f.position + head
	for c in npcs:
		var id: String = npcs[c]
		var name := Lang.t("Nonna Morchella") if id == "morchella" else String(GameData.villagers()[id]["name"])
		if name == shown:
			return _center(c) + Vector2(0, -18 if id != "morchella" else -24)
	return Vector2.INF


func _depart(dungeon_id: String) -> void:
	GameState.start_expedition(-1, dungeon_id)
	Transition.change_scene(DUNGEON_SCENE, String(GameState.current_dungeon()["name"]), "Piano 1")


func _update_title() -> void:
	title_label.text = Lang.t("%s   ·   %d ghiande") % [GameData.village()["name"], GameState.ghiande]


func _center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0


func _held_direction() -> Vector2i:
	if Input.is_action_pressed("ui_left") or Input.is_action_pressed("sinistra"):
		return Vector2i.LEFT
	if Input.is_action_pressed("ui_right") or Input.is_action_pressed("destra"):
		return Vector2i.RIGHT
	if Input.is_action_pressed("ui_up") or Input.is_action_pressed("su"):
		return Vector2i.UP
	if Input.is_action_pressed("ui_down") or Input.is_action_pressed("giu"):
		return Vector2i.DOWN
	return Vector2i.ZERO
