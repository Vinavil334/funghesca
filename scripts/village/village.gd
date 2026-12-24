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
@onready var title_label: PlaceSign = $Hud/Title
@onready var toast: Toast = $Hud/Toast
@onready var inventory_panel: InventoryPanel = $Hud/InventoryPanel
@onready var panel: VillagePanel = $Hud/VillagePanel

var level: DungeonFloor
## Caselle occupate dagli edifici: non si attraversano.
var blocked := {}
## Quante caselle copre il disegno dell'Anello delle fate attorno al centro.
const RING_REACH := 2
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
var _panel_was_open := false
var dialogue: DialoguePanel
var pause_menu: PauseMenu
## Il giro del villaggio e le scene della storia.
var scenes := VillageScenes.new(self)
var party_panel: PartyPanel
## I fumetti di chi saluta la squadra di passaggio (VillageNews).
var bubbles := SpeechBubbles.new()


func _ready() -> void:
	add_child(scenes)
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
		staged = scenes.stand_by_morchella()
	player.position = cell_center(cell)
	followers = DungeonRun.make_followers(self, partner)
	_place_trail()
	if staged.size() > followers.size():
		trail.cells.assign(staged.slice(1, followers.size() + 1))
	for i in followers.size():
		followers[i].position = cell_center(trail.cells[i])
		if not staged.is_empty():
			followers[i].face(Vector2i.UP)
	camera.limit_right = level.width * TILE
	camera.limit_bottom = level.height * TILE
	camera.reset_smoothing()
	$Hud.add_child(bubbles)
	$Hud.move_child(bubbles, 0)
	inventory_panel.in_village = true
	panel.depart_requested.connect(_depart)
	panel.party_changed.connect(refresh_followers)
	panel.upgrade_built.connect(_on_upgrade_built)
	dialogue = DialoguePanel.new()
	$Hud.add_child(dialogue)
	dialogue.line_started.connect(scenes.on_line)
	dialogue.chosen.connect(_on_chosen)
	party_panel = PartyPanel.new()
	$Hud.add_child(party_panel)
	pause_menu = PauseMenu.new()
	$Hud.add_child(pause_menu)
	Sound.enter("villaggio")
	_update_title()
	if GameState.return_message != "":
		toast.show_message(GameState.return_message)
		GameState.return_message = ""
	GameState.save_game()
	if not GameState.tour_done and intro_cell.x >= 0:
		scenes.intro()
	else:
		scenes.tell_pending()


## Chiudendo la finestra dal villaggio la partita si salva.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_game()


## Mette i compagni dietro al capo, lontano dall'Anello e dai cartelli se si può.
func _place_trail(extra: Dictionary = {}) -> void:
	var avoid := blocked.merged(extra)
	trail.place(level, cell, followers.size(), avoid.merged(scenes.clutter()))
	if cell in trail.cells:
		trail.place(level, cell, followers.size(), avoid)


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
	_place_keepsake()


## Una risposta data in una scena si vede subito: le ghiande nel cartello, la cosa accanto al germoglio.
func _on_chosen(_id: String, _option: String) -> void:
	_update_title()
	_place_keepsake()


## Quello che si è lasciato accanto al germoglio, due caselle più in là. La panca e la lanterna non
## si attraversano; il posto lasciato vuoto resta prato.
func _place_keepsake() -> void:
	var chosen := GameState.keepsake()
	village_layer.keepsake = chosen
	if chosen < 0 or not building_cells.has("germoglio"):
		return
	var spot: Vector2i = building_cells["germoglio"] + Vector2i(2, 0)
	building_cells["accanto"] = spot
	if chosen < 2:
		blocked[spot] = true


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
	village_layer.speaker_at = scenes.speaker_position(speaker) if speaker != "" else Vector2.INF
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
		scenes.tell_pending()
	_panel_was_open = panel.visible
	bubbles.muted = panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible or party_panel.visible
	if moving or Transition.busy or panel.visible or inventory_panel.visible or dialogue.visible or pause_menu.visible or party_panel.visible:
		village_layer.prompt = ""
		return
	var dir := _held_direction()
	if dir != Vector2i.ZERO:
		_step(dir)
	_update_title()
	village_layer.prompt = prompt_text()
	var target := interaction_target()
	var ahead: bool = not target.is_empty() and target[0] == "npc"
	# il foglietto col nome non copre il fumetto di chi sta salutando
	if ahead and bubbles.bubbles.any(func(b: Dictionary) -> bool: return b["follow"] == null and b["at"] == cell_center(cell + player.facing)):
		village_layer.prompt = ""
	village_layer.prompt_name = _npc_name(target[1]) if ahead else ""
	village_layer.prompt_at = (cell_center(cell + player.facing) if ahead else player.position) + Vector2(0, -15)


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


func _npc_name(id: String) -> String:
	return "Nonna Morchella" if id == "morchella" else String(GameData.villagers()[id]["name"])


## Il suggerimento sopra la testa: cosa farebbe Invio adesso.
func prompt_text() -> String:
	var target := interaction_target()
	if target.is_empty():
		return ""
	if target[0] == "npc":
		return "Parla"
	return {"bottega": "Entra in Bottega", "anello": "Anello delle fate", "partenza": "Parti", "micelio": "Leggi le missioni"}.get(target[1], "Guarda")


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
	Sound.play("passo")
	var tween := create_tween().set_parallel()
	tween.tween_property(player, "position", cell_center(cell), DungeonRun.step_time())
	DungeonRun.walk_followers(followers, before, trail.cells, cell, tween, cell_center)
	await tween.finished
	player.set_walking(false)
	for f in followers:
		f.set_walking(false)
	moving = false
	if gate_cells.has(cell) and not GameState.tour_done:
		scenes.tour()
	else:
		_greet_passing()


## Tornati da una spedizione, chi vede passare la squadra la saluta con un fumetto (uno alla volta,
## e non chi dorme). Se il saluto è per un eroe della squadra, quello risponde.
func _greet_passing() -> void:
	if GameState.last_trip.is_empty() or not GameState.story_pending.is_empty() or not bubbles.bubbles.is_empty():
		return
	for c: Vector2i in npcs:
		var away := (c - cell).abs()
		if maxi(away.x, away.y) > VillageNews.REACH or village_layer.is_asleep(c):
			continue
		var line := VillageNews.greeting(GameState.last_trip, npcs[c], GameState.condition_met)
		if line.is_empty():
			continue
		var text := String(line["testo"])
		var seconds := SpeechBubbles.life_of(Lang.t(text))
		village_layer.turn_to(c, cell, seconds)
		bubbles.say(text, null, cell_center(c))
		if line.has("risposta"):
			await get_tree().create_timer(seconds - 0.4).timeout
			var who := _avatar_of(String(line["risposta"][0]))
			if who != null and not bubbles.muted:
				bubbles.say(String(line["risposta"][1]), who)
		return


## Chi disegna un eroe della squadra nel villaggio (null se non c'è).
func _avatar_of(hero: String) -> PlayerAvatar:
	var sheet := String(GameData.combatants()["heroes"][hero]["sprite"])
	for avatar: PlayerAvatar in [player] + followers:
		if avatar.visible and avatar.sheet != null and avatar.sheet.resource_path == sheet:
			return avatar
	return null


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
		scenes.tell_pending()
	else:
		var lines := [["Nonna Morchella", Options.fill_keys(GameState.current_hint())]]
		var news := VillageNews.return_line(GameState.last_trip, who, GameState.condition_met)
		if news != "":
			lines.push_front(["Nonna Morchella", news])
		dialogue.play(lines)


## Percorso a piedi per le scene: gira intorno all'Anello delle fate (non lo si calpesta), a meno
## che non ci sia altra strada. `avoid` = altre caselle da non attraversare, se si può.
func path_to(from: Vector2i, to: Vector2i, avoid := {}) -> Array[Vector2i]:
	var ring := avoid.duplicate()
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
		if npcs.values().has(id) or scenes.away.has(id):
			continue
		for y in rows.size():
			var x := String(rows[y]).find(GameData.villagers()[id]["lettera"])
			if x >= 0:
				var c := Vector2i(x, y)
				if c in trail.cells:
					_place_trail({c: true})
					for i in followers.size():
						followers[i].position = cell_center(trail.cells[i])
				blocked[c] = true
				npcs[c] = id
	village_layer.npcs = npcs


## Rifà la fila dei compagni (dopo un cambio di squadra o un nuovo arrivo).
func refresh_followers() -> void:
	for f in followers:
		if f != partner:
			f.queue_free()
	followers = DungeonRun.make_followers(self, partner)
	_place_trail()
	for i in followers.size():
		followers[i].position = cell_center(trail.cells[i])


func _depart(dungeon_id: String) -> void:
	GameState.start_expedition(-1, dungeon_id)
	Transition.change_scene(DUNGEON_SCENE, String(GameState.current_dungeon()["name"]), "Piano 1")


func _update_title() -> void:
	title_label.text = String(GameData.village()["name"])
	title_label.acorns = GameState.ghiande


func cell_center(c: Vector2i) -> Vector2:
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
